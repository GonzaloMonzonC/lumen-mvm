# -*- coding: utf-8 -*-
"""Prepara los tres nodos expertos: directorio, corpus, PDB y configuración.

No imprime la clave del LLM en ningún momento.
"""
import pathlib
import re
import shutil
import subprocess

BIN = r"C:/Users/gonzalo/ct-lp/release/lumen-mvm.exe"
GH = pathlib.Path("C:/Users/gonzalo/Documents/GitHub")
BASE = GH / "expertos-demo"
RUTINAS = GH / "lumen-mvm" / "routines"
ENV = pathlib.Path.home() / "AppData/Local/hermes/.env"

NODOS = [
    {"nombre": "maat", "puerto": 8150, "origen": "maat_150"},
    {"nombre": "seshat", "puerto": 8151, "origen": "seshat_150"},
    {"nombre": "thot", "puerto": 8152, "origen": "thot"},
]

# clave del LLM (no se imprime)
clave = ""
for linea in ENV.read_text(encoding="utf-8", errors="replace").split("\n"):
    m = re.match(r"\s*DEEPSEEK_API_KEY\s*=\s*(\S+)", linea)
    if m:
        clave = m.group(1).strip().strip('"').strip("'")
if not clave:
    raise SystemExit("no encuentro DEEPSEEK_API_KEY en .env")
print("clave del LLM: %d caracteres (no se muestra)" % len(clave))


def corre(args, **kw):
    return subprocess.run(args, capture_output=True, text=True, timeout=300,
                          encoding="utf-8", errors="replace", **kw)


for n in NODOS:
    nombre, origen = n["nombre"], n["origen"]
    destino = BASE / nombre
    destino.mkdir(parents=True, exist_ok=True)
    for f in ("carga.m", "manifiesto.json", "banco.json"):
        src = BASE / origen / f
        if src.exists() and src.resolve() != (destino / f).resolve():
            shutil.copy2(src, destino / f)

    db = destino / ("%s.db" % nombre)
    if db.exists():
        db.unlink()
    r = corre([BIN, "-p", str(db), str(destino / "carga.m")])
    if r.returncode != 0:
        print("  !! carga falló:", (r.stderr or r.stdout)[:200])

    pares = [x for x in NODOS if x["nombre"] != nombre]
    seed = ['S ^CONFIG("nombre_nodo")="%s"' % nombre,
            'S ^CONFIG("llm_key_deepseek")="%s"' % clave.replace('"', '""'),
            'S ^CONFIG("rag_scope")="*"',
            'S ^MCPDEMO("conf","par")="%s"' % pares[0]["nombre"],
            'S ^MCPDEMO("conf","url")="http://127.0.0.1:%d/mcp"' % pares[0]["puerto"]]
    for p in pares:
        seed.append('S ^SYS("MCP","%s","url")="http://127.0.0.1:%d/mcp"'
                    % (p["nombre"], p["puerto"]))
        seed.append('S ^SYS("MCP","%s","type")="http"' % p["nombre"])
    (destino / "seed.m").write_text("\n".join(seed) + "\n", encoding="utf-8")
    corre([BIN, "-p", str(db), str(destino / "seed.m")])

    ver = ('W "nodo=[",$G(^CONFIG("nombre_nodo")),"]",! '
           'W "key_len=",$L($G(^CONFIG("llm_key_deepseek"))),! '
           'W "rag=",$DEVICE("rag:stats","RAG"),! '
           'W "peers=",$G(^SYS("MCP","%s","url")),"|",$G(^SYS("MCP","%s","url")),!'
           % (pares[0]["nombre"], pares[1]["nombre"]))
    r = corre([BIN, "-p", str(db), "-e", ver])
    out = " ".join(l.strip() for l in (r.stdout or "").split("\n")
                   if l.strip() and "rutina(s)" not in l and "completed" not in l)
    print("  %-7s :%d  %s" % (nombre, n["puerto"], out[:150]))
