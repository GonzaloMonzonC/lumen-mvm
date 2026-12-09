#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Audita una rutina M contra el CENSO real de la base — sin ejecutarla.

Extrae cada `^GLOBAL(subíndices)` del código propuesto y lo compara con la
estructura que el sistema usa de verdad (`$DEVICE("pdb:censo")`):

  · ERROR  el espacio de nombres no existe            → se está inventando uno
  · AVISO  la profundidad no coincide con el uso real → recorres `^RAG(k)` cuando
                                                       el resto usa `^RAG("doc",id,campo)`
  · AVISO  el primer nivel no aparece en el uso real  → posible clave inventada

No opina sobre la lógica: eso lo decide `tools/casos.py` ejecutando. Aquí solo se
comprueba la FORMA, que es lo que un LLM se salta con más facilidad.

Uso:
    python tools/audita_pdb.py --rutina gen/NODECNT.m --bin <lumen-mvm> --pdb maat.db
    python tools/audita_pdb.py --rutina gen/NODECNT.m --censo censo.txt

Código de salida 1 si hay errores, 0 si solo avisos o nada.
"""
import argparse
import difflib
import pathlib
import re
import subprocess


def censo_leyendo(binario: str, pdb: str) -> dict:
    """Pide el censo al nodo y lo convierte en dict."""
    out = subprocess.run(
        [binario, "-p", pdb, "-e", 'W $DEVICE("pdb:censo")'],
        capture_output=True, text=True, encoding="utf-8", errors="replace",
        timeout=120,
    ).stdout
    return censo_desde_texto(out)


def censo_desde_texto(texto: str) -> dict:
    censo = {}
    for linea in texto.split("\n"):
        m = re.search(r"ns=(\S+) claves=(\d+) prof=(\d+) bytes=(\d+) nivel1=(.*)$", linea.strip())
        if not m:
            continue
        ns, claves, prof, bytes_, nivel1 = m.groups()
        censo[ns.upper()] = {
            "claves": int(claves),
            "prof": int(prof),
            "bytes": int(bytes_),
            "nivel1": [] if nivel1.startswith("(") else [x for x in nivel1.split(",") if x],
        }
    return censo


def usos(codigo: str):
    """[(linea, global, [subíndices literales o None])]"""
    salida = []
    for n, linea in enumerate(codigo.split("\n"), 1):
        i = 0
        while True:
            i = linea.find("^", i)
            if i < 0:
                break
            m = re.match(r"\^([A-Za-z%][A-Za-z0-9%]*)", linea[i:])
            if not m:
                i += 1
                continue
            g = m.group(1).upper()
            j = i + m.end()
            subs = []
            if j < len(linea) and linea[j] == "(":
                nivel, buf, comillas = 0, "", False
                for c in linea[j + 1:]:
                    if c == '"':
                        comillas = not comillas
                        buf += c
                        continue
                    if not comillas:
                        if c == "(":
                            nivel += 1
                        elif c == ")":
                            if nivel == 0:
                                break
                            nivel -= 1
                        elif c == "," and nivel == 0:
                            subs.append(buf.strip())
                            buf = ""
                            continue
                    buf += c
                subs.append(buf.strip())
            salida.append((n, g, subs))
            i = j
    return salida


def audita(codigo: str, censo: dict) -> tuple[list, list]:
    errores, avisos = [], []
    nombres = list(censo.keys())
    for n, g, subs in usos(codigo):
        if g not in censo:
            cerca = difflib.get_close_matches(g, nombres, n=2, cutoff=0.6)
            pista = (" — ¿querías ^%s?" % " o ^".join(cerca)) if cerca else ""
            errores.append("L%d  ^%s no existe en este sistema%s" % (n, g, pista))
            continue
        info = censo[g]
        # La profundidad NO sirve como criterio: pararse en un nivel intermedio
        # (^RAG("doc",ID)) es legítimo y `prof` es el máximo, no un mínimo. El
        # discriminador real es otro: recorrer el PRIMER nivel con una variable
        # cuando en el sistema ese nivel tiene una sola clave.
        #   ^RAG(SET)  → con SET variable y nivel1={doc}, esto recorre el nivel 1
        #                (cuenta espacios de nombres) en vez de los documentos.
        # Medido: ese era exactamente el bug de NODECNT, que devolvía 1 de 1760.
        if subs and info["nivel1"] and len(info["nivel1"]) <= 3:
            primero = subs[0].strip()
            es_literal = primero.startswith('"') and primero.endswith('"')
            if es_literal:
                clave = primero[1:-1]
                if clave not in info["nivel1"]:
                    avisos.append(
                        "L%d  ^%s(\"%s\") — el primer nivel no aparece en el uso real (%s)"
                        % (n, g, clave, ",".join(info["nivel1"][:6]))
                    )
            elif primero:
                avisos.append(
                    "L%d  ^%s(%s) recorre el nivel 1 con una variable, pero ahí solo "
                    "hay %s: ¿buscabas el nivel siguiente? (^%s(\"%s\",…))"
                    % (n, g, primero, ",".join(info["nivel1"][:4]), g, info["nivel1"][0])
                )
    return errores, avisos


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--rutina", required=True)
    ap.add_argument("--bin", default="")
    ap.add_argument("--pdb", default="")
    ap.add_argument("--censo", default="", help="fichero con la salida de pdb:censo")
    a = ap.parse_args()

    if a.censo:
        censo = censo_desde_texto(pathlib.Path(a.censo).read_text(encoding="utf-8"))
    elif a.bin and a.pdb:
        censo = censo_leyendo(a.bin, a.pdb)
    else:
        raise SystemExit("hace falta --censo o (--bin y --pdb)")
    if not censo:
        raise SystemExit("censo vacio: no se puede auditar sin estructura de referencia")

    codigo = pathlib.Path(a.rutina).read_text(encoding="utf-8", errors="replace")
    errores, avisos = audita(codigo, censo)

    print("rutina: %s" % a.rutina)
    for e in errores:
        print("  ERROR  " + e)
    for w in avisos:
        print("  AVISO  " + w)
    if not errores and not avisos:
        print("  sin hallazgos")
    print("\n%d error(es), %d aviso(s) · censo con %d espacios"
          % (len(errores), len(avisos), len(censo)))
    raise SystemExit(1 if errores else 0)
