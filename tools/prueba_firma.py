#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Firma una tools/call MCP desde fuera y la envía a un nodo.

Sirve para separar dos culpables cuando una llamada firmada devuelve 401:

  - si ESTE script es aceptado  -> el servidor está bien; el fallo está en el
                                   cliente Rust (mcp:call)
  - si ESTE script también falla -> el fallo está en el servidor o en el
                                   mensaje canónico

    python tools/prueba_firma.py --dir ../expertos-demo/maat --url http://127.0.0.1:8160/mcp
"""
import argparse
import json
import pathlib
import time
import urllib.error
import urllib.request

from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey


def identidad(ruta: pathlib.Path):
    crudo = ruta.read_bytes().strip()
    try:
        semilla = bytes.fromhex(crudo.decode("ascii"))
    except (ValueError, UnicodeDecodeError):
        semilla = crudo[:32]
    k = Ed25519PrivateKey.from_private_bytes(semilla[:32])
    pub = k.public_key().public_bytes(serialization.Encoding.Raw,
                                      serialization.PublicFormat.Raw).hex()
    return k, pub


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dir", required=True)
    ap.add_argument("--url", default="http://127.0.0.1:8160/mcp")
    ap.add_argument("--nodo", default="maat")
    ap.add_argument("--tool", default="pdb_censo")
    ap.add_argument("--args", default="{}", help="JSON de argumentos")
    a = ap.parse_args()

    k, pub = identidad(pathlib.Path(a.dir) / "clave.key")
    args = json.loads(a.args)
    canon = json.dumps(args, separators=(",", ":"), sort_keys=True, ensure_ascii=False)
    ts = int(time.time())
    seq = int(time.time() * 1000)
    mensaje = "MCP-CALL/v1\n%s\n%s\n%s\n%d\n%d" % (pub, a.tool, canon, ts, seq)
    firma = k.sign(mensaje.encode()).hex()

    cuerpo = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "tools/call",
                         "params": {"name": a.tool, "arguments": args}},
                        ensure_ascii=False, sort_keys=True).encode()
    req = urllib.request.Request(a.url, data=cuerpo, method="POST", headers={
        "Content-Type": "application/json",
        # Cloudflare bloquea (1010) peticiones sin UA reconocible
        "User-Agent": "lumen-nodo/0.3 (+https://github.com/GonzaloMonzonC/lumen-mvm)",
        "X-Lumen-Clave": pub,
        "X-Lumen-Nodo": a.nodo,
        "X-Lumen-Firma": firma,
        "X-Lumen-Ts": str(ts),
        "X-Lumen-Seq": str(seq),
    })
    print("mensaje firmado:")
    print("  " + mensaje.replace("\n", "\\n"))
    try:
        r = urllib.request.urlopen(req, timeout=15)
        print("\nHTTP %d\n%s" % (r.status, r.read().decode()[:400]))
        return 0
    except urllib.error.HTTPError as e:
        print("\nHTTP %d\n%s" % (e.code, e.read().decode()[:400]))
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
