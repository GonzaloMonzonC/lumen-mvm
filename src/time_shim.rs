//! Shim de `clock_gettime` para kernels antiguos (Synology DS216se, kernel 3.2).
//!
//! 🐛 Causa raíz (diagnosticada 13-sep-2026 con sondas en la NAS):
//!   - El kernel de DSM (3.2.101, armada370) tiene el **vDSO de reloj roto**:
//!     llamar a la función del vDSO devuelve EINVAL.
//!   - musl (1.2.x) usa el vDSO sin fallback a syscall → `clock_gettime` EINVAL
//!     → `std::time::SystemTime::now()` panickea en Rust.
//!   - El syscall clásico 263 (SYS_clock_gettime) SÍ funciona (verificado).
//!
//! ✅ Fix: sustituir el símbolo `clock_gettime` en el binario final por esta
//!    implementación que **salta el vDSO** y usa directamente el syscall 263.
//!    El layout es el **time32** (musl b32/arm por defecto: `time_t = i32`,
//!    `c_long = i32` → `{tv_sec: i32, tv_nsec: i32}`, 8 bytes) — NO usar el
//!    layout `{i64,i64}`: el llamante lee `tv_nsec` en el offset 4.
//!
//! ⚠️ Solo se compila para `linux + arm` (32 bits). En el resto de plataformas
//!    este módulo queda vacío y no hace nada.

#![allow(dead_code)]

#[cfg(all(target_os = "linux", target_arch = "arm"))]
mod imp {
    use std::os::raw::{c_int, c_long};

    /// `struct timespec` time32 de musl b32/arm (lo que espera el llamante).
    #[repr(C)]
    pub struct Timespec {
        pub tv_sec: i32,
        pub tv_nsec: i32,
    }

    #[repr(C)]
    struct Ts32 {
        tv_sec: i32,
        tv_nsec: i32,
    }

    extern "C" {
        fn syscall(num: c_long, ...) -> c_long;
    }

    /// Sustituto de clock_gettime: SOLO syscall clásico 263, sin vDSO.
    #[no_mangle]
    pub unsafe extern "C" fn clock_gettime(clk: c_int, tp: *mut Timespec) -> c_int {
        let mut t32 = Ts32 { tv_sec: 0, tv_nsec: 0 };
        let r = syscall(263, clk, &mut t32 as *mut Ts32);
        if r == 0 {
            (*tp).tv_sec = t32.tv_sec;
            (*tp).tv_nsec = t32.tv_nsec;
        }
        r as c_int
    }
}
