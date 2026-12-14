#!/usr/bin/env python3
"""¿La reescritura con `reasoning_effort:"none"` conserva la ganancia de la UNIÓN?

Replica la medida de docs/expansion-de-consulta-medida.md sobre banco120, pero con la
reescritura SIN razonamiento (la que ahora usa el nodo: 0,5 s en vez de 3 s y sin
finish=length vacío):

  original  = rag_query(pregunta)
  union-none = rag_query(pregunta + " " + reescrita_con_reasoning_effort_none)

Verdad: la del banco (clave "<ruta>#n" -> ese fichero; palabra -> ficheros que la contienen).
Se corre desde la raíz de lumen-mvm (necesita clave.key, corpus/ y red al MCP del Asus).
"""
import glob
import json
import re
import time
import urllib.request

from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
from cryptography.hazmat.primitives.serialization import Encoding, PublicFormat

from deepseek_cli import llave_deepseek

MCP = "http://192.168.1.20:8142/mcp"
clave = "".join(l.strip() for l in open("clave.key", encoding="utf-8") if l.strip() and not l.startswith("#"))
sk = Ed25519PrivateKey.from_private_bytes(bytes.fromhex(clave))
pub = sk.public_key().public_bytes(Encoding.Raw, PublicFormat.Raw).hex()

PROMPT = (
    "Reescribe esta pregunta tecnica usando el VOCABULARIO que apareceria en la "
    "documentacion del proyecto: nombres de funciones, estructuras, campos y verbos "
    "tecnicos que esten en el codigo. Reglas: (1) NO la respondas; (2) NO uses "
    "angulos, barras ni listas de alternativas: elige UN termino por concepto; "
    "(3) maximo 12 palabras; (4) devuelve SOLO la pregunta reescrita, en una linea.\n\n"
    "Pregunta: "
)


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


def reescribe_none(preg, llave):
    cuerpo = json.dumps({
        "model": "deepseek-flash", "max_tokens": 800, "temperature": 0.0,
        "reasoning_effort": "none",
        "messages": [{"role": "user", "content": PROMPT + preg}],
    }).encode()
    req = urllib.request.Request("https://api.deepseek.com/chat/completions", data=cuerpo, method="POST",
                                 headers={"Content-Type": "application/json",
                                          "Authorization": "Bearer " + llave,
                                          "User-Agent": "Mozilla/5.0 Chrome/120"})
    with urllib.request.urlopen(req, timeout=120) as r:
        d = json.loads(r.read().decode())
    t = (d["choices"][0]["message"].get("content") or "").strip()
    return t.splitlines()[0].strip() if t else ""


docs = {}
for f in glob.glob("corpus/docu-*.m") + ["corpus/codigo-inventario.m"]:
    for l in open(f, encoding="utf-8", errors="replace"):
        m = re.match(r'S \^RAG\("doc","([^"]+)","texto"\)="(.*)"\s*$', l)
        if m:
            docs[m.group(1)] = m.group(2)
print(f"docs={len(docs)}")


def ruta_de(d):
    return d.rsplit("#", 1)[0]


def verdad(p):
    k = (p.get("clave") or "").strip()
    if "#" in k:
        # OJO: el id del corpus lleva prefijo (codigo/lumen-protocol/...) y la clave del
        # banco es sufijo -> se empareja por sufijo, si no la verdad sale vacia/mal.
        kk = ruta_de(k)
        return {ruta_de(d) for d in docs if ruta_de(d).endswith(kk) or kk in ruta_de(d)}
    if k:
        return {ruta_de(d) for d, t in docs.items() if k.lower() in t.lower()}
    return {p["doc_origen"]} if p.get("doc_origen") else set()


qs = json.load(open("tools/bancos/banco120.json", encoding="utf-8"))
llave = llave_deepseek()
res = {"orig": [], "union": [], "rw": []}
n = 0
t0 = time.time()
for i, q in enumerate(qs):
    v = verdad(q)
    if not v:
        continue
    n += 1
    preg = q["pregunta"]
    ro = [ruta_de(x) for x in rq(preg)]
    rw = reescribe_none(preg, llave)
    ru = [ruta_de(x) for x in rq((preg + " " + rw).strip())] if rw else ro
    res["orig"].append(ro)
    res["union"].append(ru)
    res["rw"].append(rw)
    if (i + 1) % 20 == 0:
        print(f"  {i+1}/{len(qs)} · {time.time()-t0:.0f} s", flush=True)


verdades = [verdad(q) for q in qs if verdad(q)]
for nombre in ("orig", "union"):
    h = {}
    for k in (1, 3, 5, 10):
        h[k] = sum(1 for r, v in zip(res[nombre], verdades) if any(x in v for x in r[:k]))
    print(f"{nombre:6s}: hit@1 {h[1]} · hit@3 {h[3]} · hit@5 {h[5]} · hit@10 {h[10]}  (n={n})")

na = [any(x in v for x in r[:10]) for r, v in zip(res["orig"], verdades)]
nb = [any(x in v for x in r[:10]) for r, v in zip(res["union"], verdades)]
arregladas = sum(1 for a, b in zip(na, nb) if b and not a)
rotas = sum(1 for a, b in zip(na, nb) if a and not b)
import math
m = arregladas + rotas
p = min(1.0, 2 * sum(math.comb(m, i) for i in range(min(arregladas, rotas) + 1)) / (2 ** m)) if m else 1.0
print(f"emparejado hit@10: +{arregladas} arregladas · -{rotas} rotas · McNemar p={p:.3f}")
print("ejemplos de reescritura:")
for q, rw in list(zip(qs, res["rw"]))[:4]:
    print("  ·", rw[:80])
json.dump(res, open("target/union_none.json", "w", encoding="utf-8"))
