#!/usr/bin/env python3
"""Evalua recuperacion SEMANTICA (coseno) sobre un banco, y la compara con lexico.

Lee corpus/vec_ids.npy + corpus/vec_mat.npy (generados por tools/emb_corpus.py).
No toca el nodo: mide el TECHO de lo que daria el híbrido ANTES de construirlo.
Si el techo no sube del 14,3% lexico, el trabajo de almacenar 25k vectores no se
justifica y se sabe aquí, no después.
"""
import json
import os
import re
import sys

import numpy as np
from fastembed import TextEmbedding

PAT = re.compile(r'S \^RAG\("doc","([^"]+)","texto"\)="(.*)"\s*$')
MODELO = os.environ.get("MODELO", "sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")
CORPUS = ["corpus/lumen-mvm.m", "corpus/lumen-protocol.m"]


def textos_del_corpus():
    """id -> texto. Solo hace falta para bancos con `clave` (verdad por termino)."""
    t = {}
    for r in CORPUS:
        with open(r, encoding="utf-8", errors="replace") as f:
            for linea in f:
                m = PAT.match(linea.rstrip("\n"))
                if m:
                    t[m.group(1)] = m.group(2).replace('""', '"')
    return t


def verdad_de(p, textos):
    """Rutas que cuentan como acierto para una pregunta."""
    if p.get("doc_origen"):
        return {p["doc_origen"]}
    clave = p["clave"].lower()
    return {i.rsplit("#", 1)[0] for i, txt in textos.items() if clave in txt.lower()}


def main():
    ruta_banco = sys.argv[1] if len(sys.argv) > 1 else "tools/bancos/banco_generado.json"
    banco = json.load(open(ruta_banco, encoding="utf-8"))
    ids = np.load("corpus/vec_ids.npy", allow_pickle=True)
    mat = np.load("corpus/vec_mat.npy")
    textos = textos_del_corpus()
    rutas = np.array([str(i).rsplit("#", 1)[0] for i in ids])
    print("corpus %d vectores de %d dims · banco %s (%d preguntas)"
          % (mat.shape[0], mat.shape[1], ruta_banco, len(banco)), flush=True)

    matn = mat / np.maximum(np.linalg.norm(mat, axis=1, keepdims=True), 1e-9)
    modelo = TextEmbedding(MODELO)
    qv = np.array(list(modelo.embed([p["pregunta"] for p in banco])), dtype=np.float32)
    qn = qv / np.maximum(np.linalg.norm(qv, axis=1, keepdims=True), 1e-9)
    sims = qn @ matn.T

    verdades = [verdad_de(p, textos) for p in banco]
    sin_verdad = sum(1 for v in verdades if not v)
    print("preguntas con verdad en el corpus: %d/%d"
          % (len(banco) - sin_verdad, len(banco)), flush=True)

    for k in (1, 2, 3, 5, 10, 20):
        aciertos = 0
        for n in range(len(banco)):
            if not verdades[n]:
                continue
            top = np.argpartition(-sims[n], k)[:k]
            if any(rutas[t] in verdades[n] for t in top):
                aciertos += 1
        n_eval = len(banco) - sin_verdad
        print("k=%2d  hit@k = %5.1f%%  (%d/%d)"
              % (k, 100 * aciertos / max(n_eval, 1), aciertos, n_eval), flush=True)


if __name__ == "__main__":
    main()
