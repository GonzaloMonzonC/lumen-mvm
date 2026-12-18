#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Pruebas del cifrado e2e1 del sobre del relay (ADR-007, paso 1).

No necesita servidor: prueba la criptografía del cliente con las identidades
reales de `expertos-demo` (maat y seshat).

    python tools/prueba_relay_e2e.py
"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import relay  # noqa: E402

BASE = pathlib.Path(__file__).resolve().parents[2]
DEMO = BASE / "expertos-demo"

ok = 0
mal = 0


def caso(nombre, cond, extra=""):
    global ok, mal
    if cond:
        ok += 1
        print("  ok   " + nombre)
    else:
        mal += 1
        print("  MAL  " + nombre + (" · " + str(extra) if extra else ""))


def lanza(fn):
    try:
        fn()
        return None
    except Exception as e:                      # noqa: BLE001
        return e


def main() -> int:
    maat = DEMO / "maat" / "clave.key"
    seshat = DEMO / "seshat" / "clave.key"
    for p in (maat, seshat):
        if not p.is_file():
            print("falta", p)
            return 2
    sem_m = relay.semilla_de(maat)
    sem_s = relay.semilla_de(seshat)
    _, pub_m = relay.identidad(maat)
    _, pub_s = relay.identidad(seshat)
    sk_m, pkx_m = relay.x25519_de_semilla(sem_m)
    sk_s, pkx_s = relay.x25519_de_semilla(sem_s)

    # 1) La X25519 derivada de la semilla coincide con la convertida de la pública Ed25519
    caso("maat: x25519_pk(semilla) == ed25519_pub->x25519",
         pkx_m.hex() == relay.ed25519_pub_a_x25519(pub_m).hex())
    caso("seshat: x25519_pk(semilla) == ed25519_pub->x25519",
         pkx_s.hex() == relay.ed25519_pub_a_x25519(pub_s).hex())
    caso("claves x25519 distintas entre nodos", pkx_m != pkx_s)

    # 2) Ida y vuelta maat -> seshat
    sobre = relay.cifrar_a("hola seshat".encode("utf-8"), pkx_s.hex(), "seshat", "maat")
    caso("sobre es hex puro con marca LSE1", sobre == sobre.lower() and sobre.startswith(relay.E2E_MAGIC.hex()) and all(c in "0123456789abcdef" for c in sobre))
    caso("el sobre no lleva el claro", "hola seshat" not in sobre)
    caso("seshat descifra", relay.descifrar_sobre(sobre, sk_s, "seshat", "maat") == b"hola seshat")

    # 3) Negativas
    caso("maat NO puede descifrar el correo de seshat",
         isinstance(lanza(lambda: relay.descifrar_sobre(sobre, sk_m, "seshat", "maat")), Exception))
    caso("AAD: remitente falso (el faro miente con 'de') no descifra",
         isinstance(lanza(lambda: relay.descifrar_sobre(sobre, sk_s, "seshat", "thot")), Exception))
    caso("AAD cambia si el destinatario es otro (no descifra como 'maat')",
         isinstance(lanza(lambda: relay.descifrar_sobre(sobre, sk_s, "maat", "maat")), Exception))
    crudo = bytes.fromhex(sobre)
    roto = (crudo[:-1] + bytes([crudo[-1] ^ 1])).hex()
    caso("sobre manipulado: el AEAD lo rechaza",
         isinstance(lanza(lambda: relay.descifrar_sobre(roto, sk_s, "seshat", "maat")), Exception))
    caso("sobre en claro (hex a pelo) no se finge e2e",
         isinstance(lanza(lambda: relay.descifrar_sobre("00112233", sk_s, "seshat", "maat")), Exception))
    caso("clave ed25519 basura se rechaza",
         isinstance(lanza(lambda: relay.ed25519_pub_a_x25519("ff" * 32)), Exception))

    # 4) Dos cifrados del mismo texto son distintos (epk y nonce efímeros)
    a = relay.cifrar_a(b"mismo", pkx_s.hex(), "seshat", "maat")
    b = relay.cifrar_a(b"mismo", pkx_s.hex(), "seshat", "maat")
    caso("epk y nonce efímeros: dos sobres distintos", a != b)

    print("\nRESUMEN: %d ok · %d mal" % (ok, mal))
    return 0 if mal == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
