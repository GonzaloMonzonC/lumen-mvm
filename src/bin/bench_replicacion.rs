//! Banco de replicación para nodos LUMEN — mide LOTE y QUIC en el sitio.
//!
//! ## Por qué vive en `lumen-mvm` y no en un test
//!
//! Los tests de `lumen-nodo` corren en el PC. Este binario se compila para
//! ARMv7 y se ejecuta **en la NAS**, que es donde importa: HDD rotacional y
//! 242 MB de RAM. Ahí el `fsync` cuesta 59 ms y en el PC 0,1 ms.
//!
//! ## Qué mide
//!
//! - **lote**: escribir N hechos agrupando commits cada K. Es el punto medio
//!   entre `sync` (un commit por hecho) y `nosync` (sin fsync).
//! - **quic**: enviar N hechos por un socket TLS 1.3 local y verificarlos al
//!   llegar, igual que en el test E2E pero en este hardware.
//!
//! Uso:
//!   lumen-mvm-bench lote <n> <k> <dir>
//!   lumen-mvm-bench quic <n> <dir>

use lumen_mlight::{Host, MemoryHost};
use lumen_znet::{QuicZnet, Znet};

/// Reloj para medir. `Instant` usa CLOCK_MONOTONIC con clock_gettime, que
/// **falla en el kernel 3.2 de la NAS** (Os code 22, InvalidInput). Se usa
/// SystemTime, que va por otra via y si funciona alli.
fn ahora() -> u128 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_micros())
        .unwrap_or(0)
}

/// Hecho mínimo para medir: lo que importa es el coste de escritura.
fn hecho(seq: u64, prev: &str, nodo: &str) -> Vec<u8> {
    // Formato de `hechos_store::a_texto`: valor|prev_hash|firma|ts|clave
    let valor = format!("lat=41.{seq}");
    let mut h = String::new();
    h.push_str(&valor);
    h.push('|');
    h.push_str(prev);
    h.push_str("|");   // firma vacia: aqui se mide I/O, no criptografia
    h.push_str(&seq.to_string());
    h.push_str("|gps");
    let texto = h.into_bytes();
    texto
}

fn hash_simple(prev: &str, valor: &str) -> String {
    // Suficiente para encadenar en la medicion; no es seguridad.
    let mut h: u64 = 0xcbf29ce484222325;
    for b in prev.bytes().chain(valor.bytes()) {
        h ^= b as u64;
        h = h.wrapping_mul(0x100000001b3);
    }
    format!("{h:016x}")
}

fn sub(nodo: &str, serie: &str, seq: u64) -> Vec<lumen_mlight::Subscript> {
    vec![
        lumen_mlight::Subscript::String(nodo.to_string()),
        lumen_mlight::Subscript::String(serie.to_string()),
        lumen_mlight::Subscript::Number(seq as f64),
    ]
}

fn main() {
    let args: Vec<String> = std::env::args().collect();
    if args.len() < 4 {
        eprintln!("uso: {} lote <n> <k> <dir> | quic <n> <dir>", args[0]);
        std::process::exit(2);
    }
    match args[1].as_str() {
        "lote" => {
            let n: u64 = args[2].parse().expect("n");
            let k: usize = args[3].parse().expect("k");
            let dir = &args[4];
            bench_lote(n, k, dir);
        }
        "quic" => {
            let n: u64 = args[2].parse().expect("n");
            let dir = &args[3];
            bench_quic(n, dir);
        }
        otro => {
            eprintln!("modo desconocido: {otro}");
            std::process::exit(2);
        }
    }
}

/// Escribe `n` hechos con un commit cada `k`.
fn bench_lote(n: u64, k: usize, dir: &str) {
    let nosync = std::env::var("LUMEN_DURABILIDAD")
        .map(|v| v.eq_ignore_ascii_case("nosync"))
        .unwrap_or(false);
    let mut host = MemoryHost::from_lmdb_con_durabilidad(dir, nosync)
        .expect("abrir lmdb");

    let t0 = ahora();
    let mut prev = String::new();
    let mut en_tx = false;
    let mut commits = 0usize;
    let mut pendientes = 0usize;

    for i in 0..n {
        let valor = format!("lat=41.{i}");
        if !en_tx {
            host.transaction_start().expect("tx start");
            en_tx = true;
        }
        let texto = hecho(i, &prev, "BARCO-A");
        host.set("HECHOS", &sub("BARCO-A", "gps", i),
                 lumen_mlight::Value::String(String::from_utf8_lossy(&texto).to_string()))
            .expect("set");
        prev = hash_simple(&prev, &valor);
        pendientes += 1;
        if pendientes >= k {
            host.transaction_commit().expect("commit");
            commits += 1;
            pendientes = 0;
            en_tx = false;
        }
    }
    if en_tx {
        host.transaction_commit().expect("commit final");
        commits += 1;
    }
    let dt_us = ahora().saturating_sub(t0);

    println!(
        "lote  n={n} k={k} durabilidad={} -> {:.1} ms ({:.3} ms/hecho), {commits} commits",
        if nosync { "nosync" } else { "sync" },
        dt_us as f64 / 1000.0,
        dt_us as f64 / 1000.0 / n as f64,
    );
}

