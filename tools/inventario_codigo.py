#!/usr/bin/env python3
"""Inventario DETERMINISTA de codigo (sin LLM) -> corpus para el nodo.

Genera trozos con ide `codigo/<repo>/...` y fuente CODIGO-INVENTARIO:
  · por repo: MAPA con los crates (nombre, descripcion) y los binarios
  · por Cargo.toml: crate, version, descripcion, dependencias internas (path)
  · por fichero: cabecera (crate, lineas, comentario de documentacion) y
    'define: ...' con los identificadores publicos (fn/struct/enum/trait/const,
    routines M, def/class de Python, exports de JS/TS)

Uso:
  python3 tools/inventario_codigo.py --repo ../lumen-protocol --repo ../lumen-mvm \
      --repo ../lumen-wasm --corpus corpus/codigo-inventario.m \
      --manifiesto corpus/codigo-inventario.json
"""
import argparse
import json
import os
import re
from pathlib import Path

EXCL_D = {".git", "node_modules", "target", "dist", "build", "__pycache__", ".venv", "venv",
          ".wrangler", ".astro", "corpus", "pkg", "site", "cargo-target", "vendor",
          "dist-packages", "synapse", ".pytest_cache", ".mypy_cache"}
EXT = {".rs", ".m", ".py", ".ts", ".tsx", ".js", ".mjs", ".toml"}
MAX = 510
FUENTE = "CODIGO-INVENTARIO"


def limpia_m(s: str) -> str:
    s = (s or "").replace("\r", " ").replace("\n", " · ").replace("\t", " ")
    s = re.sub(r"\s+", " ", s).strip()
    return s.replace('"', "'")


def troza(etiqueta: str, cuerpo: str) -> list:
    """Parte `cuerpo` en trozos <= MAX con la etiqueta `[ruta] ` delante."""
    cab = "[%s] " % etiqueta
    tope = MAX - len(cab)
    if tope < 80:
        tope = MAX - 60
        cab = "[%s] " % etiqueta[-55:]
    out = []
    cuerpo = cuerpo.strip()
    if len(cuerpo) <= tope:
        return [cab + cuerpo]
    # partir por ', ' para no cortar identificadores a la mitad donde se pueda
    partes = cuerpo.split(", ")
    actual = ""
    for p in partes:
        cand = (actual + ", " + p).strip(", ") if actual else p
        if len(cand) <= tope:
            actual = cand
        else:
            if actual:
                out.append(cab + actual)
            actual = p[:tope]
    if actual:
        out.append(cab + actual)
    return out


def doc_de_fichero(path, lineas):
    """Comentario de documentacion inicial segun lenguaje."""
    ext = path.suffix.lower()
    if ext == ".rs":
        doc = []
        for l in lineas[:40]:
            t = l.strip()
            if t.startswith("//!"):
                doc.append(t[3:].strip())
            elif t.startswith("///"):
                doc.append(t[3:].strip())
            elif t.startswith("//") and not doc:
                doc.append(t[2:].strip())
            elif doc:
                break
        return " ".join(doc)[:400]
    if ext in (".js", ".mjs", ".ts", ".tsx"):
        doc = []
        for l in lineas[:40]:
            t = l.strip()
            if t.startswith("//") and not t.startswith("///"):
                doc.append(t[2:].strip())
            elif t.startswith("/*"):
                doc.append(t[2:].lstrip("*").strip())
            elif t:
                break
        return " ".join(doc)[:400]
    if ext == ".py":
        for i, l in enumerate(lineas[:30]):
            t = l.strip()
            if t.startswith('"""') or t.startswith("'''"):
                c = t.strip('"\'')
                if c:
                    return c[:300]
                # docstring multilinea
                cuerpo = []
                for l2 in lineas[i + 1:i + 6]:
                    cuerpo.append(l2.strip())
                    if '"""' in l2 or "'''" in l2:
                        break
                return " ".join(cuerpo).strip('"\' ')[:300]
            if t and not t.startswith("#"):
                break
        return ""
    if ext == ".m":
        doc = []
        for l in lineas[:8]:
            t = l.strip()
            if t.startswith(";"):
                doc.append(t.lstrip("; ").strip())
            elif t:
                break
        return " ".join(doc)[:300]
    return ""


