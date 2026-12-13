#!/usr/bin/env python3
"""BM25 de referencia (réplica del scorer del motor) + expansión de consulta (RM3).

Para qué: separar «el RANKING es malo» de «la PUERTA/el LLM lo estropean», y
probar palancas sobre el ranking ANTES de tocar el motor.

Réplica fiel de `rag_tokens` + BM25 de lumen-m-light (host.rs):
  · lower + pliegue de acentos, no alfanumérico -> espacio
  · identificadores `%x` `^x` `$x` como token `~id` (aditivo)
  · palabras de >=3 chars, o 2 si llevan dígito; fuera si están en STOP
  · idf = ln(1 + (N - df + 0.5)/(df + 0.5))
  · score = Σ idf·(tf·(k1+1))/(tf + k1·(1-b+b·dl/avgdl))  ÷ masa_idf(consulta)
    con k1=1.2, b=0.75 — el score queda en ~0..2, como el del motor.

Expansión (pseudo-relevance feedback, estilo RM3/Bo1): se toma el top-N de la
primera pasada, se sacan los M términos con más peso P(w|R) = Σ_d P(d|q)·tf(w,d)/|d|
y se añaden a la consulta con peso W en una segunda pasada. Es reordenar, no
reindexar: si funciona, entra en el motor en pocas líneas.

Uso:
  python tools/bm25_baseline.py --corpus corpus/lumen-mvm.m \
      --corpus corpus/lumen-protocol.m --banco tools/bancos/banco_generado.json
  ... --prf-docs 10 --prf-terms 8 --prf-peso 0.3      # una config
  ... --barrer-prf                                    # tabla de configs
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


class Indice:
    def __init__(self, docs):
        self.docs = docs
        self.N = len(docs)
        self.post = defaultdict(list)
        self.dl = [0] * self.N
        self.tf_doc = []
        for i, (_, txt) in enumerate(docs):
            tf = defaultdict(int)
            for t in tokens(txt):
                tf[t] += 1
            self.tf_doc.append(tf)
            self.dl[i] = sum(tf.values())
            for t, f in tf.items():
                self.post[t].append((i, f))
        self.avgdl = max(1.0, sum(self.dl) / self.N)
        self.df = {t: len(v) for t, v in self.post.items()}

    def idf(self, t):
        d = self.df.get(t, 0)
        return math.log(1.0 + (self.N - d + 0.5) / (d + 0.5))

    def puntua(self, pesos, top):
        """pesos: {termino: peso}. Devuelve [(idx_doc, score)] ordenado desc."""
        K1, B = 1.2, 0.75
        sc = defaultdict(float)
        for t, w in pesos.items():
            it = self.idf(t) * w
            for (i, f) in self.post.get(t, ()):
                sc[i] += it * (f * (K1 + 1)) / (f + K1 * (1 - B + B * self.dl[i] / self.avgdl))
        return sorted(sc.items(), key=lambda x: -x[1])[:top]


def evalua(ix, banco, ks, prf_docs=0, prf_terms=0, prf_peso=0.3, df_max=0.25, detalle=None):
    aciertos = {k: 0 for k in ks}
    mrr = 0.0
    validas = 0
    exp_ejemplo = None
    for p in banco:
        origen = (p.get("doc_origen") or "").split("#")[0]
        if not origen:
            continue
        validas += 1
        q_set = []
        for t in tokens(p["pregunta"]):
            if t not in q_set:
                q_set.append(t)
        pesos = {t: 1.0 for t in q_set}

        if prf_docs and prf_terms:
            primera = ix.puntua(pesos, prf_docs)
            if primera:
                pesos_d = [s for _, s in primera]
                total = sum(pesos_d) or 1.0
                p_wr = defaultdict(float)
                for (idx, s) in primera:
                    dl = max(1, ix.dl[idx])
                    for t, f in ix.tf_doc[idx].items():
                        if t in pesos:
                            continue
                        if ix.df.get(t, 0) > df_max * ix.N:   # demasiado comun: no discrimina
                            continue
                        p_wr[t] += (s / total) * (f / dl)
                nuevos = sorted(p_wr.items(), key=lambda x: -x[1])[:prf_terms]
                for t, _ in nuevos:
                    pesos[t] = prf_peso
                if exp_ejemplo is None and nuevos:
                    exp_ejemplo = [t for t, _ in nuevos[:6]]

        orden = ix.puntua(pesos, max(ks))
        rutas = [ix.docs[i][0].split("#")[0] for i, _ in orden]
        for k in ks:
            if origen in rutas[:k]:
                aciertos[k] += 1
        if origen in rutas:
            mrr += 1.0 / (rutas.index(origen) + 1)
        if detalle is not None:
            # Detalle por pregunta: es lo que permite comparar dos variantes
            # EMPAREJADAS (misma pregunta en las dos), que es el unico test que
            # dice si +5 aciertos son 5 preguntas distintas o ruido.
            detalle.append({
                "i": validas - 1,
                "origen": origen,
                "rank": (rutas.index(origen) + 1) if origen in rutas else 0,
                "hit10": origen in rutas[:10],
                "hit1": origen in rutas[:1],
            })
    return aciertos, mrr / max(1, validas), validas, exp_ejemplo


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--corpus", action="append", required=True)
    ap.add_argument("--banco", required=True)
    ap.add_argument("--ks", default="1,3,5,10")
    ap.add_argument("--solo-origenes", action="store_true",
                    help="restringe el corpus a los ficheros que el banco cita")
    ap.add_argument("--prf-docs", type=int, default=0)
    ap.add_argument("--prf-terms", type=int, default=0)
    ap.add_argument("--prf-peso", type=float, default=0.3)
    ap.add_argument("--barrer-prf", action="store_true")
    ap.add_argument("--detalle", help="escribe el detalle por pregunta (para McNemar)")
    a = ap.parse_args()

    docs = carga(a.corpus)
    banco = json.load(open(a.banco, encoding="utf-8"))
    if a.solo_origenes:
        orig = {(p.get("doc_origen") or "").split("#")[0] for p in banco} - {""}
        antes = len(docs)
        docs = [d for d in docs if d[0].split("#")[0] in orig]
        print("corpus restringido a los %d ficheros del banco: %d -> %d trozos"
              % (len(orig), antes, len(docs)))

    ix = Indice(docs)
    print("corpus: %d trozos · %d terminos · avgdl=%.1f" % (ix.N, len(ix.post), ix.avgdl))
    ks = [int(x) for x in a.ks.split(",")]

    if a.barrer_prf:
        print("\n| configuración | " + " | ".join("hit@%d" % k for k in ks) + " | MRR |")
        print("|---|" + "---|" * (len(ks) + 1))
        base = evalua(ix, banco, ks)
        print("| sin expansión | " + " | ".join("%d/%d (%.0f%%)" % (base[0][k], base[2], 100.0 * base[0][k] / base[2]) for k in ks)
              + " | %.3f |" % base[1])
        for nd in (5, 10, 20):
            for nt in (5, 10):
                for w in (0.2, 0.3, 0.5):
                    ac, m, n, ej = evalua(ix, banco, ks, nd, nt, w)
                    print("| PRF N=%d M=%d w=%.1f | " % (nd, nt, w)
                          + " | ".join("%d/%d (%.0f%%)" % (ac[k], n, 100.0 * ac[k] / n) for k in ks)
                          + " | %.3f |" % m)
        print()
        return

    ac, m, n, ej = evalua(ix, banco, ks, a.prf_docs, a.prf_terms, a.prf_peso)
    for k in ks:
        print("  hit@%-2d = %2d/%d (%.0f%%)" % (k, ac[k], n, 100.0 * ac[k] / n))
    print("  MRR    = %.3f" % m)
    if ej:
        print("  terminos de expansion (ejemplo):", ej)
    if a.detalle:
        det = []
        evalua(ix, banco, ks, a.prf_docs, a.prf_terms, a.prf_peso, detalle=det)
        json.dump(det, open(a.detalle, "w", encoding="utf-8"), ensure_ascii=False, indent=0)
        print("  detalle:", a.detalle)


if __name__ == "__main__":
    main()
