#!/usr/bin/env python3
"""¿De qué están hechos los términos que añade la reescritura?

Sirve para decidir si merece la pena endurecer el prompt ANTES de gastar 119
llamadas más: si el añadido son términos genéricos (que están en medio corpus y
no discriminan nada), limpiarlos tiene recorrido; si ya son discriminativos, el
prompt no es el problema.

Cruza tres cosas ya medidas, sin llamar al LLM:
  · los términos añadidos (reestrito menos original) y su df en el corpus
  · si la pregunta se ARREGLÓ o se ROMPIÓ con la unión (detalle emparejado)

Uso:
  python tools/diagnostico_reescritura.py --banco tools/bancos/banco120.json \
      --reescritas target/rw120_rw.json \
      --det-a target/det120_orig.json --det-b target/det120_union.json
"""
import argparse
import json
import sys

sys.path.insert(0, "tools")
from bm25_baseline import Indice, carga, tokens  # noqa: E402


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--banco", required=True)
    ap.add_argument("--reescritas", required=True)
    ap.add_argument("--det-a", required=True, help="detalle de la variante ORIGINAL")
    ap.add_argument("--det-b", required=True, help="detalle de la variante UNION")
    ap.add_argument("--corpus", action="append", default=[
        "corpus/lumen-mvm.m", "corpus/lumen-protocol.m"])
    a = ap.parse_args()

    ix = Indice(carga(a.corpus))
    N = ix.N
    generico = 0.25 * N
    banco = json.load(open(a.banco, encoding="utf-8"))
    rw = json.load(open(a.reescritas, encoding="utf-8"))
    da = json.load(open(a.det_a, encoding="utf-8"))
    db = json.load(open(a.det_b, encoding="utf-8"))

    grupos = {"arreglada": [], "rota": [], "igual": []}
    for i, p in enumerate(banco):
        orig = set(tokens(p["pregunta"]))
        rees = set(tokens(rw[i]["pregunta"]))
        nuevos = rees - orig
        en_corpus = [t for t in nuevos if ix.df.get(t, 0) > 0]
        disc = [t for t in en_corpus if ix.df.get(t, 0) <= generico]
        fuera = [t for t in nuevos if ix.df.get(t, 0) == 0]
        estado = ("arreglada" if db[i]["hit10"] and not da[i]["hit10"]
                  else "rota" if da[i]["hit10"] and not db[i]["hit10"] else "igual")
        grupos[estado].append((len(nuevos), len(en_corpus), len(disc), len(fuera),
                               [t for t in disc][:4]))

    print("corpus: %d trozos · 'generico' = df > %.0f (un 25%% del corpus)" % (N, generico))
    print("\n| grupo | n | terminos añadidos | en corpus | discriminativos | fuera del corpus |")
    print("|---|---|---|---|---|---|")
    for g, filas in grupos.items():
        if not filas:
            continue
        n = len(filas)
        print("| %s | %d | %.1f | %.1f | %.1f | %.1f |"
              % (g, n, sum(f[0] for f in filas) / n, sum(f[1] for f in filas) / n,
                 sum(f[2] for f in filas) / n, sum(f[3] for f in filas) / n))

    print("\nejemplos de discriminativos añadidos en las ARREGLADAS:")
    for f in grupos["arreglada"][:6]:
        print("   ", f[4])
    print("ejemplos en las IGUAL (no cambiaron):")
    for f in grupos["igual"][:4]:
        print("   ", f[4])


if __name__ == "__main__":
    main()
