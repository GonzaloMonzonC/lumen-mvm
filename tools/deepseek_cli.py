"""Cliente minimo para DeepSeek con la llave de ^CONFIG (via MCP, sin imprimirla)."""
import json
import time
import urllib.request

from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
from cryptography.hazmat.primitives.serialization import Encoding, PublicFormat

MCP = "http://192.168.1.20:8142/mcp"
_clave = "".join(l.strip() for l in open("clave.key", encoding="utf-8") if l.strip() and not l.startswith("#"))
_sk = Ed25519PrivateKey.from_private_bytes(bytes.fromhex(_clave))
_pub = _sk.public_key().public_bytes(Encoding.Raw, PublicFormat.Raw).hex()


def mcp(tool, args):
    ts, seq = str(int(time.time())), str(int(time.time() * 1000000))
    canon = "\n".join(["MCP-CALL/v1", _pub, tool, json.dumps(args, ensure_ascii=False, separators=(",", ":")), ts, seq])
    cuerpo = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "tools/call",
                         "params": {"name": tool, "arguments": args}}).encode()
    req = urllib.request.Request(MCP, data=cuerpo, method="POST", headers={
        "Content-Type": "application/json", "X-Lumen-Clave": _pub, "X-Lumen-Nodo": "l13",
        "X-Lumen-Firma": _sk.sign(canon.encode()).hex(), "X-Lumen-Ts": ts, "X-Lumen-Seq": seq})
    with urllib.request.urlopen(req, timeout=30) as r:
        d = json.loads(r.read().decode())
    return json.loads(d["result"]["content"][0]["text"])


def llave_deepseek():
    return mcp("pdb_get", {"ns": "CONFIG", "subs": ["DEEPSEEK_API_KEY"]}).get("value", "")


def deepseek(prompt, max_tokens=900, model="deepseek-flash", timeout=240, temperatura=0.2):
    llave = llave_deepseek()
    cuerpo = json.dumps({"model": model, "max_tokens": max_tokens, "temperature": temperatura,
                         "messages": [{"role": "user", "content": prompt}]}).encode()
    req = urllib.request.Request("https://api.deepseek.com/chat/completions", data=cuerpo, method="POST",
                                 headers={"Content-Type": "application/json", "Authorization": "Bearer " + llave,
                                          "User-Agent": "Mozilla/5.0 Chrome/120"})
    t0 = time.time()
    with urllib.request.urlopen(req, timeout=timeout) as r:
        d = json.loads(r.read().decode())
    u = d.get("usage", {}) or {}
    u["_finish"] = d["choices"][0].get("finish_reason")
    u["_largo"] = len(d["choices"][0]["message"].get("reasoning_content") or "")
    return d["choices"][0]["message"]["content"], int((time.time() - t0) * 1000), u


if __name__ == "__main__":
    txt, ms, u = deepseek("Responde solo: ok (una palabra).")
    print("respuesta:", repr(txt[:120]))
    print("ms:", ms, "· uso:", json.dumps(u)[:200])
