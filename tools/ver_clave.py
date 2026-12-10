#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Compara la identidad real del nodo con la que declara.

Un nodo tiene tres sitios donde «es» alguien:

  1. `clave.key`      — el par de claves con el que FIRMA
  2. `^FLOTA(n,"clave")` — la clave pública que los demás usan para verificarle
  3. `/health`        — lo que el nodo PUBLICA de sí mismo

Si (1) y (2) no coinciden, toda firma se rechaza y el diagnóstico parece de red
cuando es de identidad. Este script lo comprueba sin suponer nada.

    python tools/ver_clave.py --dir ../expertos-demo/maat --bin ../ct-lp/release/lumen-mvm.exe
"""
import argparse
import pathlib
import subprocess


def pub_desde_clave(ruta: pathlib.Path):
    """Clave pública ed25519 a partir del fichero de identidad del nodo."""
    from cryptography.hazmat.primitives import serialization
    from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey

    crudo = ruta.read_bytes().strip()
    try:                       # formato hex (64 caracteres = 32 bytes semilla)
        semilla = bytes.fromhex(crudo.decode("ascii"))
    except (ValueError, UnicodeDecodeError):
        semilla = crudo[:32]
    k = Ed25519PrivateKey.from_private_bytes(semilla[:32])
    return k.public_key().public_bytes(
        serialization.Encoding.Raw, serialization.PublicFormat.Raw).hex()


def _valor(salida: str) -> str:
    """Valor de un `-e` que imprime con W: la ultima linea que NO es log.

    El nodo escribe en stdout el resultado, y tambien avisos de arranque
    ('[4 rutina(s)...]', '· rutinas por defecto...', '[completed · 0.3 ms]').
    Quedarse con la primera o con la ultima linea da falsos negativos.
    """
    candidatas = [l.strip() for l in salida.splitlines()
                  if l.strip() and not l.strip().startswith(("[", "·", "!"))]
    return candidatas[-1] if candidatas else ""


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dir", required=True, help="directorio del nodo (donde está clave.key)")
    ap.add_argument("--bin", required=True, help="binario lumen-mvm")
    ap.add_argument("--db", default="nodo.db")
    ap.add_argument("--nodo", default="")
    a = ap.parse_args()

    d = pathlib.Path(a.dir)
    clave = d / "clave.key"
    if not clave.exists():
        print("no hay clave.key en %s" % d)
        return 2

    pub = pub_desde_clave(clave)
    print("clave.key         -> %s" % pub)

    db = str(d / a.db)
    nodo = a.nodo
    if not nodo:
        r = subprocess.run([a.bin, "-p", db, "-e", 'W $G(^SYSINFO("nodo")),!'],
                           capture_output=True, text=True)
        nodo = _valor(r.stdout + r.stderr)
    print("nodo              -> %s" % nodo)

    r = subprocess.run([a.bin, "-p", db, "-e", 'W $G(^FLOTA("%s","clave")),!' % nodo],
                       capture_output=True, text=True)
    en_flota = _valor(r.stdout + r.stderr)
    print("^FLOTA(clave)     -> %s" % (en_flota or "(vacío)"))

    if not en_flota.strip():
        print("SIN ENTRADA · esta base no tiene ^FLOTA(\"%s\",\"clave\")" % nodo)
        print("              (normal si el nodo aun no se ha dado de alta en si mismo)")
        return 0
    iguales = en_flota.strip().lower() == pub.lower()
    print()
    if iguales:
        print("COINCIDEN · la firma puede validar")
        return 0
    print("NO COINCIDEN · ninguna firma de este nodo podrá validarse")
    print("             (el receptor compara contra ^FLOTA, no contra /health)")
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
