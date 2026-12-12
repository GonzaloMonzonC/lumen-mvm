#!/usr/bin/env python3
"""Mide el defecto de VERDAD del banco: trozos con texto identico en varios ficheros.

El banco generado guarda `doc_origen` (fichero) y descarta el trozo (`clave`="").
Si el corpus tiene copias paralelas del mismo texto (lumen-protocol aparece en
`implementations/rust/...` y en `29n-cadences/mvm-29n/...`), una respuesta
correcta por el gemelo se cuenta como FALLO: el techo medido baja sin que el
motor tenga la culpa.

Uso:
  python tools/analiza_verdad_banco.py --corpus corpus/lumen-mvm.m \
      --corpus corpus/lumen-protocol.m --banco tools/bancos/banco_generado.json
"""
import argparse
import collections
import hashlib
import json
import re

PAT = re.compile(r'S \^RAG\("doc","([^"]+)","texto"\)="(.*)"\s*$')


def carga(rutas):
    trozos = []
    for r in rutas:
        with open(r, encoding="utf-8", errors="replace") as f:
            for linea in f:
                m = PAT.match(linea.rstrip("\n"))
                if m:
                    trozos.append((m.group(1), m.group(2)))
    return trozos


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--corpus", action="append", required=True)
    ap.add_argument("--banco", required=True)
    a = ap.parse_args()

    trozos = carga(a.corpus)
    por_hash = collections.defaultdict(set)
    for did, txt in trozos:
        por_hash[hashlib.sha1(txt.encode("utf-8", "replace")).hexdigest()].add(
            did.rsplit("#", 1)[0])
    afectados = sum(
        1 for _, txt in trozos
        if len(por_hash[hashlib.sha1(txt.encode("utf-8", "replace")).hexdigest()]) > 1)
    print("trozos: %d · textos en >1 fichero: %d · trozos afectados: %d (%.1f%%)"
          % (len(trozos), sum(1 for f in por_hash.values() if len(f) > 1),
             afectados, 100.0 * afectados / max(1, len(trozos))))

    banco = json.load(open(a.banco, encoding="utf-8"))
    # verdad ampliada por fichero: el fichero de origen + sus gemelos exactos
    gemelos = collections.defaultdict(set)
    for files in por_hash.values():
        if len(files) > 1:
            for f in files:
                gemelos[f] |= files - {f}
    con_gemelo = [p for p in banco
                  if gemelos.get(p.get("doc_origen", ""))]
    print("preguntas del banco: %d · con gemelo exacto del fichero: %d (%.1f%%)"
          % (len(banco), len(con_gemelo), 100.0 * len(con_gemelo) / max(1, len(banco))))
    for p in con_gemelo[:5]:
        print("  -", p["doc_origen"], "->", sorted(gemelos[p["doc_origen"]])[:2])


if __name__ == "__main__":
    main()
