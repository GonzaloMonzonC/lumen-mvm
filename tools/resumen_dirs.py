#!/usr/bin/env python3
"""Paso 1 del corpus de codigo: RESUMEN POR DIRECTORIO con LLM (deepseek-flash).

Para cada carpeta con >=2 ficheros de codigo construye un prompt con:
  - ruta y crate (descripcion del Cargo.toml si la hay)
  - listado de ficheros (nombre, lineas, fragmento inicial: doc si la hay, si no
    las primeras lineas)
y pide un resumen en espanol que diga que hace, los identificadores clave, con
que otros modulos/crates/ADR se relaciona y que queda pendiente de entender.

Salida incremental y reanudable: corpus/resumen-dirs.json (clave repo/dir).
Uso: python3 tools/resumen_dirs.py [--max N] [--solo repo/dir]
"""
import argparse
import json
import os
import re
import sys
import time
from pathlib import Path

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from deepseek_cli import deepseek  # noqa: E402

BASE = os.path.expanduser(r"C:\Users\gonzalo\Documents\GitHub")
SALIDA = Path("corpus/resumen-dirs.json")
EXCL_D = {".git", "node_modules", "target", "dist", "build", "__pycache__", ".venv", "venv",
          ".wrangler", ".astro", "corpus", "pkg", "site", "cargo-target", "vendor",
          "dist-packages", "synapse", ".pytest_cache", ".mypy_cache", "initramfs-i686",
          "initramfs-wpatest", "initramfs"}
REPOS = ("lumen-protocol", "lumen-mvm", "lumen-wasm")
EXT = (".rs", ".m", ".py", ".ts", ".tsx", ".js", ".mjs", ".toml")

PROMPT = """Eres ingeniero del proyecto LUMEN y vas a documentar UNA carpeta de codigo para que otro ingeniero (o un buscador) entienda que hay ahi sin abrirla.

Carpeta: {ruta}
{nota_crate}
Ficheros (nombre, lineas, fragmento inicial):
{ficheros}

Escribe un resumen en espanol, texto plano (sin markdown, sin listas con asteriscos), de 90 a 160 palabras, que cubra:
1) que hace esta carpeta;
2) los ficheros o identificadores clave y para que sirve cada uno, nombrandolos tal cual aparecen;
3) con que otros modulos, crates o ADR se relaciona (nombralos: lumen-flota, lumen-pdb, ADR-003...), solo si se deduce de lo que ves; si no, dilo;
4) que queda pendiente de entender o es ambiguo.

No inventes nombres que no aparezcan arriba. No empieces por "Esta carpeta"."""


def frag(p, lineas):
    ext = p.suffix.lower()
    if ext == ".rs":
        doc = [l.strip()[3:].strip() for l in lineas[:25] if l.strip().startswith(("//!", "///"))]
        if doc:
            return " ".join(doc)[:220]
    if ext == ".py":
        for l in lineas[:12]:
            t = l.strip()
            if t.startswith('"""') or t.startswith("'''"):
                return t.strip('"\'')[:220]
    if ext in (".js", ".mjs", ".ts", ".tsx"):
        doc = [l.strip()[2:].strip() for l in lineas[:15] if l.strip().startswith("//")]
        if doc:
            return " ".join(doc)[:220]
    if ext == ".m":
        doc = [l.strip().lstrip("; ").strip() for l in lineas[:6] if l.strip().startswith(";")]
        if doc:
            return " ".join(doc)[:220]
    if ext == ".toml":
        return " ".join(l.strip() for l in lineas[:12])[:220]
    return " ".join(l.strip() for l in lineas[:4] if l.strip())[:220]


def recolecta():
    dirs = {}
    for repo in REPOS:
        raiz = os.path.join(BASE, repo)
        for dp, dn, fs in os.walk(raiz):
            dn[:] = [d for d in dn if d not in EXCL_D]
            rel = os.path.relpath(dp, raiz).replace("\\", "/")
            archivos = []
            for f in sorted(fs):
                p = Path(dp) / f
                if p.suffix.lower() not in EXT:
                    continue
                try:
                    lineas = p.read_text(encoding="utf-8", errors="replace").splitlines()
                except OSError:
                    continue
                archivos.append((f, len(lineas), frag(p, lineas), p))
            if len(archivos) < 2:
                continue
            clave = "%s/%s" % (repo, rel if rel != "." else "(raiz)")
            nota = ""
            for f, n, _fr, p in archivos:
                if f == "Cargo.toml":
                    try:
                        t = p.read_text(encoding="utf-8", errors="replace")
                        m = re.search(r'name\s*=\s*"([^"]+)"', t)
                        d = re.search(r'description\s*=\s*"([^"]+)"', t)
                        if m:
                            nota = "Crate: %s — %s\n" % (m.group(1), d.group(1) if d else "(sin descripcion)")
                    except OSError:
                        pass
                    break
            dirs[clave] = {"ruta": "%s/%s" % (repo, rel if rel != "." else ""), "nota": nota.strip(), "archivos": archivos}
    return dirs


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--max", type=int, default=0)
    ap.add_argument("--solo", default="")
    a = ap.parse_args()

    hechos = json.loads(SALIDA.read_text(encoding="utf-8")) if SALIDA.exists() else {}
    dirs = recolecta()
    pendientes = [k for k in sorted(dirs) if k not in hechos and (not a.solo or a.solo in k)]
    print("directorios:", len(dirs), "· ya hechos:", len(hechos), "· pendientes:", len(pendientes))
    if a.max:
        pendientes = pendientes[: a.max]

    for i, clave in enumerate(pendientes, 1):
        d = dirs[clave]
        listado = []
        for j, (f, n, fr, _p) in enumerate(d["archivos"]):
            if j < 14:
                listado.append("- %s (%d lineas): %s" % (f, n, fr or "(sin fragmento)"))
            else:
                listado.append("- %s (%d lineas)" % (f, n))
        if len(listado) > 60:
            listado = listado[:60] + ["- ... y %d ficheros mas" % (len(listado) - 60)]
        texto_ficheros = "\n".join(listado)[:5000]
        prompt = PROMPT.format(ruta=d["ruta"], nota_crate=d["nota"], ficheros=texto_ficheros)
        res, ms, uso = "", 0, {}
        for tope in (900, 2500):
            try:
                res, ms, uso = deepseek(prompt, max_tokens=tope)
            except Exception as e:  # noqa: BLE001
                print("  ERROR %s: %s" % (clave, str(e)[:120]))
                res = None
                break
            if (res or "").strip():
                break
        if res is None:
            continue
        if not (res or "").strip():
            print("  VACIO %s (finish=%s, razonando=%s)" % (clave, uso.get("_finish"), uso.get("_largo")))
            continue
        res = re.sub(r"\s+", " ", res).strip()
        hechos[clave] = {"ruta": "codigo/resumen/" + clave, "resumen": res, "ms": ms,
                         "tokens": uso.get("total_tokens"), "ts": time.strftime("%Y-%m-%d %H:%M")}
        SALIDA.write_text(json.dumps(hechos, ensure_ascii=False, indent=1), encoding="utf-8")
        print("  %2d/%2d %s  (%d chars, %d ms, %s tok)" % (i, len(pendientes), clave, len(res), ms, uso.get("total_tokens")))


if __name__ == "__main__":
    main()
