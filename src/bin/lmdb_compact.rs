//! lmdb_compact — compacta una PDB LMDB (omite páginas libres y renumera).
//!
//! LMDB nunca devuelve páginas al sistema: el fichero solo crece y se reutiliza
//! por dentro. En el nodo Neferu eso dejó 1.352 MiB de fichero con ~250 MiB de
//! datos vivos (7 nodos obsoletos por fila viva). `mdb_env_copy2` con
//! MDB_CP_COMPACT escribe un fichero nuevo solo con lo alcanzable.
//!
//! Uso:
//!   lmdb_compact <dir_pdb> <fichero_salida> [mapsize_mb]
//!
//! Se puede ejecutar con el servicio VIVO: abre el origen en solo-lectura y
//! escribe en otro fichero. La sustitución es un renombrado aparte.
//!
//! OJO: el tamaño de `pgno_t` forma parte del formato. Un LMDB creado por un
//! proceso de 32 bits SOLO lo abre otro de 32 bits. Este binario debe ser
//! i686/ARMv7 para la PDB del NAS, nunca x86_64.

use std::path::Path;

use heed::{CompactionOption, EnvOpenOptions};

fn main() {
    let args: Vec<String> = std::env::args().collect();
    if args.len() < 3 {
        eprintln!("uso: lmdb_compact <dir_pdb> <fichero_salida> [mapsize_mb]");
        std::process::exit(2);
    }
    let origen = &args[1];
    let destino = &args[2];
    let mapsize_mb: usize = args
        .get(3)
        .and_then(|s| s.trim().parse().ok())
        .or_else(|| std::env::var("LUMEN_LMDB_MAPSIZE_MB").ok().and_then(|s| s.trim().parse().ok()))
        .unwrap_or(1400);

    let antes = tam_fichero(Path::new(origen).join("data.mdb").as_path());
    println!("origen : {origen}  ({} B)", antes);

    let mut opts = EnvOpenOptions::new();
    opts.map_size(mapsize_mb * 1024 * 1024).max_dbs(4);
    // Abrimos en lectura/escritura A PROPÓSITO: un env de solo lectura no puede
    // ejecutar mdb_reader_check, y esta PDB llegó a tener la tabla de lectores
    // agotada por slots de procesos muertos (MDB_READERS_FULL en la propia
    // producción). Sin limpiar, la copia falla al pedir su primer lector.
    // No se escribe nada: copy_to_path usa una transacción de lectura.
    let env = match unsafe { opts.open(origen) } {
        Ok(e) => e,
        Err(e) => {
            eprintln!("error abriendo {origen}: {e}");
            eprintln!("(¿mapa menor que el fichero? mapsize={mapsize_mb} MB · en 32 bits el tope es 1400)");
            std::process::exit(1);
        }
    };
    match env.clear_stale_readers() {
        Ok(n) => println!("lectores obsoletos liberados: {n}"),
        Err(e) => println!("aviso: no se pudieron limpiar lectores obsoletos: {e}"),
    }

    match env.copy_to_path(destino, CompactionOption::Enabled) {
        Ok(_) => {
            let despues = tam_fichero(Path::new(destino));
            println!("destino: {destino}  ({despues} B)");
            if antes > 0 {
                println!(
                    "reduccion: {:.1}%  ({:.1} MiB -> {:.1} MiB)",
                    100.0 * (antes as f64 - despues as f64) / antes as f64,
                    antes as f64 / 1048576.0,
                    despues as f64 / 1048576.0
                );
            }
        }
        Err(e) => {
            eprintln!("error compactando: {e}");
            eprintln!("(MDB_CP_COMPACT falla si el entorno tiene una fuga de paginas)");
            std::process::exit(1);
        }
    }
}

fn tam_fichero(p: &Path) -> u64 {
    std::fs::metadata(p).map(|m| m.len()).unwrap_or(0)
}
