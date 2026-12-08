//! time_probe_b2 — verificación del shim corregido (layout time32) + cruce de relojes:
//! raw (syscall 263) vs Instant vs SystemTime alrededor de un sleep de 500 ms.
//! El shim vive en src/time_shim.rs.
//!
//! Compilar: cargo zigbuild --release --target armv7-unknown-linux-musleabi --bin time_probe_b2

#[path = "../time_shim.rs"]
mod time_shim;

use std::os::raw::c_long;
use std::time::{Duration, Instant, SystemTime};

#[repr(C)]
struct Ts32 {
    tv_sec: i32,
    tv_nsec: i32,
}

extern "C" {
    fn syscall(num: c_long, ...) -> c_long;
}

fn raw(clk: i32) -> (i32, i32) {
    unsafe {
        let mut t = Ts32 { tv_sec: 0, tv_nsec: 0 };
        syscall(263, clk, &mut t as *mut Ts32);
        (t.tv_sec, t.tv_nsec)
    }
}

fn dms(a: (i32, i32), b: (i32, i32)) -> f64 {
    (b.0 - a.0) as f64 * 1000.0 + (b.1 - a.1) as f64 / 1e6
}

#[cfg(not(all(target_os = "linux", target_arch = "arm")))]
fn main() {
    println!("time_probe_b2: solo aplica a Linux/ARM 32-bit (diagnóstico NAS); sin efecto aquí.");
}

#[cfg(all(target_os = "linux", target_arch = "arm"))]
fn main() {
    println!("== time_probe_b2 ==");
    let m0 = raw(1);
    let r0 = raw(0);
    let i0 = Instant::now();
    let s0 = SystemTime::now();
    std::thread::sleep(Duration::from_millis(500));
    let m1 = raw(1);
    let r1 = raw(0);
    let ie = i0.elapsed();
    let se = s0.elapsed().map(|d| d.as_millis());

    println!("(sleep de 500 ms entre lecturas)");
    println!("MONOTONIC raw : {}.{:09} -> {}.{:09}   delta={:.3} ms", m0.0, m0.1, m1.0, m1.1, dms(m0, m1));
    println!("REALTIME  raw : {}.{:09} -> {}.{:09}   delta={:.3} ms", r0.0, r0.1, r1.0, r1.1, dms(r0, r1));
    println!("Instant delta : {}.{:06} s", ie.as_secs(), ie.subsec_micros());
    println!("SystemTime delta : {se:?} ms");

    // El veredicto: ¿coinciden los deltas con los raw? (esperado ~500 ms)
    let ok_i = (ie.as_millis() as i64 - 500).unsigned_abs() < 100;
    let ok_s = matches!(se, Ok(v) if (v as i64 - 500).unsigned_abs() < 100);
    println!("VEREDICTO: Instant={} SystemTime={}",
        if ok_i { "OK" } else { "MAL" },
        if ok_s { "OK" } else { "MAL" });
    println!("FIN b2");
}
