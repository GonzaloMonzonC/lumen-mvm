#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Cliente del relay entre nodos (ADR-005, opción C paso A).

Un nodo detrás de NAT solo puede **salir**. Este cliente le da las dos
operaciones que necesita para tener correo sin tener puerto abierto:

    envia   deja un sobre para otro nodo en el buzón del faro
    recoge  pregunta "¿hay algo para mí desde N?" y se lleva los sobres

La identidad va **en la firma**, nunca en el cuerpo ni en un parámetro: el
destinatario de un `recoge` es quien firma, así que no existe la forma de
leer el correo de otro. El faro no puede leer: el sobre es hex opaco de algo
que el cliente ya cifró.

    python tools/relay.py --dir ../expertos-demo/maat --nodo maat \\
        --url http://127.0.0.1:8160 envia seshat 00112233
    python tools/relay.py --dir ../expertos-demo/seshat --nodo seshat \\
        --url http://127.0.0.1:8160 recoge --desde 0

El `seq` es un contador monótono por clave: el servidor rechaza cualquier
`seq` repetido o retrocedido, así que capturar un mensaje y reenviarlo no
sirve. Aquí se usa el reloj en milisegundos, que solo puede retroceder si el
reloj del nodo lo hace; en ese caso hay que esperar o subir el contador.
"""
import argparse
import json
import pathlib
import time
import urllib.error
import urllib.request

from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey

UA = "lumen-nodo/0.3 (+https://github.com/GonzaloMonzonC/lumen-mvm)"


def identidad(ruta: pathlib.Path):
    crudo = ruta.read_bytes().strip()
    try:
        semilla = bytes.fromhex(crudo.decode("ascii"))
    except (ValueError, UnicodeDecodeError):
        semilla = crudo[:32]
    k = Ed25519PrivateKey.from_private_bytes(semilla[:32])
    return k, k.public_key().public_bytes(serialization.Encoding.Raw,
                                          serialization.PublicFormat.Raw).hex()


def _cabeceras(k, pub, nodo, ts, seq, mensaje):
    return {
        "User-Agent": UA,
        "X-Lumen-Clave": pub,
        "X-Lumen-Nodo": nodo,
        "X-Lumen-Firma": k.sign(mensaje.encode()).hex(),
        "X-Lumen-Ts": str(ts),
        "X-Lumen-Seq": str(seq),
    }


def envia(k, pub, nodo, url, para, sobre, ts=None, seq=None):
    """POST /relay — el canon cubre el digest del sobre, no el sobre entero."""
    import hashlib
    ts = int(ts if ts is not None else time.time())
    seq = int(seq if seq is not None else time.time() * 1000)
    digest = hashlib.sha256(sobre.encode()).hexdigest()
    mensaje = "RELAY-ENVIO/v1\n%s\n%s\n%s\n%d\n%d" % (pub.lower(), para, digest, ts, seq)
    cuerpo = json.dumps({"para": para, "sobre": sobre}).encode()
    cab = _cabeceras(k, pub, nodo, ts, seq, mensaje)
    cab["Content-Type"] = "application/json"
    req = urllib.request.Request(url + "/relay", data=cuerpo, method="POST", headers=cab)
    return _pide(req)


def recoge(k, pub, nodo, url, desde=0, ts=None, seq=None):
    """GET /relay?desde=N — el destinatario es quien firma, no un parámetro."""
    ts = int(ts if ts is not None else time.time())
    seq = int(seq if seq is not None else time.time() * 1000)
    desde = max(0, int(desde))
    mensaje = "RELAY-LECTURA/v1\n%s\n%d\n%d\n%d" % (pub.lower(), desde, ts, seq)
    cab = _cabeceras(k, pub, nodo, ts, seq, mensaje)
    req = urllib.request.Request(url + "/relay?desde=%d" % desde, method="GET", headers=cab)
    return _pide(req)


def _pide(req):
    try:
        return json.loads(urllib.request.urlopen(req, timeout=20).read())
    except urllib.error.HTTPError as e:
        try:
            d = json.loads(e.read())
        except Exception:                       # noqa: BLE001
            d = {"error": "sin cuerpo"}
        if isinstance(d, dict):
            d["_code"] = e.code                 # el código HTTP es dato útil
        return d
    except Exception as e:                      # noqa: BLE001
        return {"error": str(e)}


def main() -> int:
    ap = argparse.ArgumentParser(description="Relay entre nodos por el faro (ADR-005).")
    ap.add_argument("--dir", required=True, help="directorio del nodo (clave.key)")
    ap.add_argument("--nodo", required=True, help="nombre del nodo en ^FLOTA")
    ap.add_argument("--url", required=True, help="URL del faro, p. ej. http://127.0.0.1:8160")
    sub = ap.add_subparsers(dest="cmd", required=True)

    e = sub.add_parser("envia", help="deja un sobre para otro nodo")
    e.add_argument("para", help="nodo destinatario (tiene que estar en ^FLOTA)")
    e.add_argument("sobre", help="carga útil en hex (ya cifrada por el cliente)")

    r = sub.add_parser("recoge", help="recoge los sobres propios desde N")
    r.add_argument("--desde", type=int, default=0,
                   help="último id ya procesado (0 = los últimos del buzón)")

    a = ap.parse_args()
    clave = pathlib.Path(a.dir) / "clave.key"
    if not clave.is_file():
        print(json.dumps({"error": "no existe %s" % clave}))
        return 1
    k, pub = identidad(clave)
    url = a.url.rstrip("/")

    if a.cmd == "envia":
        out = envia(k, pub, a.nodo, url, a.para, a.sobre)
    else:
        out = recoge(k, pub, a.nodo, url, a.desde)
    print(json.dumps(out, ensure_ascii=False, indent=2, sort_keys=True))
    return 0 if "error" not in out else 1


if __name__ == "__main__":
    raise SystemExit(main())
