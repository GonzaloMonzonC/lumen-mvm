#!/usr/bin/env python3
"""Mide la RECUPERACION de un nodo LUMEN, sin LLM.

Por que existe: medir hit@k preguntando por el chat mete la varianza del modelo
en un numero que pertenece al indice. Medido el 12-dic-2026: dos pasadas
identicas del banco conceptual dieron 69% y 55%. Esto llama a la herramienta
`rag_query` del nodo (mismo camino que la memoria: device rag:query), que
devuelve los ids recuperados en milisegundos y de forma determinista.

La verdad sale del CORPUS, no de mi memoria: para cada pregunta se calculan los
documentos que contienen su termino clave, y un acierto es que el top-k traiga
alguno de ellos.

Uso (barrido de parametros, 27 combinaciones en segundos):
  URL=http://192.168.1.20:8142/mcp CLAVE_FILE=clave.key NODO=l13 \
  python tools/banco_recuperacion.py --corpus corpus/lumen-mvm.m \
      --banco tools/bancos/banco_conceptual.json --barrer
"""
import argparse
import json
import os
import re
import sys
import time
import urllib.request

from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
from cryptography.hazmat.primitives.serialization import Encoding, PublicFormat

URL = os.environ.get("URL", "")
NODO = os.environ.get("NODO", "l13")


def semilla():
    for l in open(os.environ.get("CLAVE_FILE", "clave.key"), encoding="utf-8"):
        l = l.strip()
        if l and not l.startswith("#"):
            return bytes.fromhex(l)
    raise SystemExit("clave vacia")


def llamar(tool, args):
    sk = Ed25519PrivateKey.from_private_bytes(semilla())
    pub = sk.public_key().public_bytes(Encoding.Raw, PublicFormat.Raw).hex()
    ts = int(time.time())
    seq = int(time.time() * 1_000_000)  # microsegundos: dos llamadas seguidas no chocan
    canon = "MCP-CALL/v1\n%s\n%s\n%s\n%d\n%d" % (
        pub, tool, json.dumps(args, separators=(",", ":"), ensure_ascii=False), ts, seq)
    cuerpo = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "tools/call",
                         "params": {"name": tool, "arguments": args}},
                        ensure_ascii=False).encode()
    req = urllib.request.Request(URL, data=cuerpo, method="POST", headers={
        "Content-Type": "application/json",
        "X-Lumen-Clave": pub, "X-Lumen-Nodo": NODO,
        "X-Lumen-Firma": sk.sign(canon.encode()).hex(),
        "X-Lumen-Ts": str(ts), "X-Lumen-Seq": str(seq),
    })
    with urllib.request.urlopen(req, timeout=60) as r:
        d = json.loads(r.read().decode())
    if "error" in d:
        raise SystemExit("error MCP: %s" % d["error"])
    txt = d["result"]["content"][0]["text"]
    try:
        return json.loads(txt)
    except Exception:
        return {"raw": txt}


def carga_corpus(rutas):
    docs = {}
    pat = re.compile(r'S \^RAG\("doc","([^"]+)","texto"\)="(.*)"\s*$')
    for r in rutas:
        with open(r, encoding="utf-8", errors="replace") as f:
            for linea in f:
                m = pat.match(linea.rstrip("\n"))
                if m:
                    docs[m.group(1)] = m.group(2)
    return docs


def ruta_de(d):
    return d.rsplit("#", 1)[0]


def verdad(docs, clave):
    k = clave.lower()
    return {ruta_de(d) for d, t in docs.items() if k in t.lower()}


def evalua(banco, docs, k, pct):
    """hit@k y MRR sobre el banco, con una sola llamada por pregunta."""
    aciertos, mrr, sin_nada, sin_verdad, fallos = 0, 0.0, 0, 0, []
    for p in banco:
        vd = verdad(docs, p["clave"])
        if not vd:
            sin_verdad += 1
            continue
        r = llamar("rag_query", {"pregunta": p["pregunta"], "k": k, "min_pct": pct})
        ids = r.get("ids") or []
        if not ids:
            sin_nada += 1
        rutas = [i.rsplit("#", 1)[0] if "#" in i else i for i in ids]
        pos = next((n for n, rt in enumerate(rutas, 1) if rt in vd), None)
        if pos:
            aciertos += 1
            mrr += 1.0 / pos
        else:
            fallos.append({"pregunta": p["pregunta"], "clave": p["clave"],
                           "trajo": rutas[:k], "esperaba": sorted(vd)[:3]})
    n = len(banco) - sin_verdad
    return {"k": k, "min_pct": pct, "n": n, "aciertos": aciertos,
            "hit": aciertos / n if n else 0.0,
            "mrr": mrr / n if n else 0.0,
            "vacio": sin_nada, "fallos": fallos}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--corpus", action="append", required=True)
    ap.add_argument("--banco", required=True)
    ap.add_argument("--k", type=int, default=2)
    ap.add_argument("--min-pct", type=float, default=50)
    ap.add_argument("--barrer", action="store_true")
    ap.add_argument("--out", default="")
    a = ap.parse_args()

    if not URL:
        raise SystemExit("falta URL (p.ej. URL=http://192.168.1.20:8142/mcp)")
    docs = carga_corpus(a.corpus)
    banco = json.load(open(a.banco, encoding="utf-8"))
    print("corpus %d trozos · banco %d preguntas · destino %s"
          % (len(docs), len(banco), URL), flush=True)

    if not a.barrer:
        r = evalua(banco, docs, a.k, a.min_pct)
        print("k=%d min_pct=%.0f → hit@k=%.1f%%  MRR=%.3f  vacias=%d/%d"
              % (r["k"], r["min_pct"], 100 * r["hit"], r["mrr"], r["vacio"], r["n"]))
        for f in r["fallos"][:5]:
            print("  FALLO:", f["pregunta"][:60], "→ trajo", f["trajo"][:2])
        if a.out:
            json.dump(r, open(a.out, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
        return

    print("\n k  min_pct   hit@k    MRR   vacias", flush=True)
    tabla = []
    for k in (1, 2, 3, 4, 5):
        for pct in (0, 30, 40, 50, 60, 70):
            r = evalua(banco, docs, k, pct)
            tabla.append({kk: r[kk] for kk in ("k", "min_pct", "hit", "mrr", "vacio", "n")})
            print("%2d  %5.0f   %6.1f%%  %.3f   %3d/%d"
                  % (r["k"], r["min_pct"], 100 * r["hit"], r["mrr"], r["vacio"], r["n"]),
                  flush=True)
    if a.out:
        json.dump(tabla, open(a.out, "w", encoding="utf-8"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
