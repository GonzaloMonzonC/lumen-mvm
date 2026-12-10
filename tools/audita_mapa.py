#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Audita una base contra el mapa documentado de espacios de nombres.

El mapa sale de `docs/pdb/espacios-de-nombres.md` (generado del código) y el
censo del propio nodo con `$DEVICE("pdb:censo")` en modo `--ro`.

    python tools/audita_mapa.py --bin ../ct-lp/release/lumen-mvm.exe \\
        --db ../expertos-demo/maat/maat.db --doc docs/pdb/espacios-de-nombres.md

Tres veredictos por espacio:

    OK              documento y base coinciden en profundidad
    DRIFT           la base tiene otra profundidad que la documentada
    NO DOCUMENTADO  existe en la base y el mapa no lo menciona

Se ejecuta sobre la base en solo lectura: auditar no debe poder cambiar nada.
"""
import argparse
import pathlib
import re
import subprocess


def mapa_documentado(doc: pathlib.Path):
    """{ns: profundidad} a partir de las filas de la tabla del documento."""
    mapa = {}
    texto = doc.read_text(encoding="utf-8", errors="replace")
    for m in re.finditer(r"^\|\s*`\^([A-Z][A-Z0-9_]*)`\s*\|\s*\d+\s*\|\s*\d+\s*\|\s*`([^`]+)`",
                         texto, re.M):
        ns, forma = m.group(1), m.group(2)
        if "(" in forma:
            mapa[ns] = forma.count(",") + 1
    return mapa


def censo(binario: str, db: str):
    """[(ns, profundidad)] del nodo, en solo lectura."""
    r = subprocess.run(
        [binario, "-p", db, "--ro", "-e", 'W $DEVICE("pdb:censo"),!'],
        capture_output=True, text=True, timeout=120,
    )
    salida = r.stdout + r.stderr
    filas = []
    for linea in salida.splitlines():
        m = re.match(r"ns=(\S+)\s+claves=(\d+)\s+prof=(\d+)", linea.strip())
        if m:
            filas.append((m.group(1), int(m.group(3))))
    return filas


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--bin", required=True)
    ap.add_argument("--db", required=True)
    ap.add_argument("--doc", default="docs/pdb/espacios-de-nombres.md")
    a = ap.parse_args()

    mapa = mapa_documentado(pathlib.Path(a.doc))
    filas = censo(a.bin, a.db)
    if not filas:
        print("no se pudo leer el censo de %s" % a.db)
        return 2

    ok, drift, nodoc = 0, [], []
    for ns, prof in filas:
        if ns not in mapa:
            nodoc.append((ns, prof))
        elif mapa[ns] != prof:
            drift.append((ns, mapa[ns], prof))
        else:
            ok += 1

    print("base: %s" % a.db)
    print("mapa: %d espacios · nodo: %d espacios" % (len(mapa), len(filas)))
    for ns, doc_p, real_p in drift:
        print("  DRIFT           %-12s documento=%d real=%d" % (ns, doc_p, real_p))
    for ns, prof in nodoc:
        print("  NO DOCUMENTADO  %-12s prof=%d" % (ns, prof))
    print("  ok: %d · drift: %d · no documentados: %d" % (ok, len(drift), len(nodoc)))
    return 0 if not drift else 1


if __name__ == "__main__":
    raise SystemExit(main())