def ident_de_fichero(path, lineas):
    ext = path.suffix.lower()
    nombres = []
    if ext == ".rs":
        pat = re.compile(r"^\s*pub(?:\([a-z]+\))?\s+(?:async\s+)?(fn|struct|enum|trait|const|static|type|mod)\s+([A-Za-z_]\w*)")
        for l in lineas:
            m = pat.match(l)
            if m:
                nombres.append(("%s %s" % (m.group(1), m.group(2))) if m.group(1) in ("fn", "mod") else m.group(2))
        for l in lineas:
            if re.match(r"^\s*(?:pub\s+)?fn\s+main\b", l):
                nombres.append("fn main")
                break
    elif ext == ".m":
        pat = re.compile(r"^([A-Za-z%][A-Za-z0-9%]*)\([^)]*\)")
        for l in lineas:
            m = pat.match(l)
            if m and m.group(1).upper() not in ("FOR", "IF", "DO", "QUIT", "HALT", "WRITE", "SET", "KILL"):
                nombres.append(m.group(1))
    elif ext == ".py":
        pat = re.compile(r"^(?:async\s+)?(def|class)\s+([A-Za-z_]\w*)")
        for l in lineas:
            m = pat.match(l)
            if m and not m.group(2).startswith("_"):
                nombres.append(m.group(2))
    elif ext in (".js", ".mjs", ".ts", ".tsx"):
        pat = re.compile(r"^\s*(?:export\s+)?(?:default\s+)?(?:async\s+)?(function|class|const|let|interface|type)\s+([A-Za-z_$][\w$]*)")
        for l in lineas:
            m = pat.match(l)
            if m and m.group(1) in ("function", "class", "interface", "type"):
                nombres.append(m.group(2))
    vistos, out = set(), []
    for n in nombres:
        if n not in vistos:
            vistos.add(n)
            out.append(n)
    return out


