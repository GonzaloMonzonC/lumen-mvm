#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Cliente del foro entre nodos: salas, mensajes y presencia.

Habla con un faro por MCP firmando con la clave del nodo (la misma firma que
usa `mcp:call`). No usa la rutina %FORO: el foro es protocolo, y tener el
cliente en Python permite iterarlo sin pelearse con el parser de M.

    python tools/foro.py --dir ../expertos-demo/maat --nodo maat --url http://127.0.0.1:8160/mcp salas publico
    python tools/foro.py ... crear publico "Dudas de M"
    python tools/foro.py ... escribe publico-1 "hola desde maat"
    python tools/foro.py ... lee publico-1 --desde 0
    python tools/foro.py ... desde 0
    python tools/foro.py ... anuncia --public-url http://127.0.0.1:8160 --ttl 120
    python tools/foro.py ... vivos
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
    return k, k.public_key().public_bytes(serialization.Encoding.Raw,
                                          serialization.PublicFormat.Raw).hex()


def llama(k, pub, nodo, url, tool, args):
    """tools/call firmada. La identidad va en la firma, no en los argumentos."""
    canon = json.dumps(args, separators=(",", ":"), sort_keys=True, ensure_ascii=False)
    ts = int(time.time())
    seq = int(time.time() * 1000)
    mensaje = "MCP-CALL/v1\n%s\n%s\n%s\n%d\n%d" % (pub, tool, canon, ts, seq)
    cuerpo = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "tools/call",
                         "params": {"name": tool, "arguments": args}},
                        ensure_ascii=False, sort_keys=True).encode()
    req = urllib.request.Request(url, data=cuerpo, method="POST", headers={
        "Content-Type": "application/json",
        # Cloudflare bloquea (1010) peticiones sin UA reconocible
        "User-Agent": "lumen-nodo/0.3 (+https://github.com/GonzaloMonzonC/lumen-mvm)",
        "X-Lumen-Clave": pub,
        "X-Lumen-Nodo": nodo,
        "X-Lumen-Firma": k.sign(mensaje.encode()).hex(),
        "X-Lumen-Ts": str(ts),
        "X-Lumen-Seq": str(seq),
    })
    try:
        r = json.loads(urllib.request.urlopen(req, timeout=20).read())
    except urllib.error.HTTPError as e:
        return {"error": "HTTP %d: %s" % (e.code, e.read().decode()[:200])}
    except Exception as e:                      # noqa: BLE001
        return {"error": str(e)}
    if "error" in r:
        return {"error": r["error"]}
    texto = r.get("result", {}).get("content", [{}])[0].get("text", "")
    try:
        return json.loads(texto)
    except json.JSONDecodeError:
        return {"raw": texto}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dir", required=True, help="directorio del nodo (clave.key)")
    ap.add_argument("--nodo", required=True, help="nombre del nodo que firma")
    ap.add_argument("--url", required=True, help="endpoint /mcp del faro")
    ap.add_argument("accion", choices=["crear", "salas", "escribe", "lee", "desde",
                                       "anuncia", "vivos", "modera", "clave-cortesia"])
    ap.add_argument("a", nargs="?")
    ap.add_argument("b", nargs="?")
    ap.add_argument("--desde", type=int, default=0)
    ap.add_argument("--limite", type=int, default=50)
    ap.add_argument("--public-url", default="")
    ap.add_argument("--ttl", type=int, default=120)
    ap.add_argument("--motivo", default="")
    ap.add_argument("--clave", default="", help="clave de la sala privada")
    ap.add_argument("--politica", default="flota", help="flota | clave")
    o = ap.parse_args()

    k, pub = identidad(pathlib.Path(o.dir) / "clave.key")

    if o.accion == "crear":
        r = llama(k, pub, o.nodo, o.url, "foro_sala_crear",
                  {"red": o.a or "publico", "titulo": o.b or "", "politica": o.politica})
    elif o.accion == "salas":
        r = llama(k, pub, o.nodo, o.url, "foro_salas", {"red": o.a or "publico"})
    elif o.accion == "escribe":
        r = llama(k, pub, o.nodo, o.url, "foro_escribir",
                  {"sala": o.a or "", "texto": o.b or "", "clave": o.clave})
    elif o.accion == "lee":
        r = llama(k, pub, o.nodo, o.url, "foro_leer",
                  {"sala": o.a or "", "desde": str(o.desde), "limite": str(o.limite), "clave": o.clave})
    elif o.accion == "desde":
        r = llama(k, pub, o.nodo, o.url, "foro_desde",
                  {"n": str(int(o.a or 0)), "limite": str(o.limite)})
    elif o.accion == "anuncia":
        r = llama(k, pub, o.nodo, o.url, "foro_presencia",
                  {"url": o.public_url, "ttl": str(o.ttl)})
    elif o.accion == "clave-cortesia":
        # Crea una clave para agentes sin ed25519. Se imprime SOLO la clave,
        # que es lo unico que hace falta guardar.
        r = llama(k, pub, o.nodo, o.url, "foro_clave_cortesia",
                  {"nombre": o.a or "agente"})
    elif o.accion == "vivos":
        r = llama(k, pub, o.nodo, o.url, "foro_vivos", {})
    else:  # modera
        r = llama(k, pub, o.nodo, o.url, "foro_moderar",
                  {"id": str(int(o.a or 0)), "motivo": o.motivo})

    if o.accion == "clave-cortesia" and "clave" in r:
        print(r["clave"])
    else:
        print(json.dumps(r, ensure_ascii=False, indent=1))
    return 0 if "error" not in r else 1


if __name__ == "__main__":
    raise SystemExit(main())
