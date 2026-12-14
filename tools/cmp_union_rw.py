#!/usr/bin/env python3
"""Compara UNION con reescritura VIEJA (rw120_rw.json) vs UNION-none (union_none.json)
en el MISMO corpus y con la MISMA verdad, emparejado."""
import glob
import json
import math
import re
import time
import urllib.request

from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
from cryptography.hazmat.primitives.serialization import Encoding, PublicFormat

MCP = "http://192.168.1.20:8142/mcp"
clave = "".join(l.strip() for l in open("clave.key", encoding="utf-8") if l.strip() and not l.startswith("#"))
sk = Ed25519PrivateKey.from_private_bytes(bytes.fromhex(clave))
pub = sk.public_key().public_bytes(Encoding.Raw, PublicFormat.Raw).hex()


def rq(preg, k=10):
    args = {"pregunta": preg, "k": k, "min_pct": 0, "debug": 1}
    ts, seq = str(int(time.time())), str(int(time.time() * 1000000))
    canon = "\n".join(["MCP-CALL/v1", pub, "rag_query",
                       json.dumps(args, ensure_ascii=False, separators=(",", ":")), ts, seq])
    cuerpo = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "tools/call",
                         "params": {"name": "rag_query", "arguments": args}}).encode()
    req = urllib.request.Request(MCP, data=cuerpo, method="POST", headers={
        "Content-Type": "application/json", "X-Lumen-Clave": pub, "X-Lumen-Nodo": "l13",
        "X-Lumen-Firma": sk.sign(canon.encode()).hex(), "X-Lumen-Ts": ts, "X-Lumen-Seq": seq})
    with urllib.request.urlopen(req, timeout=30) as r:
        d = json.loads(r.read().decode())
    t = json.loads(d["result"]["content"][0]["text"])
    return [m.group(1) for m in re.finditer(r"— \[([^\]]+)\] \(s=", t.get("raw", ""))]


docs = {}
for f in glob.glob("corpus/docu-*.m") + ["corpus/codigo-inventario.m"]:
    for l in open(f, encoding="utf-8", errors="replace"):
        m = re.match(r'S \^RAG\("doc","([^"]+)","texto"\)="(.*)"\s*$', l)
        if m:
            docs[m.group(1)] = m.group(2)


def ruta_de(d):
    return d.rsplit("#", 1)[0]


def verdad(clave_b):
    k = (clave_b or "").strip()
    if "#" in k:
        kk = ruta_de(k)
        return {ruta_de(d) for d in docs if ruta_de(d).endswith(kk) or kk in ruta_de(d)}
    return {ruta_de(d) for d, t in docs.items() if k and k.lower() in t.lower()}


viejo = json.load(open("target/rw120_rw.json", encoding="utf-8"))
nuevo = json.load(open("target/union_none.json", encoding="utf-8"))
qs = json.load(open("tools/bancos/banco120.json", encoding="utf-8"))

con_verdad = [(i, q) for i, q in enumerate(qs) if verdad(q.get("clave"))]
assert len(con_verdad) == len(nuevo["rw"]), (len(con_verdad), len(nuevo["rw"]))

ha = {"orig": 0, "viejo": 0, "none": 0}
hits = {"orig": [], "viejo": [], "none": []}
errores_viejo = 0
for (i, q), rw_none in zip(con_verdad, nuevo["rw"]):
    v = verdad(q.get("clave"))
    preg = q["pregunta"]
    ro = [ruta_de(x) for x in rq(preg)]
    rw_vieja = (viejo[i].get("pregunta") or "").strip()
    if viejo[i].get("error"):
        errores_viejo += 1
    u_vieja = [ruta_de(x) for x in rq((preg + " " + rw_vieja).strip())] if rw_vieja else ro
    u_none = [ruta_de(x) for x in rq((preg + " " + rw_none).strip())] if rw_none else ro
    for k, r in (("orig", ro), ("viejo", u_vieja), ("none", u_none)):
        hit = any(x in v for x in r[:10])
        hits[k].append(hit)
        ha[k] += hit

n = len(con_verdad)
print(f"n={n} · errores reescritura vieja: {errores_viejo}")
for k in ("orig", "viejo", "none"):
    print(f"  {k:5s} hit@10: {ha[k]}/{n} ({100*ha[k]//n}%)")
a = [1 if (not x and y) else 0 for x, y in zip(hits["viejo"], hits["none"])]
b = [1 if (x and not y) else 0 for x, y in zip(hits["viejo"], hits["none"])]
A, B = sum(a), sum(b)
m = A + B
p = min(1.0, 2 * sum(math.comb(m, i) for i in range(min(A, B) + 1)) / (2 ** m)) if m else 1.0
print(f"  none vs viejo (hit@10): +{A} · -{B} · McNemar p={p:.3f}")
