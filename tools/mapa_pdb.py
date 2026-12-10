#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Convierte el mapa documentado (espacios-de-nombres.md) en globales ^MAPA.

Sirve para auditar: el documento dice que ^RAG tiene 3 niveles; el censo de un
nodo dice cuántos tiene de verdad. Si no coinciden, uno de los dos está viejo.

    python tools/mapa_pdb.py --doc docs/pdb/espacios-de-nombres.md --salida mapa.m

Genera sentencias M:  S ^MAPA("<NS>","prof")=<n>
"""
import argparse
import pathlib
import re


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--doc", default="docs/pdb/espacios-de-nombres.md")
    ap.add_argument("--salida", default="mapa.m")
    a = ap.parse_args()

    texto = pathlib.Path(a.doc).read_text(encoding="utf-8", errors="replace")
    lineas = []
    # filas de la tabla: | `^NS` | usos | ficheros | `^NS(<...>)` |
    for m in re.finditer(r"^\|\s*`\^([A-Z][A-Z0-9_]*)" + r"`\s*\|\s*\d+\s*\|\s*\d+\s*\|\s*`([^`]+)`",
                         texto, re.M):
        ns, forma = m.group(1), m.group(2)
        niveles = forma.count(",") + 1 if "(" in forma and forma.strip("()") else 0
        if niveles:
            lineas.append('S ^MAPA("%s","prof")=%d' % (ns, niveles))
            lineas.append('S ^MAPA("%s","forma")="%s"' % (ns, forma.replace('"', "'")))
    pathlib.Path(a.salida).write_text("\n".join(lineas) + "\n", encoding="utf-8")
    print("mapa: %d espacios documentados -> %s" % (len(lineas) // 2, a.salida))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
