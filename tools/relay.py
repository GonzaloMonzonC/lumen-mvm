#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Cliente del relay entre nodos (ADR-005, opción C paso A).

Un nodo detrás de NAT solo puede **salir**. Este cliente le da las dos
operaciones que necesita para tener correo sin tener puerto abierto:

    envia   deja un sobre para otro nodo en el buzón del faro
    recoge  pregunta "¿hay algo para mí desde N?" y se lleva los sobres

La identidad va **en la firma**, nunca en el cuerpo ni en un parámetro: el
destinatario de un `recoge` es quien firma, así que no existe la forma de
leer el correo de otro. El faro no puede leer: el sobre es hex opaco.

CIFRADO DE EXTREMO A EXTREMO (`e2e1`) — ADR-007, paso 1
------------------------------------------------------
Con `--para-clave <clave ed25519 del destinatario>` el sobre se **cifra** para
ese nodo antes de salir; el faro guarda el hex y no puede leerlo. Al recoger,
`--descifra` lo abre con la propia identidad. Formato del sobre cifrado:

    hex( "LSE1" | epk(32) | nonce(12) | ciphertext+tag )

(el faro exige `sobre` hexadecimal; la marca LSE1 son 4 bytes al principio)

Claves: no hay fichero nuevo. Se derivan de la identidad Ed25519 del nodo
(`clave.key`) como hace libsodium: `x25519_sk = clamp(sha512(semilla)[:32])` y
la pública por el mapa de Montgomery del punto Edwards `(1+y)/(1-y)`. Así la
clave X25519 de un nodo se obtiene de la misma `clave` que ya está en `^FLOTA`
(`^FLOTA(nodo,"clave")` es la Ed25519; la X25519 se calcula, no se publica).
Clave simétrica: X25519 efímero → HKDF-SHA256(sal = epk||pk_destino,
info = "lumen-relay-e2e1") → ChaCha20-Poly1305 con AAD "lumen-relay/v1|<para>|<de>".

El AAD lleva `<de>` (el remitente declarado) y `<para>`: el destinatario comprueba así que
el remitente que dice el faro es el que cifró, y que el sobre no vale para otro buzón.

    python tools/relay.py --dir ../expertos-demo/maat --nodo maat \\
        --url http://127.0.0.1:8160 envia seshat "hola" --para-clave <pub_seshat>
    python tools/relay.py --dir ../expertos-demo/seshat --nodo seshat \\
        --url http://127.0.0.1:8160 recoge --desde 0 --descifra

Sin `--para-clave`, `envia` manda el `sobre` tal cual (hex), como siempre: el
faro no distingue un modo de otro.

