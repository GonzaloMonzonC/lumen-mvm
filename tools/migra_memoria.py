#!/usr/bin/env python3
"""Volca ^SESSION(llm,...) de un nodo a un .m recargable en otro.

Se usa cuando las dos PDB no comparten formato ni arquitectura (LMDB ARMv7 ->
LMDB x86_64, por ejemplo): no se puede copiar el data.mdb, hay que exportar el
contenido a sentencias M y recargarlas en destino.

Va por MCP FIRMADO y de una clave en una: asi no hay que parar el nodo ni pedirle
256 MB de RAM para un volcado (neferu no los tiene: murio pidiendo 1,1 MB).

Uso:
  URL=http://192.168.1.14:8140/mcp CLAVE_FILE=clave.key NODO=l13 \
  python tools/migra_memoria.py --salida target/session_neferu.m
"""
import argparse
import json
import os
import time
import urllib.request

from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
from cryptography.hazmat.primitives.serialization import Encoding, PublicFormat

URL = os.environ["URL"]
NODO = os.environ.get("NODO", "l13")


def semilla():
    for l in open(os.environ.get("CLAVE_FILE", "clave.key"), encoding="utf-8"):
        l = l.strip()
        if l and not l.startswith("#"):
            return bytes.fromhex(l)
    raise SystemExit("clave vacia")


def llamar(tool, args):
    sk = Ed25519PrivateKey.from_private_bytes(semilla())
    pub = sk.public_key().public_bytes(Encoding.Raw, PublicFormat.Raw).hex()
    ts = int(time.time())
    seq = int(time.time() * 1000)
    canon = "MCP-CALL/v1\n%s\n%s\n%s\n%d\n%d" % (
        pub, tool, json.dumps(args, separators=(",", ":")), ts, seq)
    cuerpo = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "tools/call",
                         "params": {"name": tool, "arguments": args}}).encode()
    req = urllib.request.Request(URL, data=cuerpo, method="POST", headers={
        "Content-Type": "application/json",
        "X-Lumen-Clave": pub, "X-Lumen-Nodo": NODO,
        "X-Lumen-Firma": sk.sign(canon.encode()).hex(),
        "X-Lumen-Ts": str(ts), "X-Lumen-Seq": str(seq),
    })
    with urllib.request.urlopen(req, timeout=60) as r:
        d = json.loads(r.read().decode())
    if "error" in d:
        raise SystemExit("error MCP: %s" % d["error"])
    txt = d["result"]["content"][0]["text"]
    try:
        return json.loads(txt)
    except Exception:
        return txt


def hijos(subs):
    """Todos los hijos de un subarbol, paginando con `next`.

    Guarda contra el bucle infinito: si el servidor devuelve un `next` que no
    avanza (paso 12-dic: 5 minutos parado sin escribir una linea), se corta.
    """
    todo, cursor, vueltas = [], None, 0
    while True:
        args = {"ns": "SESSION", "subs": subs, "limit": 1000}
        if cursor:
            # El parametro de paginacion es `from` (no `desde`): con el nombre
            # equivocado el servidor ignora el cursor y devuelve SIEMPRE la
            # primera pagina (medido 12-dic: 490 de 1.881 mensajes).
            args["from"] = cursor
        d = llamar("pdb_order", args)
        pagina = d.get("subs_hijos") or []
        todo += pagina
        nuevo = d.get("next")
        vueltas += 1
        if not nuevo or nuevo == cursor or not pagina or vueltas > 50:
            return todo
        cursor = nuevo


def escapa(v):
    """Valor M: comillas dobladas y saltos de linea como _$C(10)_."""
    v = v.replace("\r", "")
    v = v.replace('"', '""')
    return v.replace("\n", '"_$C(10)_"')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--salida", required=True)
    ap.add_argument("--espacio", default="llm")
    a = ap.parse_args()

    n = 0
    with open(a.salida, "w", encoding="utf-8", newline="\n") as f:
        f.write("; Volcado de ^SESSION(%s) via MCP firmado\n" % a.espacio)
        for ws in hijos([a.espacio]):
            sesiones = hijos([a.espacio, ws])
            print("  espacio %s: %d sesiones" % (ws, len(sesiones)), flush=True)
            for ses in sesiones:
                claves = hijos([a.espacio, ws, ses, "hist"])
                print("    %s: %d mensajes" % (ses, len(claves)), flush=True)
                for clave in claves:
                    v = llamar("pdb_get", {"ns": "SESSION",
                                           "subs": [a.espacio, ws, ses, "hist", clave]})
                    valor = v.get("value", "") if isinstance(v, dict) else ""
                    # Clave NO numerica = metadato de sesion ("first", "n"): va
                    # entrecomillada. Emitida sin comillas, M la lee como variable
                    # y TODAS caen en el mismo subindice "" (medido 12-dic: 138
                    # metadatos perdidos y el volcado parecia incompleto).
                    clave_m = clave if str(clave).isdigit() else '"%s"' % clave
                    f.write('S ^SESSION("%s","%s","%s","hist",%s)="%s"\n'
                            % (a.espacio, ws, ses, clave_m, escapa(valor)))
                    n += 1
                f.flush()
    print("mensajes volcados:", n, "->", a.salida)


if __name__ == "__main__":
    main()
