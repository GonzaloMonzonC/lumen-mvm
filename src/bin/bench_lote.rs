//! Banco de LOTE con reloj externo.
//!
//! ## Por que no mide el tiempo por dentro
//!
//! La NAS (neofru, kernel 3.2.101 de 2014, ARMv7 Marvell Armada-370) hace
//! panic en `Instant::now()` Y en `SystemTime::now()` con Os code 22
//! (InvalidInput). El reloj de alta resolucion no esta disponible como lo
//! espera la std de Rust en ese kernel.
//!
//! Solucion: el binario solo HACE el trabajo y cuenta; el tiempo lo toma el
//! shell (`date +%s%N`) alrededor de la llamada. Menos elegante, pero fiable
//! y sin depender de una std que ahi no funciona.
//!
//! Uso: bench_lote <n> <k> <dir>

use lumen_mlight::{Host, MemoryHost};

fn sub(nodo: &str, serie: &str, seq: u64) -> Vec<lumen_mlight::Subscript> {
    vec![
        lumen_mlight::Subscript::String(nodo.to_string()),
        lumen_mlight::Subscript::String(serie.to_string()),
        lumen_mlight::Subscript::Number(seq as f64),
    ]
}

fn hash_simple(prev: &str, valor: &str) -> String {
    let mut h: u64 = 0xcbf29ce484222325;
    for b in prev.bytes().chain(valor.bytes()) {
        h ^= b as u64;
        h = h.wrapping_mul(0x100000001b3);
    }
    format!("{h:016x}")
}

fn main() {
    let args: Vec<String> = std::env::args().collect();
    if args.len() < 4 {
        eprintln!("uso: {} <n> <k> <dir>", args[0]);
        std::process::exit(2);
    }
    let n: u64 = args[1].parse().expect("n");
    let k: usize = args[2].parse().expect("k");
    let dir = &args[3];

    let nosync = std::env::var("LUMEN_DURABILIDAD")
        .map(|v| v.eq_ignore_ascii_case("nosync"))
        .unwrap_or(false);
    let mut host = MemoryHost::from_lmdb_con_durabilidad(dir, nosync).expect("abrir lmdb");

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
        // Formato valor|prev|firma|ts|clave
        let texto = format!("{valor}|{prev}||{i}|gps");
        host.set(
            "HECHOS",
            &sub("BARCO-A", "gps", i),
            lumen_mlight::Value::String(texto),
        )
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

    // El tiempo lo mide el shell. Aqui solo se informa de lo hecho.
    println!(
        "hechos={n} k={k} commits={commits} durabilidad={}",
        if nosync { "nosync" } else { "sync" }
    );
}
