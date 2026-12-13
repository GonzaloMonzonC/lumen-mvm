"""Latencia de embeber UNA consulta con onnxruntime (camino en caliente).

Es el numero que decide si el nodo puede embeber la pregunta al vuelo:
- si son ~10 ms, cabe en cualquier peticion;
- si son ~100 ms, hay que pensarlo (la respuesta del nodo tarda 4 s, asi que
  seguiria siendo <3% del total).
"""
import glob
import os
import statistics
import tempfile
import time

import numpy as np
import onnxruntime as ort
from tokenizers import Tokenizer

CACHE = os.path.join(tempfile.gettempdir(), "fastembed_cache")
MODELO = glob.glob(os.path.join(
    CACHE, "*paraphrase-multilingual-MiniLM*", "snapshots", "*", "model_optimized.onnx"))
TOK = glob.glob(os.path.join(
    CACHE, "*paraphrase-multilingual-MiniLM*", "snapshots", "*", "tokenizer.json"))
if not MODELO or not TOK:
    raise SystemExit("no encuentro el modelo en la cache de fastembed")

t0 = time.time()
sess = ort.InferenceSession(MODELO[0], providers=["CPUExecutionProvider"])
tok = Tokenizer.from_file(TOK[0])
print("carga: %.0f ms · %.0f MB" % (1000 * (time.time() - t0), os.path.getsize(MODELO[0]) / 1048576))

preguntas = [
    "por que el foro no se pinta en M",
    "cuanto tarda una ruta dinamica antes de cortarse",
    "que protege contra repetir una llamada firmada",
    "que pasa si el razonamiento se come los tokens de salida",
]


def embebe(texto):
    e = tok.encode(texto)
    ids = np.array([e.ids[:256]], dtype=np.int64)
    mask = np.array([e.attention_mask[:256]], dtype=np.int64)
    tipos = np.zeros_like(ids)  # este modelo exige token_type_ids
    salida = sess.run(None, {"input_ids": ids, "attention_mask": mask,
                             "token_type_ids": tipos})
    return salida[0]


# calentamiento
embebe(preguntas[0])

tiempos = []
for _ in range(5):
    for p in preguntas:
        t0 = time.time()
        v = embebe(p)
        tiempos.append(1000 * (time.time() - t0))
print("dim=%d · %d medidas" % (len(v[0]), len(tiempos)))
print("mediana %.1f ms · min %.1f · max %.1f"
      % (statistics.median(tiempos), min(tiempos), max(tiempos)))
