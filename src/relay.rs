//! Relay de datos por el faro — ADR-005, opción C, paso A.
//!
//! **El problema:** un nodo detrás de NAT solo puede **salir**. Puede llamar a
//! otros nodos, pero nadie puede llamarle: no hay push. Con B (túnel + URL
//! pública) eso se resuelve teniendo un túnel por nodo, que no escala y mete a
//! un tercero en medio.
//!
//! **La pieza:** un buzón con cursor. El emisor deja un sobre en el faro con un
//! POST firmado; el destinatario lo recoge con un GET firmado. No es un proxy:
//! nadie mantiene una conexión abierta, y por tanto el nodo que solo sale
//! funciona igual que el que tiene puerto abierto.
//!
//! **El faro no puede leer.** El sobre es una cadena opaca (hex de los bytes que
//! el cliente ya cifró con X25519). Aquí no se descifra nada, igual que en las
//! salas privadas del foro el faro guarda solo el hash de la clave.
//!
//! **La identidad sale de la firma, nunca del cuerpo** (ADR-003). El
//! destinatario de un GET es **quien firma**: no hay ningún campo donde pedir
//! el correo de otro, así que no existe la posibilidad de leerlo.

use std::sync::{Arc, Mutex};

use lumen_mlight::{Host, MemoryHost, Subscript};
use sha2::{Digest, Sha256};

use crate::serve::{epoch_secs, get_i, get_str, hex_bytes, set_str};

/// Ventana temporal de la firma, en segundos (igual que `mcp:call`).
const VENTANA_S: i64 = 120;
/// Tamaño máximo de un sobre ya codificado en hex (64 KB).
const MAX_SOBRE: usize = 64 * 1024;
/// Sobres por respuesta, para que un GET no devuelva un bloque gigante.
const MAX_LOTE: i64 = 200;
/// Los sobres sin recoger caducan a los 7 días.
const TTL_S: i64 = 7 * 24 * 3600;
/// Cada cuántos envíos se intenta la poda (recorrer el buzón no es gratis).
const PODA_CADA: i64 = 64;

fn digest_hex(s: &str) -> String {
    let mut h = Sha256::new();
    h.update(s.as_bytes());
    hex::encode(h.finalize())
}

/// Puerta común de las dos operaciones: ventana, firma ed25519, `^FLOTA` y
/// anti-replay. Devuelve el nombre del nodo firmante.
///
/// El canon lo construye el llamante porque cada operación cubre campos
/// distintos; lo que NO cambia es el orden de las comprobaciones: primero el
/// reloj (barato), luego la firma (caro), luego la confianza y la secuencia.
fn puerta(
    host: &Arc<Mutex<MemoryHost>>,
    clave: &str,
    nodo: &str,
    firma: &str,
    ts: &str,
    seq: &str,
    canon: &str,
) -> Result<String, String> {
    if clave.trim().is_empty()
        || nodo.trim().is_empty()
        || firma.trim().is_empty()
        || ts.trim().is_empty()
        || seq.trim().is_empty()
    {
        return Err("relay exige firma de nodo (X-Lumen-Nodo, -Clave, -Firma, -Ts, -Seq)".to_string());
    }
    let ts_n: i64 = ts
        .trim()
        .parse()
        .map_err(|_| "X-Lumen-Ts no es un entero".to_string())?;
    let ahora = epoch_secs() as i64;
    if (ahora - ts_n).abs() > VENTANA_S {
        return Err(format!("fuera de ventana temporal ({ts_n} vs {ahora})"));
    }
    let (k, f) = match (hex_bytes(clave), hex_bytes(firma)) {
        (Some(k), Some(f)) if k.len() == 32 && f.len() == 64 => (k, f),
        _ => return Err("clave o firma con longitud incorrecta".to_string()),
    };
    if lumen_nodo_lib::identidad::verificar(&k, canon.as_bytes(), &f).is_err() {
        return Err("firma invalida para la clave declarada".to_string());
    }
    let en_flota = get_str(host, "FLOTA", &[nodo.trim(), "clave"])
        .trim()
        .eq_ignore_ascii_case(clave.trim());
    if !en_flota {
        return Err(format!(
            "la clave no esta en ^FLOTA para el nodo {} (confianza no)",
            nodo.trim()
        ));
    }
    // Un contador por clave, compartido por las dos operaciones: el cliente
    // lleva UNA secuencia monótona para todo el relay, no una por ruta.
    let ultimo = get_i(host, "RELAYSEQ", &[clave.trim()]);
    let s: i64 = seq
        .trim()
        .parse()
        .map_err(|_| "X-Lumen-Seq no es un entero".to_string())?;
    if s <= ultimo {
        return Err(format!("seq repetido o retrocedido ({s} <= {ultimo})"));
    }
    set_str(host, "RELAYSEQ", &[clave.trim()], &s.to_string());
    Ok(nodo.trim().to_string())
}

