#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Audita la flota nodo a nodo, por MCP y con firma de flota.

Para cada par registrado en `^SYS("MCP",<nodo>,"url")`, llama a su `pdb_censo`
firmando con la clave del nodo auditor (la misma que usa `mcp:call`), y compara
el censo con el mapa documentado de espacios de nombres.

    python tools/audita_flota.py --dir ../expertos-demo/maat --bin <lumen-mvm> --db maat.db

Tres veredictos por espacio, y por nodo:
  OK / DRIFT (profundidad distinta a la documentada) / NO DOCUMENTADO

A diferencia de `audita_mapa.py`, que abre la base con `--ro` en local, este NO
toca la base del otro nodo: pregunta por su censo, que son solo agregados.
"""
import argparse
import json
import pathlib
import re
import subprocess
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


def mapa_documentado(doc: pathlib.Path):
    texto = doc.read_text(encoding="utf-8", errors="replace")
    mapa = {}
    for m in re.finditer(r"^\|\s*`\^([A-Z][A-Z0-9_]*)`\s*\|\s*\d+\s*\|\s*\d+\s*\|\s*`([^`]+)`",
                         texto, re.M):
        if "(" in m.group(2):
            mapa[m.group(1)] = m.group(2).count(",") + 1
    return mapa


def pares(binario: str, db: str):
    """{nodo: url} de ^SYS("MCP",nodo,"url")."""
    m = ('N N S N="" F  S N=$O(^SYS("MCP",N)) Q:N=""  W N," ",$G(^SYS("MCP",N,"url")),!')
    r = subprocess.run([binario, "-p", db, "-e", m], capture_output=True, text=True)
    salida = {}
    for linea in r.stdout.splitlines():
        partes = linea.split()
        if len(partes) == 2 and partes[1].startswith("http"):
            salida[partes[0]] = partes[1]
    return salida


def censo_firmado(k, pub, nodo, url):
    """tools/call firmada -> texto del censo, o None."""
    args = {}
    canon = json.dumps(args, separators=(",", ":"))
    ts = int(time.time())
    seq = int(time.time() * 1000)
    mensaje = "MCP-CALL/v1\n%s\npdb_censo\n%s\n%d\n%d" % (pub, canon, ts, seq)
    cuerpo = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "tools/call",
                         "params": {"name": "pdb_censo", "arguments": args}}).encode()
    req = urllib.request.Request(url, data=cuerpo, method="POST", headers={
        "Content-Type": "application/json",
        "X-Lumen-Clave": pub,
        "X-Lumen-Nodo": nodo,
        "X-Lumen-Firma": k.sign(mensaje.encode()).hex(),
        "X-Lumen-Ts": str(ts),
        "X-Lumen-Seq": str(seq),
    })
    try:
        r = json.loads(urllib.request.urlopen(req, timeout=20).read())
        return r["result"]["content"][0]["text"]
    except (urllib.error.HTTPError, KeyError, json.JSONDecodeError) as e:
        return None


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dir", required=True)
    ap.add_argument("--bin", required=True)
    ap.add_argument("--db", default="nodo.db")
    ap.add_argument("--doc", default="docs/pdb/espacios-de-nombres.md")
    a = ap.parse_args()

    k, pub = identidad(pathlib.Path(a.dir) / "clave.key")
    mapa = mapa_documentado(pathlib.Path(a.doc))
    lista = pares(a.bin, str(pathlib.Path(a.dir) / a.db))
    if not lista:
        print("no hay pares registrados en ^SYS(\"MCP\",…)")
        return 2

    print("mapa documentado: %d espacios · pares: %d" % (len(mapa), len(lista)))
    problemas = 0
    for nodo, url in sorted(lista.items()):
        print("\n== %s (%s)" % (nodo, url))
        texto = censo_firmado(k, pub, nodo, url)
        if texto is None:
            print("   sin respuesta firmada (¿clave fuera de ^FLOTA, o sin red?)")
            problemas += 1
            continue
        filas = []
        for linea in texto.replace("\\n", "\n").splitlines():
            m = re.match(r"ns=(\S+)\s+claves=\d+\s+prof=(\d+)", linea.strip())
            if m:
                filas.append((m.group(1), int(m.group(2))))
        ok = drift = nodoc = 0
        for ns, prof in filas:
            if ns not in mapa:
                nodoc += 1
            elif mapa[ns] != prof:
                drift += 1
                print("   DRIFT           %-12s documento=%d real=%d" % (ns, mapa[ns], prof))
            else:
                ok += 1
        print("   censo: %d espacios · ok %d · drift %d · no documentados %d"
              % (len(filas), ok, drift, nodoc))
        problemas += drift
    return 0 if problemas == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
