# -*- coding: utf-8 -*-
"""Reparto DEFINITIVO del corpus de lumen-mvm entre Maat, Seshat y Thot.

Principio: los tres corpus deben ser DISJUNTOS por tema, para que cada experto
falle en lo de los otros. Si un documento cae en dos, la demo de aislamiento se
cae sola.
"""
import pathlib

RAIZ = pathlib.Path("C:/Users/gonzalo/Documents/GitHub/lumen-mvm")

# Maat = todo el codigo M del repo + la guia del interprete
MAAT = ["docs/guia-repl-y-limitaciones.md"]
MAAT += [str(p.relative_to(RAIZ)).replace("\\", "/")
         for p in sorted((RAIZ / "routines").glob("*.m"))]
MAAT += [str(p.relative_to(RAIZ)).replace("\\", "/")
         for p in sorted((RAIZ / "tests").glob("*.m"))]

SESHAT = [
    "docs/caso-nas-ds216se.md",
    "docs/servidor-llm/07-lumen-memory.md",
    "docs/cron-interno.md",
    "routines/%LMB.m", "routines/%DS.m", "routines/%DIAG.m",
    "routines/%DIAG2.m", "routines/%LCHK.m",
    "routines/%B3SEED.m", "routines/%B4SEED.m", "routines/%B5SEED.m",
    "src/bin/lmdb_compact.rs", "src/bin/sqlite2lmdb.rs",
    "src/bin/bench_replicacion.rs", "src/bin/bench_lote.rs",
]

THOT = [
    "docs/lumen-mvm-y-lumen-protocol.md",
    "docs/exponer-un-nodo.md",
    "docs/arbol-conocimiento.md",
    "docs/como-funciona-todo.md",
    "docs/servidor-llm/10-flota-descubrimiento-mcp.md",
    "docs/servidor-llm/09-keys-roles-presupuestos.md",
    "docs/servidor-llm/08-aliases-permisos.md",
    "src/net.rs", "src/serve.rs",
    "routines/%NET.m", "routines/MCPENTRENODOS.m", "routines/MCPNODOS.m",
    "routines/MCPHOLA.m", "routines/PROBEMCP.m",
    "tests/flota/bateria_enjambre.py",
]

REPARTO = {"MAAT (lenguaje M)": MAAT, "SESHAT (PDB y disco)": SESHAT, "THOT (protocolo y MCP)": THOT}

usados = {}
for experto, ficheros in REPARTO.items():
    n = b = 0
    faltan = []
    for f in ficheros:
        p = RAIZ / f
        if not p.exists():
            faltan.append(f)
            continue
        if f in usados:
            print("  !! COLISION: %s esta en %s y en %s" % (f, usados[f], experto))
        usados[f] = experto
        n += 1
        b += p.stat().st_size
    print("%-26s %3d ficheros · %6.0f KB · ~%d trozos de 1 KB"
          % (experto, n, b / 1024, b / 1024))
    if faltan:
        print("      (no existen: %s)" % ", ".join(faltan))

todos = set()
for sub in ("docs", "routines", "tests", "src"):
    for p in (RAIZ / sub).rglob("*"):
        if p.is_file() and p.suffix in (".md", ".m", ".rs", ".py"):
            todos.add(str(p.relative_to(RAIZ)).replace("\\", "/"))
fuera = sorted(todos - set(usados))
print("\nFUERA (a proposito): %d ficheros" % len(fuera))
porzona = {}
for f in fuera:
    porzona.setdefault(f.split("/")[0], 0)
    porzona[f.split("/")[0]] += 1
print("   ", porzona)
print("   ejemplos:", fuera[:6])
