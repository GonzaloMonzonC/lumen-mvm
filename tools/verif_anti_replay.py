#!/usr/bin/env python3
"""Prueba de anti-replay contra un nodo LUMEN.

Firma UN `mcp:call` con la identidad de este nodo y lo envia DOS veces con la
MISMA firma, el MISMO ts y el MISMO seq (un replay literal: lo que haria quien
captura el trafico).

  - nodo SIN anti-replay  -> las dos respuestas 200
  - nodo CON anti-replay  -> primera 200, segunda 401

La semilla se lee de clave.key y NO se imprime nunca.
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
NODO = os.environ.get("NODO", "zzprobe")
NODO_URL = sys.argv[1] if len(sys.argv) > 1 else "http://192.168.1.14:8140"
TOOL = os.environ.get("TOOL", "foro_vivos")
MODO = sys.argv[2] if len(sys.argv) > 2 else "probar"


def semilla() -> bytes:
    # `gen`: crea un par de sonda y guarda la semilla (nunca se imprime).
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

    argumentos = json.loads(os.environ.get("TOOL_ARGS") or "{}")
    cuerpo = {
        "jsonrpc": "2.0",
        "id": 1,
        "method": "tools/call",
        "params": {"name": TOOL, "arguments": argumentos},
    }
    crudo = json.dumps(cuerpo).encode()
    # El servidor reconstruye el canon re-serializando los argumentos con serde,
    # que emite JSON compacto (sin espacios): el canon debe ser byte a byte igual.
    canon_args = json.dumps(argumentos, separators=(",", ":"))
    ts = int(os.environ.get("TS_FORZADO", "0")) or int(time.time())
    seq = int(time.time() * 1000) if not os.environ.get("TS_FORZADO") else ts * 1000
    mensaje = f"MCP-CALL/v1\n{pub}\n{TOOL}\n{canon_args}\n{ts}\n{seq}"
    firma = sk.sign(mensaje.encode()).hex()

    cabeceras = {
        "Content-Type": "application/json",
        "X-Lumen-Clave": pub,
        "X-Lumen-Nodo": NODO,
        "X-Lumen-Firma": firma,
        "X-Lumen-Ts": str(ts),
        "X-Lumen-Seq": str(seq),
    }
    print(f"nodo objetivo : {NODO_URL}")
    print(f"clave publica : {pub}")
    print(f"ts={ts} seq={seq} tool={TOOL}")

    for intento in (1, 2):
        req = urllib.request.Request(
            f"{NODO_URL}/mcp", data=crudo, headers=cabeceras, method="POST"
        )
        try:
            with urllib.request.urlopen(req, timeout=20) as r:
                cuerpo_r = r.read().decode("utf-8", "replace")
                print(f"envio {intento}: HTTP {r.status} · {cuerpo_r[:160]}")
        except urllib.error.HTTPError as e:
            cuerpo_r = e.read().decode("utf-8", "replace")
            print(f"envio {intento}: HTTP {e.code} · {cuerpo_r[:160]}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
