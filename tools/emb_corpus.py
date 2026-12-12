#!/usr/bin/env python3
"""Embebe el corpus completo y guarda ids + matriz de vectores en .npy.

Es la mitad "cara" del experimento (medido: ~70 ms/trozo en un i7, ~45 ms en el
asus). Se hace UNA vez y sirve para medir hit@k semantico sin tocar el nodo.
"""
import os
import re
import sys
import time

import numpy as np
from fastembed import TextEmbedding

PAT = re.compile(r'S \^RAG\("doc","([^"]+)","texto"\)="(.*)"\s*$')
MODELO = os.environ.get("MODELO", "sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")


def carga(rutas):
    ids, textos = [], []
    for r in rutas:
        with open(r, encoding="utf-8", errors="replace") as f:
            for linea in f:
                m = PAT.match(linea.rstrip("\n"))
                if m:
                    ids.append(m.group(1))
                    textos.append(m.group(2).replace('""', '"'))
    return ids, textos


def main():
    ids, textos = carga(["corpus/lumen-mvm.m", "corpus/lumen-protocol.m"])
    print("trozos:", len(ids), flush=True)

    t0 = time.time()
    modelo = TextEmbedding(MODELO)
    print("modelo cargado en %.1f s" % (time.time() - t0), flush=True)

    t0 = time.time()
    vecs = np.zeros((len(textos), 384), dtype=np.float32)
    lote = 512
    for i in range(0, len(textos), lote):
        trozo = textos[i:i + lote]
        for j, v in enumerate(modelo.embed(trozo, batch_size=64)):
            vecs[i + j] = v
        hecho = i + len(trozo)
        if hecho % 5120 == 0 or hecho == len(textos):
            vel = hecho / max(time.time() - t0, 1e-9)
            print("  %d/%d · %.0f trozos/s · quedan %.1f min"
                  % (hecho, len(textos), vel, (len(textos) - hecho) / max(vel, 1e-9) / 60),
                  flush=True)

    np.save("corpus/vec_ids.npy", np.array(ids, dtype=object), allow_pickle=True)
    np.save("corpus/vec_mat.npy", vecs)
    print("guardado: %d vectores de %d dims en %.1f min"
          % (len(ids), vecs.shape[1], (time.time() - t0) / 60), flush=True)


if __name__ == "__main__":
    main()
