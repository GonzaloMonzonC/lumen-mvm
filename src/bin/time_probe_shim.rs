//! time_probe_shim — prueba del SHIM de `clock_gettime` para kernels antiguos
//! (Synology DS216se, kernel 3.2). El shim vive en src/time_shim.rs.
//!
//! Compilar: cargo zigbuild --release --target armv7-unknown-linux-musleabi --bin time_probe_shim

#[path = "../time_shim.rs"]
mod time_shim;

fn main() {
    println!("== time_probe_shim ==");

    let r = std::panic::catch_unwind(|| {
        std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .map(|d| d.as_secs())
            .ok()
    });
    println!("SystemTime::now  -> {r:?}");

    let r = std::panic::catch_unwind(|| {
        let t = std::time::Instant::now();
        std::thread::sleep(std::time::Duration::from_millis(120));
        t.elapsed().as_millis()
    });
    println!("Instant 120ms    -> {r:?}");

    println!("FIN shim probe");
}