El `seq` es un contador monótono por clave: el servidor rechaza cualquier
`seq` repetido o retrocedido, así que capturar un mensaje y reenviarlo no
sirve. Aquí se usa el reloj en milisegundos, que solo puede retroceder si el
reloj del nodo lo hace; en ese caso hay que esperar o subir el contador.
"""
import argparse
import hashlib
import json
import os
import pathlib
import time
import urllib.error
import urllib.request

from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
from cryptography.hazmat.primitives.asymmetric.x25519 import X25519PrivateKey, X25519PublicKey
from cryptography.hazmat.primitives.ciphers.aead import ChaCha20Poly1305
from cryptography.hazmat.primitives.kdf.hkdf import HKDF

UA = "lumen-nodo/0.3 (+https://github.com/GonzaloMonzonC/lumen-mvm)"
# Version del sobre cifrado (hex puro: el faro exige hex, por eso la marca va en bytes).
#   LSE1: AAD "lumen-relay/v1|<para>"            (version 1; se sigue aceptando)
#   LSE2: AAD "lumen-relay/v1|<para>|<de>"       (version 2, la que se emite)
E2E_MAGIC_V1 = b"LSE1"
E2E_MAGIC_V2 = b"LSE2"
E2E_MAGIC = E2E_MAGIC_V2
E2E_INFO = b"lumen-relay-e2e1"


# ── identidad ────────────────────────────────────────────────────────────────
def semilla_de(ruta: pathlib.Path) -> bytes:
    """32 bytes de semilla: hex (64 chars) o binario crudo, como en `identidad`."""
    crudo = ruta.read_bytes().strip()
    try:
        return bytes.fromhex(crudo.decode("ascii"))[:32]
    except (ValueError, UnicodeDecodeError):
        return crudo[:32]


def identidad(ruta: pathlib.Path):
    semilla = semilla_de(ruta)
    k = Ed25519PrivateKey.from_private_bytes(semilla[:32])
    return k, k.public_key().public_bytes(serialization.Encoding.Raw,
                                          serialization.PublicFormat.Raw).hex()


# ── X25519 derivado de la identidad Ed25519 (como libsodium) ────────────────
_CURVA_P = 2 ** 255 - 19
_SQRM1 = pow(2, (_CURVA_P - 1) // 4, _CURVA_P)   # raíz cuadrada de -1 mod p


def _raiz_mod_p(a: int):
    """sqrt(a) mod p, o None si no es residuo cuadrático (p ≡ 5 mod 8)."""
    a %= _CURVA_P
    if a == 0:
        return 0
    x = pow(a, (_CURVA_P + 3) // 8, _CURVA_P)
    if x * x % _CURVA_P != a:
        x = x * _SQRM1 % _CURVA_P
    return x if x * x % _CURVA_P == a else None


def ed25519_pub_a_x25519(pub_hex: str) -> bytes:
    """De la clave pública Ed25519 (hex) a la pública X25519 (32 bytes).

    Edwards → Montgomery: u = (1 + y) / (1 − y) mod p, con y leído del punto
    comprimido. Se valida que el punto esté en la curva (rechaza basura).
    """
    pub = bytes.fromhex(pub_hex.strip().lower())
    if len(pub) != 32:
        raise ValueError("clave ed25519 debe tener 32 bytes")
    y = int.from_bytes(pub, "little") & ((1 << 255) - 1)
    if y >= _CURVA_P:
        raise ValueError("punto ed25519 fuera de rango")
    d = (-121665 * pow(121666, _CURVA_P - 2, _CURVA_P)) % _CURVA_P
    y2 = y * y % _CURVA_P
    num = (y2 - 1) % _CURVA_P
    den = (d * y2 + 1) % _CURVA_P
    if _raiz_mod_p(num * pow(den, _CURVA_P - 2, _CURVA_P) % _CURVA_P) is None:
        raise ValueError("punto ed25519 inválido (no está en la curva)")
    den_u = (1 - y) % _CURVA_P
    if den_u == 0:
        raise ValueError("punto ed25519 degenerado")
    u = (1 + y) * pow(den_u, _CURVA_P - 2, _CURVA_P) % _CURVA_P
    return u.to_bytes(32, "little")


def x25519_de_semilla(semilla: bytes):
    """(sk, pk_x25519_bytes) derivados de la semilla Ed25519 de 32 bytes."""
    h = bytearray(hashlib.sha512(semilla[:32]).digest()[:32])
    h[0] &= 248
    h[31] &= 127
    h[31] |= 64
    sk = X25519PrivateKey.from_private_bytes(bytes(h))
    pk = sk.public_key().public_bytes(serialization.Encoding.Raw,
                                      serialization.PublicFormat.Raw)
    return sk, pk


def _clave_over(shared: bytes, epk: bytes, pk_destino: bytes) -> bytes:
    return HKDF(algorithm=hashes.SHA256(), length=32, salt=epk + pk_destino,
                info=E2E_INFO).derive(shared)


def cifrar_a(claro: bytes, pk_x25519_hex: str, para: str, de: str = "",
             version: bytes = None) -> str:
    """Sobre `e2e1:` cifrado para la X25519 pública dada (hex)."""
    dest = bytes.fromhex(pk_x25519_hex.strip().lower())
    if len(dest) != 32:
        raise ValueError("clave x25519 destino debe tener 32 bytes")
    efectivo = X25519PrivateKey.generate()
    epk = efectivo.public_key().public_bytes(serialization.Encoding.Raw,
                                             serialization.PublicFormat.Raw)
    shared = efectivo.exchange(X25519PublicKey.from_public_bytes(dest))
    clave = _clave_over(shared, epk, dest)
    nonce = os.urandom(12)
    v = version or E2E_MAGIC_V2
    if v == E2E_MAGIC_V1:
        aad = ("lumen-relay/v1|" + para).encode()
    else:
        v = E2E_MAGIC_V2
        aad = ("lumen-relay/v1|" + para + "|" + de).encode()
    ct = ChaCha20Poly1305(clave).encrypt(nonce, claro, aad)
    return (v + epk + nonce + ct).hex()


def descifrar_sobre(sobre: str, sk: X25519PrivateKey, para: str, de: str = "") -> bytes:
    """Abre un sobre `e2e1:` con la clave X25519 propia. Lanza ValueError."""
    try:
        crudo = bytes.fromhex(sobre)
    except ValueError:
        raise ValueError("sobre no es hexadecimal")
    if crudo.startswith(E2E_MAGIC_V2):
        version = "v2"
    elif crudo.startswith(E2E_MAGIC_V1):
        version = "v1"
    else:
        raise ValueError("sobre sin cifrar (no lleva marca LSE1/LSE2)")
    cuerpo = crudo[4:]
    if len(cuerpo) < 32 + 12 + 16:
        raise ValueError("sobre cifrado demasiado corto")
    epk, nonce, ct = cuerpo[:32], cuerpo[32:44], cuerpo[44:]
    rpk = sk.public_key().public_bytes(serialization.Encoding.Raw,
                                       serialization.PublicFormat.Raw)
    shared = sk.exchange(X25519PublicKey.from_public_bytes(epk))
    clave = _clave_over(shared, epk, rpk)
    aad = ("lumen-relay/v1|" + para + ("|" + de if version == "v2" else "")).encode()
    return ChaCha20Poly1305(clave).decrypt(nonce, ct, aad)


# ── firmas y llamadas HTTP ──────────────────────────────────────────────────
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
    e.add_argument("sobre", help="carga útil en hex (o texto claro con --para-clave)")
    e.add_argument("--para-clave", default=None,
                   help="clave pública Ed25519 del destinatario (hex, la de ^FLOTA): "
                        "cifra el sobre para él (e2e1)")

    r = sub.add_parser("recoge", help="recoge los sobres propios desde N")
    r.add_argument("--desde", type=int, default=0,
                   help="último id ya procesado (0 = los últimos del buzón)")
    r.add_argument("--descifra", action="store_true",
                   help="abre los sobres e2e1: con la propia clave y añade 'claro'")

    a = ap.parse_args()
    clave = pathlib.Path(a.dir) / "clave.key"
    if not clave.is_file():
        print(json.dumps({"error": "no existe %s" % clave}))
        return 1
    k, pub = identidad(clave)
    url = a.url.rstrip("/")

    if a.cmd == "envia":
        sobre = a.sobre
        if a.para_clave:
            try:
                pk_x = ed25519_pub_a_x25519(a.para_clave)
                sobre = cifrar_a(a.sobre.encode("utf-8"), pk_x.hex(), a.para, a.nodo)
            except Exception as ex:              # noqa: BLE001
                print(json.dumps({"error": "no se pudo cifrar: %s" % ex}, ensure_ascii=False))
                return 1
        out = envia(k, pub, a.nodo, url, a.para, sobre)
    else:
        out = recoge(k, pub, a.nodo, url, a.desde)
        if a.descifra and isinstance(out, dict) and isinstance(out.get("mensajes"), list):
            sk, _ = x25519_de_semilla(semilla_de(pathlib.Path(a.dir) / "clave.key"))
            for m in out["mensajes"]:
                try:
                    m["claro"] = descifrar_sobre(m.get("sobre", ""), sk, a.nodo, m.get("de", "")).decode("utf-8", "replace")
                except Exception as ex:          # noqa: BLE001
                    m["claro"] = None
                    m["claro_error"] = str(ex) or type(ex).__name__
    print(json.dumps(out, ensure_ascii=False, indent=2, sort_keys=True))
    return 0 if "error" not in out else 1


if __name__ == "__main__":
    raise SystemExit(main())