def lee_cargo(path):
    """(name, version, description, internal path deps, bin names) de un Cargo.toml."""
    try:
        txt = path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return None
    m = re.search(r"\[package\][^\[]*?name\s*=\s*\"([^\"]+)\"", txt, re.S)
    if not m:
        return None
    nom = m.group(1)
    v = re.search(r'\[package\][^\[]*?version\s*=\s*"([^"]+)"', txt, re.S)
    d = re.search(r'\[package\][^\[]*?description\s*=\s*"([^"]+)"', txt, re.S)
    internas = sorted({mm.group(1) for mm in re.finditer(r'^\s*([A-Za-z0-9_-]+)\s*=\s*\{[^}]*path\s*=', txt, re.M)})
    bins = re.findall(r'\[\[bin\]\][^\[]*?name\s*=\s*"([^"]+)"', txt, re.S)
    return {"name": nom, "version": v.group(1) if v else "", "description": d.group(1) if d else "",
            "internas": internas, "bins": bins, "txt": txt}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--repo", action="append", required=True)
    ap.add_argument("--corpus", required=True)
    ap.add_argument("--manifiesto", required=True)
    a = ap.parse_args()

    lineas_m = []
    n_tr = 0
    stats = {}

    def escribe(ruta_id, texto):
        nonlocal n_tr
        n_tr += 1
        did = "%s#%d" % (ruta_id, n_tr)
        lineas_m.append('S ^RAG("doc","%s","texto")="%s"' % (limpia_m(did), limpia_m(texto)))
        lineas_m.append('S ^RAG("doc","%s","ruta")="%s"' % (limpia_m(did), limpia_m(ruta_id)))
        lineas_m.append('S ^RAG("doc","%s","fuente")="%s"' % (limpia_m(did), FUENTE))

    for repo in a.repo:
        raiz = Path(repo).resolve()
        nombre = raiz.name
        st = {"ficheros": 0, "trozos": 0, "crates": 0, "bins": 0, "chars": 0}
        crates, bins = [], []

        # 1) Cargo.toml primero: crates y binarios del repo
        for dirpath, dirs, ficheros in os.walk(raiz):
            dirs[:] = [d for d in dirs if d not in EXCL_D]
            if "Cargo.toml" in ficheros:
                info = lee_cargo(Path(dirpath) / "Cargo.toml")
                if info:
                    rel = os.path.relpath(Path(dirpath) / "Cargo.toml", raiz).replace("\\", "/")
                    rid = "codigo/%s/%s" % (nombre, rel)
                    for c in info["bins"] + re.findall(r'\[\[bin\]\][^\[]*?name\s*=\s*"([^"]+)"', info["txt"], re.S):
                        if c not in bins:
                            bins.append(c)
                    crates.append((info["name"], info["description"], rel))
                    st["crates"] += 1
                    cuerpo = "crate %s v%s: %s." % (info["name"], info["version"], info["description"] or "(sin descripcion)")
                    if info["internas"]:
                        cuerpo += " Depende (path) de: %s." % ", ".join(info["internas"])
                    for t in troza(rid, cuerpo):
                        escribe(rid, t); st["trozos"] += 1; st["chars"] += len(t)

        mapa = "CRATES: " + " · ".join("%s (%s)" % (n, d or "-") for n, d, _ in crates)
        if bins:
            mapa += " · BINARIOS: " + ", ".join(sorted(bins))
        for t in troza("codigo/%s/MAPA" % nombre, mapa):
            escribe("codigo/%s/MAPA" % nombre, t); st["trozos"] += 1; st["chars"] += len(t)

        # 2) ficheros de codigo
        for dirpath, dirs, ficheros in os.walk(raiz):
            dirs[:] = [d for d in dirs if d not in EXCL_D]
            for f in sorted(ficheros):
                p = Path(dirpath) / f
                if p.suffix.lower() not in EXT:
                    continue
                if p.name == "Cargo.toml":
                    continue
                if p.name.startswith("package-lock") or p.name.endswith(".d.ts"):
                    continue
                try:
                    lineas = p.read_text(encoding="utf-8", errors="replace").splitlines()
                except OSError:
                    continue
                if not lineas:
                    continue
                rel = os.path.relpath(p, raiz).replace("\\", "/")
                rid = "codigo/%s/%s" % (nombre, rel)
                st["ficheros"] += 1
                es_bin = "/bin/" in "/" + rel
                if es_bin:
                    st["bins"] += 1
                doc = doc_de_fichero(p, lineas)
                cab = "%s%s, %d lineas.%s" % ("BINARIO (co) " if "src/bin/" in rel else "", p.suffix.lstrip("."),
                                             len(lineas), (" " + doc) if doc else "")
                for t in troza(rid, cab):
                    escribe(rid, t); st["trozos"] += 1; st["chars"] += len(t)
                ids = ident_de_fichero(p, lineas)
                if ids:
                    for t in troza(rid, "define: " + ", ".join(ids)):
                        escribe(rid, t); st["trozos"] += 1; st["chars"] += len(t)
        stats[nombre] = st

    Path(a.corpus).parent.mkdir(parents=True, exist_ok=True)
    Path(a.corpus).write_text("\n".join(lineas_m) + "\n", encoding="utf-8")
    Path(a.manifiesto).write_text(json.dumps({"fuente": FUENTE, "trozos": n_tr, "repos": stats}, ensure_ascii=False, indent=1),
                                  encoding="utf-8")
    print("trozos:", n_tr)
    for k, v in stats.items():
        print("  %-16s ficheros=%d crates=%d bins=%d trozos=%d" % (k, v["ficheros"], v["crates"], v["bins"], v["trozos"]))


if __name__ == "__main__":
    main()
