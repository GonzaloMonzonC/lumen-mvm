#!/usr/bin/env python3
"""Prueba de firma de nodo y de replay contra un nodo LUMEN.

Firma UNA peticion MCP con la identidad de este nodo y la envia DOS veces
identica (mismo ts, mismo seq: lo que haria quien captura el trafico).

  - con anti-replay         -> primera 200, segunda 401
  - sin anti-replay         -> las dos 200

Soporta dos metodos, cada uno con su canon:
  METODO=tools/call  (por defecto)  MCP-CALL/v1\\n<clave>\\n<tool>\\n<args>\\n<ts>\\n<seq>
  METODO=tools/list                 MCP-LIST/v1\\n<clave>\\n<ts>\\n<seq>

Uso:
  CLAVE_FILE=clave.key NODO=l13 python3 tools/verif_anti_replay.py http://host:8140
  TOOL=foro_clave_cortesia TOOL_ARGS='{"nombre":"Ana"}' ... (para una herramienta)
  METODO=tools/list ...                                 (para el descubrimiento)

La semilla se lee de CLAVE_FILE y NO se imprime nunca.
"""
import json
import os
import sys
import time
import urllib.error
import urllib.request

from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
from cryptography.hazmat.primitives.serialization import (
    Encoding,
    NoEncryption,
    PrivateFormat,
    PublicFormat,
)

CLAVE = os.environ.get("CLAVE_FILE", "clave.key")
NODO = os.environ.get("NODO", "l13")
NODO_URL = sys.argv[1] if len(sys.argv) > 1 else "http://192.168.1.14:8140"
TOOL = os.environ.get("TOOL", "foro_vivos")
METODO = os.environ.get("METODO", "tools/call")
MODO = sys.argv[2] if len(sys.argv) > 2 else "probar"


def semilla() -> bytes:
    if MODO == "gen" or not os.path.exists(CLAVE):
        sk = Ed25519PrivateKey.generate()
        seed = sk.private_bytes(Encoding.Raw, PrivateFormat.Raw, NoEncryption()).hex()
        with open(CLAVE, "w", encoding="utf-8") as f:
            f.write(seed + "\n")
        print("semilla de sonda guardada en", CLAVE)
    with open(CLAVE, "r", encoding="utf-8") as f:
        for linea in f:
            linea = linea.strip()
            if linea and not linea.startswith("#"):
                return bytes.fromhex(linea)
    raise SystemExit("clave sin semilla")


def main() -> int:
    sk = Ed25519PrivateKey.from_private_bytes(semilla())
    pub = sk.public_key().public_bytes(Encoding.Raw, PublicFormat.Raw).hex()

    ts = int(os.environ.get("TS_FORZADO", "0")) or int(time.time())
    seq = ts * 1000 if os.environ.get("TS_FORZADO") else int(time.time() * 1000)

    if METODO == "tools/list":
        cuerpo = {"jsonrpc": "2.0", "id": 1, "method": "tools/list"}
        canon = f"MCP-LIST/v1\n{pub}\n{ts}\n{seq}"
    else:
        argumentos = json.loads(os.environ.get("TOOL_ARGS") or "{}")
        cuerpo = {
            "jsonrpc": "2.0",
            "id": 1,
            "method": "tools/call",
            "params": {"name": TOOL, "arguments": argumentos},
        }
        # serde re-serializa compacto (sin espacios): el canon debe ser igual.
        canon_args = json.dumps(argumentos, separators=(",", ":"))
        canon = f"MCP-CALL/v1\n{pub}\n{TOOL}\n{canon_args}\n{ts}\n{seq}"

    crudo = json.dumps(cuerpo).encode()
    cabeceras = {
        "Content-Type": "application/json",
        "X-Lumen-Clave": pub,
        "X-Lumen-Nodo": NODO,
        "X-Lumen-Firma": sk.sign(canon.encode()).hex(),
        "X-Lumen-Ts": str(ts),
        "X-Lumen-Seq": str(seq),
    }
    print(f"nodo objetivo : {NODO_URL}")
    print(f"clave publica : {pub}")
    print(f"metodo={METODO} ts={ts} seq={seq}" + (f" tool={TOOL}" if METODO != "tools/list" else ""))

    for intento in (1, 2):
        req = urllib.request.Request(
            f"{NODO_URL}/mcp", data=crudo, headers=cabeceras, method="POST"
        )
        try:
            with urllib.request.urlopen(req, timeout=25) as r:
                texto = r.read().decode("utf-8", "replace")
                print(f"envio {intento}: HTTP {r.status} · {texto[:200]}")
        except urllib.error.HTTPError as e:
            texto = e.read().decode("utf-8", "replace")
            print(f"envio {intento}: HTTP {e.code} · {texto[:200]}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
