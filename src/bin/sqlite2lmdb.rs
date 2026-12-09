//! sqlite2lmdb — conversor one-shot PDB del nodo: SQLite (_globals) → LMDB (motor M-Light).
//!
//! Copia 1:1: `ns` + `subkey` (BLOB, ya codificado por el motor) + `value` (TEXT)
//! tal cual los escribe el nodo — misma convención que el backend LMDB directo
//! (`value.as_string()`), así que el conversor NO reinterpreta nada.
//!
//! Uso:
//!   sqlite2lmdb <pdb.sqlite> <dir.lmdb> [--verify N]
//!
//! - Lee en modo READ-ONLY (seguro con nodos vivos; para snapshot 100% consistente
//!   con WAL activo, copiar antes con `sqlite3 db ".backup copia.db"`).
//! - Escrituras LMDB en lotes de 10.000 en UNA write-txn por lote (rápido en HDD).
//! - Verificación: cuenta de claves + muestreo aleatorio byte a byte (N filas).
//!
//! Exit code: 0 = OK · 1 = fallo/verificación con diferencias · 2 = uso.

// 🐛 Kernel 3.2 (DS216se): clock_gettime vía vDSO devuelve EINVAL → panic en
// Instant/SystemTime. El shim usa el syscall clásico 263 (igual que lumen-mvm).
#[path = "../time_shim.rs"]
mod time_shim;

use lumen_mlight::lmdb_store::LmdbStore;
use rusqlite::types::ValueRef;
use rusqlite::OpenFlags;
use std::time::Instant;

fn col_bytes(vr: ValueRef) -> Vec<u8> {
    match vr {
        ValueRef::Blob(b) => b.to_vec(),
        ValueRef::Text(t) => t.to_vec(),
        ValueRef::Null => Vec::new(),
        ValueRef::Integer(i) => i.to_string().into_bytes(),
        ValueRef::Real(f) => f.to_string().into_bytes(),
    }
}

fn row_to_item(row: &rusqlite::Row) -> (String, Vec<u8>, Vec<u8>) {
    let ns: String = row.get(0).unwrap_or_default();
    let subkey = col_bytes(row.get_ref(1).expect("subkey"));
    let value = col_bytes(row.get_ref(2).expect("value"));
    (ns, subkey, value)
}

fn main() {
    let args: Vec<String> = std::env::args().collect();
    if args.len() < 3 {
        eprintln!("uso: sqlite2lmdb <pdb.sqlite> <dir.lmdb> [--verify N]");
        std::process::exit(2);
    }
    let src = &args[1];
    let dest = &args[2];
    let verify_n: usize = if let Some(i) = args.iter().position(|a| a == "--verify") {
        args.get(i + 1).and_then(|v| v.parse().ok()).unwrap_or(20)
    } else {
        20
    };

    let t0 = Instant::now();
    let conn = match rusqlite::Connection::open_with_flags(
        src,
        OpenFlags::SQLITE_OPEN_READ_ONLY | OpenFlags::SQLITE_OPEN_URI,
    ) {
        Ok(c) => c,
        Err(e) => {
            eprintln!("abrir sqlite {src}: {e}");
            std::process::exit(1);
        }
    };
    let total: i64 = conn
        .query_row("SELECT COUNT(*) FROM _globals", [], |r| r.get(0))
        .unwrap_or_else(|e| {
            eprintln!("contar filas (¿es una PDB del nodo? falta tabla _globals): {e}");
            std::process::exit(1);
        });
    println!("· origen: {src} → {total} filas");
    if total == 0 {
        println!("· nada que convertir");
        return;
    }

    let mut store = match LmdbStore::open(dest) {
        Ok(s) => s,
        Err(e) => {
            eprintln!("abrir/crear lmdb {dest}: {e}");
            std::process::exit(1);
        }
    };

    let mut stmt = conn
        .prepare("SELECT ns, subkey, value FROM _globals")
        .expect("prepare select");
    let mut rows = stmt.query([]).expect("query select");
    let mut batch: Vec<(String, Vec<u8>, Vec<u8>)> = Vec::with_capacity(10_000);
    let mut done: u64 = 0;
    let mut non_blob_subkeys = 0u64;
    while let Some(row) = rows.next().expect("row") {
        let (ns, subkey, value) = row_to_item(row);
        if matches!(row.get_ref(1), Ok(ValueRef::Text(_))) {
            non_blob_subkeys += 1;
        }
        batch.push((ns, subkey, value));
        if batch.len() >= 10_000 {
            match store.put_many(&batch) {
                Ok(n) => done += n as u64,
                Err(e) => {
                    eprintln!("put_many: {e}");
                    std::process::exit(1);
                }
            }
            batch.clear();
        }
    }
    if !batch.is_empty() {
        match store.put_many(&batch) {
            Ok(n) => done += n as u64,
            Err(e) => {
                eprintln!("put_many final: {e}");
                std::process::exit(1);
            }
        }
    }

    let keys = store.count().unwrap_or(0);
    let dt = t0.elapsed().as_millis();
    println!("· copiadas {done} filas en {dt} ms (subkeys no-BLOB legadas: {non_blob_subkeys})");
    let counts_ok = keys >= done;
    println!(
        "· LMDB: {keys} claves → {}",
        if counts_ok { "OK" } else { "⚠️ FALTAN CLAVES" }
    );

    // Verificación por muestreo aleatorio: byte a byte
    let mut vstmt = match conn.prepare("SELECT ns, subkey, value FROM _globals ORDER BY RANDOM() LIMIT ?1")
    {
        Ok(s) => s,
        Err(e) => {
            eprintln!("prepare verify: {e}");
            std::process::exit(1);
        }
    };
    let mut vrows = vstmt.query([verify_n as i64]).expect("query verify");
    let mut ok = 0usize;
    let mut bad = 0usize;
    while let Some(row) = vrows.next().expect("vrow") {
        let (ns, subkey, value) = row_to_item(row);
        match store.get_raw_subkey(&ns, &subkey) {
            Ok(Some(v)) if v == value => ok += 1,
            Ok(Some(_v)) => {
                bad += 1;
                eprintln!("   ✗ valor distinto: ns={ns}");
            }
            Ok(None) => {
                bad += 1;
                eprintln!("   ✗ falta clave: ns={ns}");
            }
            Err(e) => {
                bad += 1;
                eprintln!("   ✗ error leyendo: {e}");
            }
        }
    }
    println!("· verificación muestral: {ok} OK / {bad} mal (de hasta {verify_n})");

    if counts_ok && bad == 0 {
        println!("✅ conversión OK — {dest} listo para el nodo (lumen-mvm -p {dest})");
        std::process::exit(0);
    } else {
        eprintln!("❌ conversión con problemas — revisa arriba");
        std::process::exit(1);
    }
}
