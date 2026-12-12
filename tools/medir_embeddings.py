"""Mide el coste de embeber el corpus: ms/trozo y extrapolacion a 25k."""
import re
import sys
import time

from fastembed import TextEmbedding

PAT = re.compile(r'S \^RAG\("doc","([^"]+)","texto"\)="(.*)"\s*$')
N = int(sys.argv[1]) if len(sys.argv) > 1 else 100
MODELO = sys.argv[2] if len(sys.argv) > 2 else "intfloat/multilingual-e5-small"

textos = []
for f in ("corpus/lumen-mvm.m", "corpus/lumen-protocol.m"):
    with open(f, encoding="utf-8", errors="replace") as fh:
        for linea in fh:
            m = PAT.match(linea.rstrip("\n"))
            if m and len(m.group(2)) > 120:
                textos.append(m.group(2).replace('""', '"'))
print("trozo de muestra:", N, "· modelo:", MODELO, flush=True)

t0 = time.time()
modelo = TextEmbedding(MODELO)
t_modelo = time.time() - t0
print("carga del modelo: %.1f s" % t_modelo, flush=True)

t0 = time.time()
vecs = list(modelo.embed(textos[:N]))
t_emb = time.time() - t0
dim = len(vecs[0])
por_trozo = t_emb / N
print("dim=%d · %.2f s para %d · %.1f ms/trozo" % (dim, t_emb, N, 1000 * por_trozo), flush=True)
print("extrapolacion a 25.227 trozos: %.1f min" % (25227 * por_trozo / 60), flush=True)
