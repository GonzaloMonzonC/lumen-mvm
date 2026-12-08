//! time_probe — diagnóstico del reloj para kernels antiguos (Synology DS216se,
//! kernel 3.2 + musl time64). SOLO diagnóstico: imprime qué mecanismo falla.
//!
//! Compilar: cargo zigbuild --release --target armv7-unknown-linux-musleabihf --bin time_probe

#![allow(dead_code, unused_imports)]

use std::os::raw::{c_int, c_long};

#[repr(C)]
struct Ts32 {
    tv_sec: i32,
    tv_nsec: i32,
}

#[repr(C)]
struct Ts64 {
    tv_sec: i64,
    tv_nsec: i64,
}

#[repr(C)]
struct Timeval {
    tv_sec: i32,
    tv_usec: i32,
}

#[repr(C)]
struct Timezone {
    tz_minuteswest: i32,
    tz_dsttime: i32,
}

extern "C" {
    fn syscall(num: c_long, ...) -> c_long;
    // la de musl (probe A NO define clock_gettime → enlaza la de la libc)
    fn clock_gettime(clk: c_int, tp: *mut Ts64) -> c_int;
    fn time(tloc: *mut i32) -> i32;
}

#[cfg(not(all(target_os = "linux", target_arch = "arm")))]
fn main() {
    println!("time_probe: solo aplica a Linux/ARM 32-bit (diagnóstico NAS); sin efecto aquí.");
}

#[cfg(all(target_os = "linux", target_arch = "arm"))]
fn main() {
    println!("== time_probe (armv7) ==");

    let r = std::panic::catch_unwind(|| {
        std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .map(|d| d.as_secs_f64())
            .ok()
    });
    println!("SystemTime::now  -> {r:?}");

    let r = std::panic::catch_unwind(|| {
        let t = std::time::Instant::now();
        t.elapsed().as_millis()
    });
    println!("Instant::now     -> {r:?}");

    unsafe {
        for clk in [0i32, 1] {
            let mut ts = Ts32 { tv_sec: 0, tv_nsec: 0 };
            let r = syscall(263, clk, &mut ts as *mut Ts32);
            println!("syscall 263 clk={clk} -> {r} (ts={}.{:09})", ts.tv_sec, ts.tv_nsec);
        }

        let mut ts64 = Ts64 { tv_sec: 0, tv_nsec: 0 };
        let r = syscall(403, 1i32, &mut ts64 as *mut Ts64);
        println!("syscall 403 clk=1 -> {r} (-38=ENOSYS -22=EINVAL -14=EFAULT)");

        let mut tv = Timeval { tv_sec: 0, tv_usec: 0 };
        let mut tz = Timezone { tz_minuteswest: 0, tz_dsttime: 0 };
        let r = syscall(78, &mut tv as *mut Timeval, &mut tz as *mut Timezone);
        println!("syscall 78 gettimeofday -> {r} (tv_sec={})", tv.tv_sec);

        let mut ts = Ts64 { tv_sec: 0, tv_nsec: 0 };
        let r = clock_gettime(1, &mut ts);
        let errno = std::io::Error::last_os_error().raw_os_error();
        println!("musl clock_gettime clk=1 -> {r} errno={errno:?}");

        let t = time(std::ptr::null_mut());
        println!("musl time() -> {t}");
    }

    println!("FIN probe");
}
