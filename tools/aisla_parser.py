#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Aísla la línea que rompe el parser de M-Light (las etiquetas dejan de existir).

Método: se construye una rutina con las primeras N líneas del fichero sospechoso
más una etiqueta SONDA al final. Si la sonda resuelve, ese prefijo se parseó bien;
si no, el fallo está en las primeras N líneas. Bisección sobre N.

    python tools/aísla_parser.py --fichero routines/%FORO.m --bin <lumen-mvm>
"""
import argparse
import pathlib
import shutil
import subprocess
import tempfile

PROBE = "\nSONDA ; etiqueta de prueba\n Q 1\n"


def prueba(binario: str, lineas: list[str], nombre: str = "%BIS") -> bool:
    """¿Registra el parser la etiqueta SONDA con este prefijo?"""
    d = pathlib.Path(tempfile.mkdtemp(prefix="bis_"))
    try:
        texto = "".join(lineas)
        # el nombre de la rutina tiene que ser el del fichero
        texto = texto.replace("%FORO", nombre, 1) if texto.startswith("%FORO") else texto
        (d / (nombre + ".m")).write_text(texto + PROBE, encoding="utf-8")
        r = subprocess.run(
            [binario, "-p", str(d / "b.db"), "-r", str(d), "-e", f"W $$SONDA^{nombre}(),!"],
            capture_output=True, text=True, timeout=60)
        salida = (r.stdout + r.stderr)
        return "unknown label" not in salida and "1" in r.stdout
    finally:
        shutil.rmtree(d, ignore_errors=True)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--fichero", required=True)
    ap.add_argument("--bin", required=True)
    o = ap.parse_args()

    lineas = pathlib.Path(o.fichero).read_text(encoding="utf-8").splitlines(True)
    print(f"fichero: {o.fichero} · {len(lineas)} líneas")

    if not prueba(o.bin, lineas):
        print("el fichero COMPLETO ya rompe (como se esperaba)")
    else:
        print("ojo: el fichero completo compila — no hay nada que aislar")
        return 0

    # bisección: buscamos la primera N en la que el prefijo deja de compilar
    lo, hi = 1, len(lineas)
    if prueba(o.bin, lineas[:lo]):
        while lo + 1 < hi:
            mid = (lo + hi) // 2
            if prueba(o.bin, lineas[:mid]):
                lo = mid
            else:
                hi = mid
        print(f"\nrompe a partir de la línea {hi}:")
        for i in range(max(0, hi - 3), min(len(lineas), hi + 1)):
            marca = ">>>" if i == hi - 2 else "   "
            print(f" {marca} {i+1:4d}: {lineas[i].rstrip()[:100]}")
    else:
        print("la primera línea ya rompe")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