/// `POST /relay` — dejar un sobre para otro nodo.
///
/// Canon: `RELAY-ENVIO/v1\n<clave>\n<para>\n<sha256(sobre_hex)>\n<ts>\n<seq>`
/// La firma cubre el **digest** del hex tal cual llega: un sobre puede pesar
/// kilobytes y firmarlo entero obliga a construir una cadena enorme en ambos
/// lados; el digest es del tamaño de la clave.
pub fn envia(
    host: &Arc<Mutex<MemoryHost>>,
    clave: &str,
    nodo: &str,
    firma: &str,
    ts: &str,
    seq: &str,
    body: &[u8],
) -> (u16, String) {
    // Sin las cinco cabeceras de firma se responde 401 y NO se toca el cuerpo.
    // Al revés (parsear primero) un anónimo distinguiría "falta para" de "no es
    // JSON" de "sobre demasiado grande": sondeo gratis del formato, y con un
    // poco de paciencia, del tamaño del buzón. La identidad va antes que el
    // mundo; el 400 solo lo ve quien ya se identificó.
    if clave.trim().is_empty()
        || nodo.trim().is_empty()
        || firma.trim().is_empty()
        || ts.trim().is_empty()
        || seq.trim().is_empty()
    {
        return (
            401,
            err("relay exige firma de nodo (X-Lumen-Nodo, -Clave, -Firma, -Ts, -Seq)"),
        );
    }
    let v: serde_json::Value = match serde_json::from_slice(body) {
        Ok(x) => x,
        Err(_) => return (400, err("el cuerpo tiene que ser JSON {\"para\":..,\"sobre\":..}")),
    };
    let para = v["para"].as_str().unwrap_or("").trim().chars().take(64).collect::<String>();
    let sobre = v["sobre"].as_str().unwrap_or("").trim().to_string();
    if para.is_empty() || sobre.is_empty() {
        return (400, err("faltan \"para\" o \"sobre\""));
    }
    if sobre.len() > MAX_SOBRE {
        return (413, err(&format!("el sobre pasa de {MAX_SOBRE} caracteres")));
    }
    if hex_bytes(&sobre).is_none() {
        return (400, err("el sobre tiene que ser hexadecimal"));
    }
    // ADR-007 paso 1 (19-dic-2026): el faro puede EXIGIR que el sobre venga
    // cifrado por el cliente ->  S ^CONFIG("relay_exige_e2e")=1
    // Formato (tools/relay.py): hex de "LSE1"/"LSE2" (4 bytes) + epk + nonce + ct.
    // Se aceptan las dos versiones; un hex a pelo se rechaza con 400.
    if get_str(host, "CONFIG", &["relay_exige_e2e"]).trim() == "1" {
        let s = sobre.to_ascii_lowercase();
        if !(s.starts_with("4c534531") || s.starts_with("4c534532")) {
            return (
                400,
                err("este faro exige sobre cifrado (e2e1: marca LSE1/LSE2)"),
            );
        }
    }
    let canon = format!(
        "RELAY-ENVIO/v1\n{}\n{}\n{}\n{}\n{}",
        clave.trim().to_ascii_lowercase(),
        para,
        digest_hex(&sobre),
        ts.trim(),
        seq.trim()
    );
    // La firma se comprueba ANTES de mirar `^FLOTA`. Al revés, un cliente
    // anónimo distinguiría "nodo inexistente" (404) de "firma mala" (401) y
    // podría censar la flota sin credenciales. Orden: identidad primero,
    // después el mundo.
    let de = match puerta(host, clave, nodo, firma, ts, seq, &canon) {
        Ok(d) => d,
        Err(e) => return (401, err(&e)),
    };
    // El destinatario tiene que ser un nodo conocido: un buzón abierto a
    // cualquier nombre es un vertedero que nadie vacía.
    if get_str(host, "FLOTA", &[para.as_str(), "clave"]).trim().is_empty() {
        return (404, err(&format!("el nodo destino {para} no esta en ^FLOTA")));
    }

    let n = get_i(host, "RELAY", &["seq"]) + 1;
    let id = n.to_string();
    set_str(host, "RELAY", &["msg", &id, "para"], &para);
    set_str(host, "RELAY", &["msg", &id, "de"], &de);
    set_str(host, "RELAY", &["msg", &id, "ts"], &epoch_secs().to_string());
    set_str(host, "RELAY", &["msg", &id, "sobre"], &sobre);
    set_str(host, "RELAY", &["seq"], &id);

    if n % PODA_CADA == 0 {
        poda(host, n);
    }
    (
        200,
        serde_json::json!({"ok": true, "id": n, "de": de, "para": para}).to_string(),
    )
}