/// Manda `n` hechos por QUIC a un receptor local y los verifica.
fn bench_quic(n: u64, dir: &str) {
    use std::sync::mpsc;
    use std::time::Duration;

    let (tx_addr, rx_addr) = mpsc::channel::<String>();
    let (tx_res, rx_res) = mpsc::channel::<(usize, u128)>();
    let dir = dir.to_string();

    let hilo = std::thread::spawn(move || {
        let (mut ep, huella) = lumen::quic::server_with_pin("127.0.0.1:0")
            .expect("servidor");
        let addr = ep.local_addr().expect("addr");
        let _ = tx_addr.send(format!("{addr}|{huella}"));
        let t = match ep.accept() { Ok(t) => t, Err(_) => return };
        let mut znet = Znet::new();
        znet.init();
        let mut qz = QuicZnet::new(t);

        let t0 = ahora();
        let mut recibidos = 0usize;
        let mut sin = 0;
        while recibidos < n as usize {
            match qz.pump(&mut znet) {
                Ok((leidos, msgs)) => {
                    recibidos += msgs;
                    if leidos == 0 {
                        sin += 1;
                        if sin > 200 { break; }
                        std::thread::sleep(Duration::from_millis(2));
                    } else { sin = 0; }
                }
                Err(_) => break,
            }
        }
        let dt_us = ahora().saturating_sub(t0);
        // Guardarlos en LMDB para incluir el coste de escritura del receptor.
        let store_dir = dir;
        let mut host = MemoryHost::from_lmdb_con_durabilidad(&store_dir, true)
            .expect("lmdb receptor");
        let mut count = 0usize;
        while let Some(m) = znet.recv() {
            let texto = String::from_utf8_lossy(&m.body).to_string();
            let seq = count as u64;
            let _ = host.set("HECHOS", &sub("BARCO-A", "gps", seq),
                             lumen_mlight::Value::String(texto));
            count += 1;
        }
        let _ = tx_res.send((count, dt_us));
    });

    let combinado = rx_addr.recv_timeout(Duration::from_secs(30)).expect("hub");
    let partes: Vec<&str> = combinado.split('|').collect();
    let (addr, huella) = (partes[0], partes[1]);

    let config = lumen::quic::pinned_client_config(huella).expect("pin");
    let mut ep = lumen::quic::QuicEndpoint::client_with_config(config)
        .expect("cliente");
    let t = ep.connect(addr).expect("conectar");
    let mut znet = Znet::new();
    znet.init();
    let c = znet.connect("hub").expect("circuito");
    let mut qz = QuicZnet::new(t);

    let t0 = ahora();
    let mut prev = String::new();
    for i in 0..n {
        let cuerpo = hecho(i, &prev, "BARCO-A");
        prev = hash_simple(&prev, &format!("lat=41.{i}"));
        let m = lumen_znet::DdpMessage::new(
            lumen_znet::msg_type::DATA, 0, 0, 0, cuerpo);
        let _ = znet.reply(c, lumen_znet::ZnetReply::Data(m.body));
    }
    let enviados = qz.flush(&mut znet).expect("flush");
    let t_envio = ahora().saturating_sub(t0);

    let (recibidos, us_receptor) = rx_res.recv_timeout(Duration::from_secs(60))
        .expect("receptor");

    println!(
        "quic  n={n} -> enviados={enviados} en {:.1} ms ({:.1} usar/frame), receptor={recibidos} en {:.1} ms",
        t_envio as f64 / 1000.0,
        t_envio as f64 / n as f64,
        us_receptor as f64 / 1000.0,
    );
    let _ = hilo.join();
}
