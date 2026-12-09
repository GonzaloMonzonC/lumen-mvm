//! Descubrimiento de nodos sobre el protocolo (ADR-004).
//!
//! Sustituye a `lan_bg` + `lumen-m-light::lan`: el anuncio va **firmado**
//! (ed25519), lleva **capacidades** y el socket de escucha está abierto siempre.
//!
//! Decisiones de integración:
//!
//! - **Sólo anuncia el proceso de larga vida** (`--serve`). Dos procesos del
//!   mismo nodo compartirían `clave.key` y sus `seq` chocarían: el par vería
//!   anuncios alternos como replay. `-e`, `--cron` y `--chat` no anuncian.
//! - La **identidad vive en un fichero** (`clave.key`, 0600), nunca en la PDB
//!   (ADR-003). Si no existe, se crea y se avisa: hay que respaldarla.
//! - `^NODOS` gana `cap`, `confianza`, `clave`, `seq` y `ts`. Quien decide la
//!   confianza es `^FLOTA` (`RegistroPdb::contiene_clave`), no este módulo.

use std::sync::{Mutex, OnceLock};

use lumen_mlight::{Host, MemoryHost};
use lumen_nodo_lib::anuncio::{cap as capm, PerfilRed, Rol};
use lumen_nodo_lib::identidad::Identidad;
use lumen_nodo_lib::servicio_anuncio::{Config as CfgDesc, Recibido, Servicio};

static SERVICIO: OnceLock<Mutex<Option<Servicio>>> = OnceLock::new();

fn cfg_str(host: &MemoryHost, clave: &str) -> Option<String> {
    use lumen_mlight::Subscript;
    host.get("CONFIG", &[Subscript::String(clave.to_string())])
        .ok()
        .flatten()
        .map(|v| v.as_string())
        .map(|s| s.trim().to_string())
        .filter(|s| !s.is_empty())
}

fn nombre_maquina() -> String {
    for v in ["COMPUTERNAME", "HOSTNAME"] {
        if let Ok(s) = std::env::var(v) {
            if !s.trim().is_empty() {
                return s.trim().to_lowercase();
            }
        }
    }
    "nodo".to_string()
}

/// Máscara de capacidades **derivada del estado**, no de una lista fija.
///
/// ADR-004 §3: una capacidad anunciada es una promesa que el nodo debe poder
/// cumplir. Prometer de menos también es mentir, y además deja sin uso el
/// enrutamiento por capacidades: si ningún nodo anuncia `rag`, preguntar
/// «quién tiene corpus» no tiene respuesta. Por eso se encienden los bits que
/// el nodo **ya cumple de hecho**, comprobados aquí al arrancar.
fn capacidades_reales(host: &MemoryHost, puerto: u16) -> u32 {
    // Suelo: todo nodo ejecuta M y consume MCP.
    let mut cap = capm::MVM | capm::MCP_CLIENT;

    // Escuchar en un puerto significa servir inferencia y exponer MCP.
    // (ADR-004 §5: estas capacidades exigen `puerto > 0`.)
    if puerto > 0 {
        cap |= capm::LLM_SERVE | capm::MCP_SERVER;
    }

    // RAG: sólo si está activado Y hay corpus indexado de verdad. `^RAG` con
    // datos es la prueba; `rag_scope` sólo dice si está permitido.
    //
    // Ojo con `$DATA`: devuelve 1, 10 **o** 11 según tenga valor y/o hijos.
    // `^RAG("doc",1,"texto")` da **10** (descendientes sin valor propio), así
    // que exigir 11 dejaba fuera justo el caso normal de un corpus indexado.
    let alcance = cfg_str(host, "rag_scope").unwrap_or_else(|| "*".to_string());
    if alcance.trim() != "-" && matches!(host.data("RAG", &[]), Ok(d) if d != 0) {
        cap |= capm::RAG;
    }

    // Cron: sólo si hay trabajos programados en `^CRON`.
    if matches!(host.data("CRON", &[]), Ok(d) if d != 0) {
        cap |= capm::CRON;
    }

    cap
}

