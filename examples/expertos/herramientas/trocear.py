# -*- coding: utf-8 -*-
"""Trocea el corpus de lumen-mvm y genera un carga.m por experto.

Decisiones, con motivo:
  · ~300 chars por trozo. Medido en el ecosistema: de 870 a 200 chars DOBLO el
    acierto sin cambiar de modelo (los trozos grandes diluyen el vector y
    comprimen los scores). 300 es el punto medio para codigo y prosa.
  · Sin solape. Los duplicados ocupan huecos del top-k y esconden citas buenas
    (caso real: 70 de 235 trozos repetidos invalidaron unas metricas).
  · Corte en frontera natural: frase en prosa, linea en codigo. Nunca a mitad
    de palabra.
  · El id lleva la ruta (`routines/%LMB.m#3`) y el texto empieza por el nombre
    del fichero: el motor cita por [id] y una ventana movil se salta el tag si
    no va al principio.

Uso:  python _corpus_trocear.py [maat|seshat|thot|todos]
Salida: <corpus>/<experto>/carga.m  +  <experto>/manifiesto.json
"""
import json
import pathlib
import re
import sys

RAIZ = pathlib.Path("C:/Users/gonzalo/Documents/GitHub/lumen-mvm")
SALIDA = pathlib.Path("C:/Users/gonzalo/Documents/GitHub/expertos-demo")

import os
OBJETIVO = int(os.environ.get("OBJ", 300))
MINIMO = int(os.environ.get("MINI", 120))
MAXIMO = int(os.environ.get("MAXI", 450))
SUF = os.environ.get("SUF", "")


def _limpia(t):
    t = t.replace("\r\n", "\n").replace("\r", "\n")
    t = t.replace("\t", " ")
    return t


def trocear_prosa(texto):
    """Por frases, acumulando hasta OBJETIVO."""
    texto = _limpia(texto)
    buf = ""
    for parrafo in re.split(r"\n\s*\n", texto):
        parrafo = " ".join(parrafo.split())
        if not parrafo:
            continue
        for frase in re.split(r"(?<=[.!?;:])\s+", parrafo):
            frase = frase.strip()
            if not frase:
                continue
            while len(frase) > MAXIMO:  # frase monstruosa: cortar por palabra
                corte = frase.rfind(" ", 0, OBJETIVO)
                corte = corte if corte >= MINIMO else OBJETIVO
                if buf:
                    yield buf
                    buf = ""
                yield frase[:corte].strip()
                frase = frase[corte:].strip()
            if len(buf) + len(frase) + 1 <= MAXIMO:
                buf = (buf + " " + frase).strip()
            else:
                if buf:
                    yield buf
                buf = frase
    if buf:
        yield buf


def trocear_codigo(texto):
    """Por lineas, acumulando hasta OBJETIVO (no parte una linea por la mitad)."""
    texto = _limpia(texto)
    buf = []
    largo = 0
    for linea in texto.split("\n"):
        linea = linea.rstrip()
        if len(linea) > MAXIMO:
            if buf:
                yield " ".join(buf)
                buf, largo = [], 0
            for i in range(0, len(linea), OBJETIVO):
                yield linea[i:i + OBJETIVO]
            continue
        if largo + len(linea) + 1 > MAXIMO and buf:
            yield " ".join(buf)
            buf, largo = [], 0
        buf.append(linea)
        largo += len(linea) + 1
    if buf:
        yield " ".join(buf)


def escapa_m(s):
    return s.replace('"', '""')


CORPUS = {}


def add(experto, ficheros):
    CORPUS[experto] = ficheros


excl = {"%LMB.m", "%DS.m", "%DIAG.m", "%DIAG2.m", "%LCHK.m", "%B3SEED.m",
        "%B4SEED.m", "%B5SEED.m", "%NET.m", "MCPENTRENODOS.m", "MCPNODOS.m",
        "MCPHOLA.m", "PROBEMCP.m"}

