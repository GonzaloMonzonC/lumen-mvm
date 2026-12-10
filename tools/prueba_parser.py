#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Prueba construcciones sueltas contra el parser de M-Light.

Cada caso va en su propia rutina: si una rompe, las demás no se contaminan.
"""
import pathlib
import shutil
import subprocess
import tempfile

BIN = "C:/Users/gonzalo/ct-lp/release/lumen-mvm.exe"

CASOS = [
    ("Q con texto",            ' Q "b"'),
    ("Q con concatenación",    ' Q "b"_"c"'),
    ("Q con función",          ' Q $E("xyz",1,2)'),
    ("Q concat + función",     ' Q "b"_$E("xyz",1,2)'),
    ("I + Q texto",            ' I 1 Q "b"'),
    ("I + Q concat",           ' I 1 Q "b"_"c"'),
    ("I + Q concat+func",      ' I 1 Q "b"_$E("xyz",1,2)'),
    ("función en línea aparte",' S Y=$E("xyz",1,2) Q "b"_Y'),
    ("Q con $P y comillas",    ' Q $P("a-""b""-c","-",2)'),
    ("Q con concat de $P",     ' Q "x"_$P("a-b","-",2)_"z"'),
]


def prueba(codigo: str) -> tuple[bool, str]:
    d = pathlib.Path(tempfile.mkdtemp(prefix="cp_"))
    try:
        (d / "%CP.m").write_text("%CP ; caso\n" + codigo + "\n", encoding="utf-8")
        r = subprocess.run([BIN, "-p", str(d / "b.db"), "-r", str(d),
                            "-e", "W $$^%CP,!".replace("$$^", "$$%CP^")],
                           capture_output=True, text=True, timeout=60)
        salida = (r.stdout + r.stderr).strip()
        ok = "unknown label" not in salida and "%CP" not in salida.split("\n")[0]
        return ok, salida.split("\n")[-1][:60]
    finally:
        shutil.rmtree(d, ignore_errors=True)


def main() -> int:
    # el primer label de la rutina es el nombre: para llamarla, una etiqueta
    for nombre, codigo in CASOS:
        ok, salida = prueba(codigo)
        print(f"{'OK  ' if ok else 'FALLA'} · {nombre:26s} · {salida}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
