//! Simulacion de FLOTA — N nodos reales, proceso por nodo, LMDB por nodo.
//!
//! ## Que simula
//!
//! Cada nodo es un **proceso `lumen-mvm` independiente** con su propia base LMDB,
//! escribiendo telemetria como un barco: muestras a 1 Hz durante un rato. Un
//! hub central recibe y verifica.
//!
//! No es un test unitario: es una simulacion operativa. Se lanza desde fuera
//! (`simular_flota.py`) porque necesita procesos reales y medir el sistema,
//! no funciones.
//!
//! ## Que se mide
//!
//! - Si los N nodos aguantan escribiendo a la vez sin errores.
//! - Cuanto tarda cada uno en escribir su bitacora.
//! - Si el hub recibe todo y no pierde nada.
//! - Memoria y CPU del conjunto.

use std::process::Command;

fn main() {
    let args: Vec<String> = std::env::args().collect();
    if args.len() < 4 {
        eprintln!("uso: {} <nodo> <n-muestras> <dir>", args[0]);
        std::process::exit(2);
    }
    let nodo = &args[1];
    let n: u64 = args[2].parse().expect("n");
    let dir = &args[3];

    // Cada nodo escribe su serie con su instancia, como un barco real.
    let inst = format!("inst-{nodo}");
    let script = format!(
        "F i=1:1:{n} S ^GPS(i)=\"{nodo}:lat=\"_(4100000+i)"
    );

    let t0 = std::time::SystemTime::now();
    let out = Command::new(std::env::current_exe().unwrap())
        .args(["-p", dir, "-e", &script])
        .output()
        .expect("lanzar lumen-mvm");

    let ms = std::time::SystemTime::now()
        .duration_since(t0)
        .map(|d| d.as_millis())
        .unwrap_or(0);

    println!(
        "nodo={nodo} muestras={n} instancia={inst} ms={ms} ok={}",
        out.status.success()
    );
}
