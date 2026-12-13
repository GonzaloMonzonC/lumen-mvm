#!/usr/bin/env python3
"""Compara dos variantes EMPAREJADAS (misma pregunta en las dos) con McNemar.

Por qué: dos porcentajes con IC solapados no dicen nada cuando las medidas son
de las MISMAS preguntas. Si el 30% -> 37% son 5 preguntas DISTINTAS que se
arreglan y 0 que se rompen, es señal; si son 8 que se arreglan y 3 que se
rompen, es ruido. McNemar exacto responde eso y nada más.

Uso:
  python tools/compara_variantes.py target/det_orig.json target/det_union.json \
      --a original --b union
"""
import argparse
import json
import math


def mcnemar_exacto(b, c):
    """p de dos colas para H0: mismas probabilidades (X~Bin(b+c, 0.5))."""
    n = b + c
    if n == 0:
        return 1.0
    k = min(b, c)
    cola = sum(math.comb(n, i) for i in range(k + 1)) / (2 ** n)
    return min(1.0, 2 * cola)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("det_a")
    ap.add_argument("det_b")
    ap.add_argument("--a", dest="na", default="A")
    ap.add_argument("--b", dest="nb", default="B")
    ap.add_argument("--k", default="hit10")
    a = ap.parse_args()

    da = json.load(open(a.det_a, encoding="utf-8"))
    db = json.load(open(a.det_b, encoding="utf-8"))
    if len(da) != len(db):
        raise SystemExit("detalles de distinto tamano: %d vs %d" % (len(da), len(db)))
    for x, y in zip(da, db):
        if x["origen"] != y["origen"]:
            raise SystemExit("las preguntas no estan alineadas en i=%d" % x["i"])

    campo = a.k
    ha = sum(1 for r in da if r[campo])
    hb = sum(1 for r in db if r[campo])
    solo_a = sum(1 for x, y in zip(da, db) if x[campo] and not y[campo])
    solo_b = sum(1 for x, y in zip(da, db) if y[campo] and not x[campo])
    p = mcnemar_exacto(solo_a, solo_b)
    ma = sum(1.0 / r["rank"] for r in da if r["rank"]) / len(da)
    mb = sum(1.0 / r["rank"] for r in db if r["rank"]) / len(db)

    print("n = %d · metrica = %s" % (len(da), campo))
    print("  %-12s %d/%d (%.0f%%)" % (a.na, ha, len(da), 100.0 * ha / len(da)))
    print("  %-12s %d/%d (%.0f%%)" % (a.nb, hb, len(db), 100.0 * hb / len(db)))
    print("  solo %-8s %d   ·   solo %-8s %d" % (a.na, solo_a, a.nb, solo_b))
    print("  McNemar exacto p = %.4f %s" % (p, "(significativo al 5%)" if p < 0.05 else "(NO significativo)"))
    print("  MRR            %.3f -> %.3f" % (ma, mb))


if __name__ == "__main__":
    main()
