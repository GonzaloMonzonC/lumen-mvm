#!/usr/bin/env python3
"""Paso 3 del corpus de codigo: PIEZAS (firmas publicas con su doc) como trozos.

Por cada `pub fn`, `pub struct`, `pub enum`, `pub trait` de los .rs:
  - junta las lineas de doc inmediatamente anteriores (///)
  - junta la firma (hasta '{' o ';')
  - emite un trozo  [codigo/<repo>/<ruta>]  fn|struct|... NOMBRE: doc · firma
    (id codigo/<repo>/<ruta>#n, fuente CODIGO-PIEZAS, tope 510)

Uso: python3 tools/piezas_codigo.py --corpus corpus/codigo-piezas.m --manifiesto corpus/codigo-piezas.json
"""
import argparse
import json
import os
import re
import sys
from pathlib import Path

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from inventario_codigo import limpia_m, troza  # noqa: E402

BASE = os.path.expanduser(r"C:\Users\gonzalo\Documents\GitHub")
FUENTE = "CODIGO-PIEZAS"
REPOS = ("lumen-protocol", "lumen-mvm", "lumen-wasm")
EXCL_D = {".git", "node_modules", "target", "dist", "build", "__pycache__", ".venv", "venv",
          ".wrangler", ".astro", "corpus", "pkg", "site", "cargo-target", "vendor",
          "dist-packages", "synapse", ".pytest_cache", ".mypy_cache", "initramfs"}

RE_ITEM = re.compile(r"^\s*pub(?:\([a-z]+\))?\s+(async\s+)?(fn|struct|enum|trait)\s+([A-Za-z_][A-Za-z0-9_]*)\b")


def piezas_de(path, lineas):
    """[(tipo, nombre, doc, firma)] de un .rs"""
    out = []
    for i, l in enumerate(lineas):
        m = RE_ITEM.match(l)
        if not m:
            continue
        tipo, nombre = m.group(2), m.group(3)
        # doc: lineas /// inmediatamente anteriores (hacia atras, saltando atributos)
        j = i - 1
        doc = []
        while j >= 0:
            t = lineas[j].strip()
            if t.startswith("///"):
                doc.append(t[3:].strip())
                j -= 1
            elif t.startswith("#[") or t.startswith("#!["):
                j -= 1
            else:
                break
        doc = " ".join(reversed(doc))
        # firma: desde esta linea hasta '{' o ';' (o 6 lineas)
        firma = []
        for k in range(i, min(i + 7, len(lineas))):
            s = lineas[k].strip()
            firma.append(s)
            if "{" in s or s.endswith(";"):
                break
        firma = " ".join(firma).split("{")[0] if tipo != "fn" else " ".join(firma)
        firma = re.sub(r"\s+", " ", firma).strip().rstrip("{").strip()
        out.append((tipo, nombre, doc, firma[:300]))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--corpus", default="corpus/codigo-piezas.m")
    ap.add_argument("--manifiesto", default="corpus/codigo-piezas.json")
    ap.add_argument("--solo-doc", action="store_true")
    a = ap.parse_args()

    n = 0
    stats = {}
    lineas_m = []
    for repo in REPOS:
        raiz = os.path.join(BASE, repo)
        tot = 0
        for dp, dn, fs in os.walk(raiz):
            dn[:] = [d for d in dn if d not in EXCL_D]
            for f in sorted(fs):
                if not f.endswith(".rs"):
                    continue
                p = Path(dp) / f
                try:
                    lineas = p.read_text(encoding="utf-8", errors="replace").splitlines()
                except OSError:
                    continue
                rel0 = os.path.relpath(str(p), raiz).replace("\\", "/")
                if "/tests/" in "/" + rel0 or rel0.endswith("tests.rs") or "/bin/" in "/" + rel0 and "_test" in rel0:
                    continue
                pz = piezas_de(str(p), lineas)
                if a.solo_doc:
                    pz = [x for x in pz if (x[2] or "").strip()]
                if not pz:
                    continue
                rel = os.path.relpath(str(p), raiz).replace("\\", "/")
                rid = "codigo/%s/%s" % (repo, rel)
                for tipo, nombre, doc, firma in pz:
                    n += 1
                    tot += 1
                    cuerpo = "%s %s: %s · %s" % (tipo, nombre, doc or "(sin doc)", firma)
                    for t in troza(rid, cuerpo):
                        did = "%s#%d" % (rid, n)
                        lineas_m.append('S ^RAG("doc","%s","texto")="%s"' % (limpia_m(did), limpia_m(t)))
                        lineas_m.append('S ^RAG("doc","%s","ruta")="%s"' % (limpia_m(did), limpia_m(rid)))
                        lineas_m.append('S ^RAG("doc","%s","fuente")="%s"' % (limpia_m(did), FUENTE))
        stats[repo] = tot
    Path(a.corpus).parent.mkdir(parents=True, exist_ok=True)
    Path(a.corpus).write_text("\n".join(lineas_m) + "\n", encoding="utf-8")
    Path(a.manifiesto).write_text(json.dumps({"fuente": FUENTE, "trozos": n, "repos": stats}, ensure_ascii=False), encoding="utf-8")
    print("piezas:", n, "·", stats)


if __name__ == "__main__":
    main()
