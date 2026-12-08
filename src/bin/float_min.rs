//! float_min — repro mínimo del SIGILL: imprime paso a paso y MORIRÁ en el
//! primer paso que el PJ4B no soporte. Comparar musleabihf (hard) vs musleabi (soft).
//!
//! Compilar: cargo zigbuild --release --target <target> --bin float_min

fn main() {
    println!("v1 vivo");
    let x = 1.5f64 + 2.5;
    println!("v2 f64 suma -> {x}");
    let y = (3i32 - 1) as f64;
    println!("v3 cast i32->f64 -> {y}");
    let t = 7i32 / 2;
    println!("v4 div por constante (int) -> {t}");
    let n = std::env::args().count() as i32 + 7;
    let d = n / 3;
    println!("v5 div por variable (int) -> {d}");
    let f = 10.0f64 / 4.0;
    println!("v6 div f64 -> {f}");
    let c = 2.5f64;
    let mac = 3.0f64 * c + 1.25; // candidato a FMA (VFPv4) si hay contracción
    println!("v7 mul+add (¿fma?) -> {mac}");
    let g = x.sqrt();
    println!("v8 sqrt -> {g}");
    let s = format!("{:.3}", std::f64::consts::PI);
    println!("v9 format f64 -> {s}");
    let q = (1234567u64 as f64).round() as u64;
    println!("v10 round -> {q}");
    let big: f64 = (1..1000).map(|i| i as f64).sum();
    println!("v11 bucle f64 sum -> {big}");
    println!("v12 FIN");
}