/// `GET /relay?desde=N` — recoger los sobres propios posteriores a `N`.
///
/// Canon: `RELAY-LECTURA/v1\n<clave>\n<desde>\n<ts>\n<seq>`
///
/// El destinatario es **quien firma**. No se acepta ningún parámetro de nodo:
/// si se aceptara, el que firma podría cambiarlo y leer el correo ajeno.
pub fn recoge(
    host: &Arc<Mutex<MemoryHost>>,
    clave: &str,
    nodo: &str,
    firma: &str,
    ts: &str,
    seq: &str,
    consulta: &str,
) -> (u16, String) {
    let desde_req = consulta
        .split('&')
        .find_map(|kv| kv.strip_prefix("desde="))
        .and_then(|v| v.trim().parse::<i64>().ok())
        .unwrap_or(0)
        .max(0);
    let canon = format!(
        "RELAY-LECTURA/v1\n{}\n{}\n{}\n{}",
        clave.trim().to_ascii_lowercase(),
        desde_req,
        ts.trim(),
        seq.trim()
    );
    let yo = match puerta(host, clave, nodo, firma, ts, seq, &canon) {
        Ok(d) => d,
        Err(e) => return (401, err(&e)),
    };

    let total = get_i(host, "RELAY", &["seq"]);
    // Un nodo nuevo (desde=0) no descarga el buzón entero: los últimos MAX_LOTE.
    let desde = if desde_req == 0 {
        (total - MAX_LOTE + 1).max(0)
    } else {
        desde_req
    };
    let mut msgs = Vec::new();
    let mut id = desde + 1;
    while id <= total {
        let idc = id.to_string();
        if get_str(host, "RELAY", &["msg", &idc, "para"]) == yo {
            msgs.push(serde_json::json!({
                "id": id,
                "de": get_str(host, "RELAY", &["msg", &idc, "de"]),
                "ts": get_str(host, "RELAY", &["msg", &idc, "ts"]),
                "sobre": get_str(host, "RELAY", &["msg", &idc, "sobre"]),
            }));
        }
        id += 1;
    }
    let n = msgs.len();
    (
        200,
        serde_json::json!({
            "nodo": yo,
            "desde": desde_req,
            "seq": total,
            "n": n,
            "mensajes": msgs,
        })
        .to_string(),
    )
}

/// Borra los sobres caducados de una ventana acotada.
///
/// No se borra al entregar: si la respuesta se pierde por el camino, el sobre
/// desaparecería sin que nadie lo haya leído. Caduca por tiempo, que es lo que
/// no tiene efectos raros cuando la red va mal.
fn poda(host: &Arc<Mutex<MemoryHost>>, ultimo: i64) {
    let ahora = epoch_secs() as i64;
    let desde = (ultimo - 512).max(1);
    let mut id = desde;
    while id <= ultimo {
        let idc = id.to_string();
        let ts = get_str(host, "RELAY", &["msg", &idc, "ts"]);
        if ts.trim().is_empty() {
            id += 1;
            continue;
        }
        let t: i64 = ts.trim().parse().unwrap_or(0);
        if t > 0 && ahora - t > TTL_S {
            if let Ok(mut h) = host.lock() {
                let subs: Vec<Subscript> = ["msg", idc.as_str()]
                    .iter()
                    .map(|s| Subscript::String(s.to_string()))
                    .collect();
                let _ = h.kill("RELAY", &subs);
            }
        }
        id += 1;
    }
}

fn err(msg: &str) -> String {
    serde_json::json!({"error": msg}).to_string()
}