/// Arranca el servicio de descubrimiento. Idempotente.
///
/// Devuelve `false` si no arranca o si el perfil es incoherente; en ese caso el
/// nodo sigue funcionando sin descubrimiento (mejor eso que no arrancar por un
/// problema de red, que es lo que hacía el latido viejo).
pub fn arrancar(host: &MemoryHost, puerto: u16) -> bool {
    // Identidad para el anuncio: `nodo_id` manda; si no está, `nombre_nodo` —el
    // que el usuario escribe y el que /health reporta—; el hostname solo es el
    // último recurso. Antes se saltaba `nombre_nodo` y una instalación limpia
    // salía con /health «nuevo» y descubrimiento «l13»: dos nombres para el
    // mismo nodo (medido el 9-dic-2026).
    let id = cfg_str(host, "nodo_id")
        .or_else(|| cfg_str(host, "nombre_nodo"))
        .unwrap_or_else(nombre_maquina);
    // Capacidades: `^CONFIG("net_cap")` manda (lista con nombres). Si no está,
    // se DERIVAN del estado real del nodo, no de una lista fija.
    let cap = match cfg_str(host, "net_cap") {
        Some(txt) => match capm::desde_nombres(&txt) {
            Ok(m) => m,
            Err(e) => {
                eprintln!("[lan] ^CONFIG(net_cap) inválido: {e}");
                return false;
            }
        },
        None => capacidades_reales(host, puerto),
    };
    let rol = if puerto > 0 { Rol::Hub } else { Rol::Edge };
    let perfil = PerfilRed { rol, puerto, cap };
    if let Err(e) = perfil.validar() {
        eprintln!("[lan] perfil de red incoherente: {e}");
        return false;
    }

    let ruta = std::env::var("LUMEN_CLAVE").unwrap_or_else(|_| "clave.key".to_string());
    let (yo, creada) = match Identidad::cargar_o_crear(&ruta) {
        Ok(v) => v,
        Err(e) => {
            eprintln!("[lan] no puedo usar la clave {ruta}: {e}");
            return false;
        }
    };
    if creada {
        eprintln!("[lan] CLAVE NUEVA en {ruta} — respáldala: es la identidad de este nodo");
    }

    // Interfaz para unirse al grupo multicast: en Windows es OBLIGATORIA (sin
    // ella el join puede irse a la tarjeta equivocada). Por defecto, la IP de
    // salida del sistema; `LUMEN_LAN_IFACE=192.168.1.x` la fuerza.
    let interfaz = std::env::var("LUMEN_LAN_IFACE")
        .ok()
        .map(|s| s.trim().to_string())
        .filter(|s| !s.is_empty())
        .unwrap_or_else(ip_local);
    if interfaz.is_empty() {
        eprintln!("[lan] no puedo deducir la IP local (usa LUMEN_LAN_IFACE): descubrimiento sin arrancar");
        return false;
    }

    let mut cfg = CfgDesc::nueva(&interfaz);
    if let Ok(v) = std::env::var("LUMEN_LAN_CADA") {
        if let Ok(n) = v.trim().parse::<u64>() {
            cfg.cada_s = n;
        }
    }

    match Servicio::arrancar(yo, &id, puerto, cap, cfg) {
        Ok(s) => {
            let k = s.clave_publica();
            eprintln!(
                "[lan] {} · id={} · clave={}",
                s.resumen(),
                id,
                hex16(&k)
            );
            let m = SERVICIO.get_or_init(|| Mutex::new(None));
            if let Ok(mut g) = m.lock() {
                *g = Some(s);
            }
            true
        }
        Err(e) => {
            eprintln!("[lan] no arranca el descubrimiento: {e}");
            false
        }
    }
}

fn hex16(k: &[u8; 32]) -> String {
    let mut s = String::with_capacity(16);
    for b in &k[..8] {
        s.push_str(&format!("{b:02x}"));
    }
    s
}

/// IP local de salida (la que el sistema usaría para ir fuera).
fn ip_local() -> String {
    use std::net::UdpSocket;
    UdpSocket::bind("0.0.0.0:0")
        .and_then(|s| {
            s.connect("8.8.8.8:80")?;
            s.local_addr()
        })
        .map(|a| a.ip().to_string())
        .unwrap_or_default()
}

/// Retira los avistamientos pendientes (vacío si el servicio no arrancó).
pub fn drenar() -> Vec<Recibido> {
    let Some(m) = SERVICIO.get() else {
        return Vec::new();
    };
    match m.lock() {
        Ok(g) => match g.as_ref() {
            Some(s) => s.drenar(),
            None => Vec::new(),
        },
        Err(p) => match p.into_inner().as_ref() {
            Some(s) => s.drenar(),
            None => Vec::new(),
        },
    }
}
