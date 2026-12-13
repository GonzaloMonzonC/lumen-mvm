#!/usr/bin/env python3
"""BM25 de referencia (réplica del scorer del motor) sobre el corpus real.

Para qué: separar «el RANKING es malo» de «la PUERTA/el LLM lo estropean».
Mide hit@k y MRR del índice, sin nodo, sin LLM, determinista.

Réplica fiel de `rag_tokens` + BM25 de lumen-m-light (host.rs):
  · lower + pliegue de acentos, no alfanumérico -> espacio
  · identificadores `%x` `^x` `$x` como token `~id` (aditivo)
  · palabras de >=3 chars, o 2 si llevan dígito; fuera si están en STOP
  · idf = ln(1 + (N - df + 0.5)/(df + 0.5))
  · score = Σ idf·(tf·(k1+1))/(tf + k1·(1-b+b·dl/avgdl))  ÷ masa_idf(consulta)
    con k1=1.2, b=0.75 — el score queda en ~0..2, como el del motor.

Uso:
  python tools/bm25_baseline.py --corpus corpus/lumen-mvm.m \
      --corpus corpus/lumen-protocol.m --banco tools/bancos/banco_generado.json
"""
import argparse
import json
import math
import re
import unicodedata
from collections import defaultdict

STOP = set("""de la el los las del al un una unos unas que qué y o en es por con para se su sus
lo como cómo mas más pero le ya este esta esto si sí porque entre cuando cuándo muy sin sobre
también tambien me hasta hay donde dónde quien quién desde todo nos durante todos les ni contra
otros otra otro otras ese esa eso ante ellos ella mi antes algunos yo tanto estos estas mucho
quienes nada muchos cual poco estar algo solo sólo ser fue son han pues así aqui aquí alli allí""".split())

PAT = re.compile(r'S \^RAG\("doc","([^"]+)","texto"\)="(.*)"\s*$')
ID = re.compile(r"[%^$][\w:]+")


def tokens(s):
    low = unicodedata.normalize("NFD", s.lower())
    low = "".join(c for c in low if unicodedata.category(c) != "Mn")
    ids = ["~" + m.group(0).lower() for m in ID.finditer(low)]
    prosa = []
    for w in re.sub(r"[^0-9a-z]+", " ", low).split():
        n = len(w)
        ident = n == 2 and any(c.isdigit() for c in w)
        if (n >= 3 or ident) and w not in STOP:
            prosa.append(w)
    return ids + prosa


def carga(rutas):
    docs = []
    for r in rutas:
        with open(r, encoding="utf-8", errors="replace") as f:
            for linea in f:
                m = PAT.match(linea.rstrip("\n"))
                if m:
                    docs.append((m.group(1), m.group(2)))
    return docs


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--corpus", action="append", required=True)
    ap.add_argument("--banco", required=True)
    ap.add_argument("--ks", default="1,3,5,10")
    ap.add_argument("--solo-origenes", action="store_true",
                    help="restringe el corpus a los ficheros que el banco cita: mide el "
                         "efecto de la DENSIDAD de distractores con el mismo BM25")
    a = ap.parse_args()

    docs = carga(a.corpus)
    if a.solo_origenes:
        banco_prev = json.load(open(a.banco, encoding="utf-8"))
        orig = {(p.get("doc_origen") or "").split("#")[0] for p in banco_prev} - {""}
        antes = len(docs)
        docs = [d for d in docs if d[0].split("#")[0] in orig]
        print("corpus restringido a los %d ficheros del banco: %d -> %d trozos"
              % (len(orig), antes, len(docs)))
    N = len(docs)
    post = defaultdict(list)          # termino -> [(doc, tf)]
    dl = [0] * N
    for i, (_, txt) in enumerate(docs):
        tf = defaultdict(int)
        for t in tokens(txt):
            tf[t] += 1
        dl[i] = sum(tf.values())
        for t, f in tf.items():
            post[t].append((i, f))
    avgdl = max(1.0, sum(dl) / N)
    print("corpus: %d trozos · %d terminos · avgdl=%.1f" % (N, len(post), avgdl))

    K1, B = 1.2, 0.75
    df = {t: len(v) for t, v in post.items()}

    def idf(t):
        d = df.get(t, 0)
        return math.log(1.0 + (N - d + 0.5) / (d + 0.5))

    banco = json.load(open(a.banco, encoding="utf-8"))
    ks = [int(x) for x in a.ks.split(",")]
    aciertos = {k: 0 for k in ks}
    mrr = 0.0
    validas = 0
    scores_dudosos = []

    for p in banco:
        q = p["pregunta"]
        origen = (p.get("doc_origen") or "").split("#")[0]
        if not origen:
            continue
        validas += 1
        q_set = []
        for t in tokens(q):
            if t not in q_set:
                q_set.append(t)
        masa = sum(idf(t) for t in q_set) or 1.0
        sc = defaultdict(float)
        for t in q_set:
            it = idf(t)
            for (i, f) in post.get(t, ()):
                sc[i] += it * (f * (K1 + 1)) / (f + K1 * (1 - B + B * dl[i] / avgdl))
        orden = sorted(sc.items(), key=lambda x: -x[1])[:max(ks)]
        ruta_por_rank = [docs[i][0].split("#")[0] for i, _ in orden]
        for k in ks:
            if origen in ruta_por_rank[:k]:
                aciertos[k] += 1
        if origen in ruta_por_rank:
            mrr += 1.0 / (ruta_por_rank.index(origen) + 1)
        if orden and len(scores_dudosos) < 3:
            scores_dudosos.append((round(orden[0][1] / masa, 3), origen not in ruta_por_rank))

    print("preguntas con verdad: %d" % validas)
    for k in ks:
        print("  hit@%-2d = %2d/%d (%.0f%%)" % (k, aciertos[k], validas, 100.0 * aciertos[k] / validas))
    print("  MRR    = %.3f" % (mrr / max(1, validas)))
    print("  (score normalizado del top-1 / ¿falló?, muestra):", scores_dudosos)


if __name__ == "__main__":
    main()
