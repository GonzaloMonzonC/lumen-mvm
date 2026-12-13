#!/usr/bin/env python3
"""Tabla del barrido de umbral: parafraseadas vs control, con IC95.

Uso:
  python tools/resume_barrido.py                      # target/barrido_*.json
  python tools/resume_barrido.py 'target/v4_*.json'

Por cada umbral saca:
  · generado: aciertos (con IC de Wilson), sin cita, y acierto cuando cita
  · control : cuántas se abstienen (NO_CONSTA) y cuántas citan

La lectura que importa: bajar el umbral sólo sirve si SUBEN los aciertos y el
control sigue absteniéndose. Si las citas suben y los aciertos no, el umbral
metía ruido en el prompt, no evidencia.
"""
import glob
import json
import math
import re
import sys


def wilson(k, n, z=1.96):
    if n == 0:
        return (0.0, 0.0)
    p = k / n
    den = 1 + z * z / n
    c = (p + z * z / (2 * n)) / den
    h = z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / den
    return (100 * max(0.0, c - h), 100 * min(1.0, c + h))


def umbral_de(ruta):
    """35 de 'target/barrido_35.json'. Sin regex sobre todo el nombre: eso dio
    '435' al leer 'v4_35.json' (se comía el 4 de la versión)."""
    m = re.search(r"(\d+)\s*\.json$", ruta)
    return m.group(1) if m else ruta


def fila(ruta):
    d = json.load(open(ruta, encoding="utf-8"))
    g = d.get("generado", [])
    c = d.get("control", [])
    n, nc = len(g), len(c)
    ok = sum(1 for r in g if r["acierto"])
    sinc = sum(1 for r in g if not r["citas"])
    okc = sum(1 for r in g if r["acierto"] and r["citas"])
    err = sum(1 for r in g if r.get("error"))
    cnc = sum(1 for r in c if r.get("no_consta"))
    cc = sum(1 for r in c if r["citas"])
    ms = sorted(r["ms"] for r in g) or [0]
    return dict(n=n, ok=ok, ic=wilson(ok, n), sinc=sinc, con=n - sinc, okc=okc,
                err=err, nc=nc, cnc=cnc, cc=cc, med=ms[len(ms) // 2])


def main():
    patron = sys.argv[1] if len(sys.argv) > 1 else "target/barrido_*.json"
    rutas = [r for r in glob.glob(patron) if not r.endswith("banco_20.json")]
    if not rutas:
        print("no hay ficheros que casen con", patron)
        return
    print("| min_pct | parafraseadas: aciertos | IC95 | sin cita | acierto si cita | control: NO_CONSTA | control: cita | mediana |")
    print("|---|---|---|---|---|---|---|---|")
    for r in sorted(rutas, key=umbral_de):
        v = umbral_de(r)
        f = fila(r)
        if f["n"] == 0:
            continue
        print("| %s | %d/%d (%.0f%%) | %.0f–%.0f | %d/%d (%.0f%%) | %d/%d (%.0f%%) | %d/%d | %d/%d | %d ms |"
              % (v, f["ok"], f["n"], 100.0 * f["ok"] / f["n"], f["ic"][0], f["ic"][1],
                 f["sinc"], f["n"], 100.0 * f["sinc"] / f["n"],
                 f["okc"], f["con"], 100.0 * f["okc"] / max(1, f["con"]),
                 f["cnc"], f["nc"], f["cc"], f["nc"], f["med"]))
        if f["err"]:
            print("   (umbral %s: %d pregunta(s) con error de transporte)" % (v, f["err"]))


if __name__ == "__main__":
    main()
