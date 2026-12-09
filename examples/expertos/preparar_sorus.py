# -*- coding: utf-8 -*-
"""Construye el corpus de SORUS: saber operar y diagnosticar el nodo.

Corpus deliberadamente DISJUNTO del de Seshat (almacenamiento) y del de Thot
(red y MCP): Sorus se queda con la operación — incidentes medidos, ciclo de
vida interno, exposición del nodo y los ADR que el sistema promete cumplir.

Troceado ~200 caracteres (corpus de prosa, no de código).
"""
import pathlib
import re
import subprocess

G = pathlib.Path("C:/Users/gonzalo/Documents/GitHub")
BASE = G / "expertos-demo" / "sorus"
BIN = G / "ct-lp/release/lumen-mvm.exe" if False else pathlib.Path("C:/Users/gonzalo/ct-lp/release/lumen-mvm.exe")
RUT = G / "lumen-mvm" / "routines"

FUENTES = [
    G / "lumen-mvm/docs/pdb/espacios-de-nombres.md",       # generado del código
    G / "lumen-protocol/docs/architecture/PDB_PRIMER.md",
    G / "lumen-protocol/docs/architecture/pdb-first-architecture.md",
    G / "lumen-mvm/docs/operacion/incidentes-medidos.md",  # PDB en operación
]

OBJ, MINI, MAXI = 200, 120, 340


def trocea(texto: str):
    """Corta por fronteras naturales, sin solape, y **con el título de su sección**.

    El título es la mitad del significado: un trozo que dice «se midió 0 KB/30 s»
    no dice de qué. Medido: sin título, «¿por qué se saturó la NAS?» traía el
    trozo del tick del cron en vez del incidente de los 327 GB; con el título
    («## 1. Un cron leyó 327 GB en cinco días») el trozo contiene los términos
    que el usuario usa.
    """
    bloques = re.split(r"\n\s*\n", texto)
    trozos, buf, titulo = [], "", ""
    for b in bloques:
        b = b.strip()
        if not b:
            continue
        if b.startswith("#"):
            titulo = b.split("\n")[0].lstrip("# ").strip()[:90]
        if len(buf) + len(b) + 2 <= OBJ:
            buf = (buf + "\n\n" + b).strip()
            continue
        if buf:
            trozos.append((titulo, buf))
        while len(b) > MAXI:
            corte = b.rfind(". ", 0, OBJ) or b.rfind(" ", 0, OBJ)
            corte = corte if corte > MINI else OBJ
            trozos.append((titulo, b[:corte].strip()))
            b = b[corte:].strip()
        buf = b
    if buf:
        trozos.append((titulo, buf))
    return [(t, x) for t, x in trozos if len(x) >= MINI]


def esc(s):
    return s.replace('"', "'").replace("\n", " ")


lineas = ["; corpus de SORUS — operacion y diagnostico del nodo"]
n_docs = n_trz = 0
for f in FUENTES:
    if not f.exists():
        print("  falta:", f.name)
        continue
    rel = "%s/%s" % (f.parent.name, f.name)
    for i, (tit, t) in enumerate(trocea(f.read_text(encoding="utf-8", errors="replace")), 1):
        did = "%s#%d" % (rel, i)
        if tit:
            t = "[%s] %s" % (tit, t)
        lineas.append('S ^RAG("doc","%s","texto")="%s"' % (esc(did), esc(t)))
        lineas.append('S ^RAG("doc","%s","ruta")="%s"' % (esc(did), rel))
        lineas.append('S ^RAG("doc","%s","fuente")="corpus"' % esc(did))
        n_trz += 1
    n_docs += 1

BASE.mkdir(parents=True, exist_ok=True)
(BASE / "carga.m").write_text("\n".join(lineas) + "\n", encoding="utf-8")
print("sorus: %d ficheros · %d trozos" % (n_docs, n_trz))

db = BASE / "sorus.db"
if db.exists():
    db.unlink()
subprocess.run([str(BIN), "-p", str(db), str(BASE / "carga.m")],
               capture_output=True, text=True, encoding="utf-8", errors="replace")
cfg = ('S ^CONFIG("nombre_nodo")="sorus" '
       'S ^CONFIG("rag_min_score")=0.45 '
       'S ^CONFIG("llm_memory_min_pct")=45 '
       'S ^CONFIG("llm_model_ds")="deepseek-chat" '
       'W $DEVICE("rag:stats","RAG"),!')
r = subprocess.run([str(BIN), "-p", str(db), "-e", cfg],
                   capture_output=True, text=True, encoding="utf-8", errors="replace")
print("\n".join(l for l in r.stdout.split("\n") if "docs=" in l))
