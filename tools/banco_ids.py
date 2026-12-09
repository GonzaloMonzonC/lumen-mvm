#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Banco de identificadores: mide si el RAG encuentra el documento que HABLA
de un símbolo del MVM, no uno que lo menciona de pasada.

Motivo: el banco conceptual (30 preguntas) no puede ver estos cambios —sus
preguntas casi nunca nombran símbolos—, así que sin este banco cada ajuste del
tokenizador se validaba con casos sueltos elegidos a mano. Eso no es medir.

Uso:
    python tools/banco_ids.py --bin <ruta al lumen-mvm> \
        --corpus <dir con la pdb y carga.m> [--k 5]

Cada pregunta declara los ids aceptables. Se considera acierto si alguno de
ellos aparece entre los k primeros.

Referencia medida (9-dic-2026, corpus de las 102 rutinas + fichas/manual):
    MANUAL  hit@1 11/12   (falla $G: 819 usos, aparece en casi todos los docs)
    FICHAS  hit@1  7/10 · @3 8/10 · @5 10/10
    control sin fichas: @1 3/10 · @3 4/10 · @5 4/10
"""
import argparse
import pathlib
import re
import subprocess

BANCO_MANUAL = [
    ("Que hace $O", ["manual/$o"]),
    ("Que hace $D", ["manual/$d"]),
    ("Que hace $G", ["manual/$g"]),
    ("Para que sirve la intrinseca $TR", ["manual/$tr"]),
    ("Que hace $F", ["manual/$f"]),
    ("Para que sirve el device llm:call", ["manual/$device(llm:call)"]),
    ("Para que sirve el device http:get", ["manual/$device(http:get)"]),
    ("Para que sirve el device rag:query", ["manual/$device(rag:query)"]),
    ("Para que sirve el device llm:probe", ["manual/$device(llm:probe)"]),
    ("Que es el device ddp:pull", ["manual/$device(ddp:pull)"]),
    ("Que es el device mcp:call", ["manual/$device(mcp:call)"]),
    ("Para que sirve sys:top", ["manual/$device(sys:top)"]),
]

BANCO_FICHAS = [
    ("Que hace la rutina %AG", ["ficha/%ag", "routines/%ag.m"]),
    ("Que etiquetas tiene %AG", ["ficha/%ag"]),
    ("Que globales toca %AG", ["ficha/%ag"]),
    ("Que device usa %AG", ["ficha/%ag"]),
    ("Quien llama a %ARB", ["ficha/%arb"]),
    ("Que hace la rutina %ARB", ["ficha/%arb", "routines/%arb.m"]),
    ("Que globales toca %LV4", ["ficha/%lv4"]),
    ("Que etiquetas tiene %LV4", ["ficha/%lv4"]),
    ("Que hace la rutina %ML", ["ficha/%ml", "routines/%ml.m"]),
    ("Que hace la rutina %Z", ["ficha/%z", "routines/%z.m"]),
]


def corre(binario, db, pregunta, k):
    src = 'W $DEVICE("rag:query","%s","RAG",%d,"",0,"2")' % (pregunta, k)
    out = subprocess.run([binario, "-p", db, "-e", src],
                         capture_output=True, text=True, encoding="utf-8",
                         errors="replace", timeout=300).stdout
    ids = []
    for linea in out.split("\n"):
        m = re.match(r"^\s*([\d.]+)\s+(\S.*)$", linea)
        if m:
            ids.append((float(m.group(1)), m.group(2).strip().lower()))
    return ids


def mide(binario, nombre, banco, pdb, k):
    print("\n=== %s ===" % nombre)
    aciertos = {1: 0, 3: 0, k: 0}
    for pregunta, esperados in banco:
        ids = corre(binario, pdb, pregunta, k)
        pos = 0
        for n, (_s, did) in enumerate(ids, 1):
            if any(e in did for e in esperados):
                pos = n
                break
        for cota in aciertos:
            if 0 < pos <= cota:
                aciertos[cota] += 1
        print("  %-40s %-7s (top1: %s)"
              % (pregunta[:40], "ok@%d" % pos if pos else "FALLO",
                 ids[0][1][:44] if ids else "-"))
    n = len(banco)
    print("  ---> " + " · ".join("hit@%d %d/%d" % (c, aciertos[c], n)
                                 for c in sorted(aciertos)))
    return aciertos, n


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--bin", required=True, help="ruta al binario lumen-mvm")
    ap.add_argument("--corpus", required=True,
                    help="dir con la pdb (mismo nombre que el dir) o su ruta")
    ap.add_argument("--k", type=int, default=5)
    a = ap.parse_args()

    c = pathlib.Path(a.corpus)
    pdb = c if c.suffix else c / (c.name + ".db")
    if not pathlib.Path(pdb).exists():
        raise SystemExit("no existe la PDB: %s" % pdb)

    mide(a.bin, "MANUAL (intrinsecas y devices)", BANCO_MANUAL, str(pdb), a.k)
    mide(a.bin, "FICHAS (rutinas)", BANCO_FICHAS, str(pdb), a.k)