maat = ["docs/guia-repl-y-limitaciones.md"]
maat += [str(p.relative_to(RAIZ)).replace("\\", "/")
         for p in sorted((RAIZ / "routines").glob("*.m")) if p.name not in excl]
maat += [str(p.relative_to(RAIZ)).replace("\\", "/")
         for p in sorted((RAIZ / "tests").glob("*.m"))]

seshat = ["docs/caso-nas-ds216se.md", "docs/servidor-llm/07-lumen-memory.md",
          "docs/cron-interno.md",
          "routines/%LMB.m", "routines/%DS.m", "routines/%DIAG.m",
          "routines/%DIAG2.m", "routines/%LCHK.m",
          "routines/%B3SEED.m", "routines/%B4SEED.m", "routines/%B5SEED.m",
          "src/bin/lmdb_compact.rs", "src/bin/sqlite2lmdb.rs",
          "src/bin/bench_replicacion.rs", "src/bin/bench_lote.rs"]

thot = ["docs/lumen-mvm-y-lumen-protocol.md", "docs/exponer-un-nodo.md",
        "docs/arbol-conocimiento.md", "docs/como-funciona-todo.md",
        "docs/servidor-llm/10-flota-descubrimiento-mcp.md",
        "docs/servidor-llm/09-keys-roles-presupuestos.md",
        "docs/servidor-llm/08-aliases-permisos.md",
        "src/net.rs", "src/serve.rs",
        "routines/%NET.m", "routines/MCPENTRENODOS.m", "routines/MCPNODOS.m",
        "routines/MCPHOLA.m", "routines/PROBEMCP.m",
        "tests/flota/bateria_enjambre.py"]

add("maat", maat)
add("seshat", seshat)
add("thot", thot)


def construir(experto, ficheros):
    destino = SALIDA / (experto + SUF)
    destino.mkdir(parents=True, exist_ok=True)
    lineas = ["; corpus de %s — generado por _corpus_trocear.py" % experto.upper(),
              'K ^RAG("doc")']
    manifiesto = []
    total_chars = 0
    for rel in ficheros:
        p = RAIZ / rel
        if not p.exists():
            print("  !! falta", rel)
            continue
        texto = p.read_text(encoding="utf-8", errors="replace")
        trozos = (trocear_codigo if p.suffix in (".m", ".rs", ".py")
                  else trocear_prosa)(texto)
        nombre = p.name
        for n, trozo in enumerate(trozos, 1):
            trozo = trozo.strip()
            if len(trozo) < 40:      # migas sin valor
                continue
            did = "%s#%d" % (rel, n)
            cuerpo = "%s: %s" % (nombre, trozo)
            lineas.append('S ^RAG("doc","%s","texto")="%s"'
                          % (escapa_m(did), escapa_m(cuerpo)))
            lineas.append('S ^RAG("doc","%s","ruta")="%s"' % (escapa_m(did), rel))
            lineas.append('S ^RAG("doc","%s","fuente")="corpus"' % escapa_m(did))
            manifiesto.append({"id": did, "ruta": rel, "n": n,
                               "chars": len(cuerpo)})
            total_chars += len(cuerpo)
    (destino / "carga.m").write_text("\n".join(lineas) + "\n", encoding="utf-8")
    (destino / "manifiesto.json").write_text(
        json.dumps(manifiesto, ensure_ascii=False, indent=1), encoding="utf-8")
    medios = [m["chars"] for m in manifiesto] or [0]
    print("%-8s %3d ficheros · %4d trozos · %6.0f KB · medio %d chars"
          % (experto, len(ficheros), len(manifiesto), total_chars / 1024,
             sum(medios) / len(medios)))


cual = sys.argv[1] if len(sys.argv) > 1 else "todos"
for exp in (["maat", "seshat", "thot"] if cual == "todos" else [cual]):
    construir(exp, CORPUS[exp])
