#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Genera el sitio de documentación de lumen-mvm a partir de los .md.

Sin framework y sin build: markdown -> HTML con una plantilla común. El resultado
es un directorio `site/` que se sirve tal cual en Cloudflare Pages.

    python tools/site_gen.py --src . --out site

Decisiones de diseño:

- **Una página por documento**, con su ancla y navegación lateral por bloques.
- **El índice es una portada de verdad**, no una lista de ficheros: qué es, qué
  pieza buscas y a dónde ir.
- **Sin JavaScript**: no hay buscador que dependa de red; el CSS resuelve el
  móvil con un `<details>` nativo.
- **Los enlaces internos .md se reescriben** a .html; si un enlace apunta a un
  fichero que no existe, se marca en la salida (no se deja roto en silencio).
"""
import argparse
import html
import pathlib
import posixpath
import re

import markdown

# (bloque, [(ruta_md, título corto)])
BLOQUES = [
    ("Empezar", [
        ("docs/empezar.md", "De cero a un nodo"),
        ("docs/como-funciona-todo.md", "Cómo funciona todo"),
    ]),
    ("El lenguaje", [
        ("docs/manual-mvm.md", "Manual del MVM"),
        ("docs/manual/semantica.md", "Semántica de los símbolos"),
        ("docs/guia-repl-y-limitaciones.md", "REPL y limitaciones"),
        ("docs/auto-mejora-self.md", "Auto-mejora (%SELF)"),
    ]),
    ("El gateway", [
        ("docs/servidor-llm/README.md", "Introducción"),
        ("docs/servidor-llm/01-diseno.md", "Diseño"),
        ("docs/servidor-llm/02-api.md", "API"),
        ("docs/servidor-llm/03-claves.md", "Claves y roles"),
        ("docs/servidor-llm/04-memoria-rag.md", "Memoria y corpus"),
        ("docs/servidor-llm/05-flota-mcp.md", "Flota y MCP"),
        ("docs/servidor-llm/06-operacion.md", "Operación"),
    ]),
    ("La base", [
        ("docs/pdb/espacios-de-nombres.md", "Espacios de nombres"),
        ("docs/pdb/pasar-la-db-por-puntero.md", "Pasar la base"),
        ("docs/cron-interno.md", "Trabajos periódicos"),
        ("docs/arbol-conocimiento.md", "Árbol de conocimiento"),
    ]),
    ("Operar", [
        ("docs/operacion/diagnostico.md", "Diagnóstico"),
        ("docs/exponer-un-nodo.md", "Exponer un nodo"),
        ("docs/caso-nas-ds216se.md", "Caso: NAS DS216se"),
        ("docs/lumen-mvm-y-lumen-protocol.md", "Los dos repositorios"),
    ]),
]

CSS = """
:root{--bg:#FBF9F4;--panel:#F4F1EA;--tx:#1F1E1B;--dim:#6B6558;--line:#E2DCD0;
--accent:#8A6D3B;--code:#221F1A;--code-tx:#EDE8DE}
*{box-sizing:border-box}
body{margin:0;background:var(--bg);color:var(--tx);
 font:17px/1.65 -apple-system,BlinkMacSystemFont,"Segoe UI",Helvetica,Arial,sans-serif}
a{color:var(--accent);text-decoration:none}a:hover{text-decoration:underline}
.wrap{display:grid;grid-template-columns:270px minmax(0,1fr);max-width:1240px;margin:0 auto;gap:2.5rem;padding:0 1.4rem}
header.top{grid-column:1/-1;display:flex;align-items:baseline;gap:1rem;
 padding:1.4rem 0 1rem;border-bottom:1px solid var(--line)}
header.top .brand{font:600 1.15rem/1 Georgia,"Times New Roman",serif;letter-spacing:.01em}
header.top .brand span{color:var(--accent)}
header.top .sub{color:var(--dim);font-size:.9rem}
nav.side{position:sticky;top:1rem;align-self:start;max-height:calc(100vh - 2rem);
 overflow:auto;padding:1rem 0 3rem;font-size:.93rem}
nav.side h4{margin:1.3rem 0 .4rem;font:600 .72rem/1 inherit;letter-spacing:.12em;
 text-transform:uppercase;color:var(--dim)}
nav.side a{display:block;padding:.22rem 0;color:var(--tx)}
nav.side a.on{color:var(--accent);font-weight:600}
main{padding:1.6rem 0 6rem;min-width:0}
main h1{font:600 2.05rem/1.2 Georgia,serif;margin:.2rem 0 1.4rem}
main h2{font:600 1.35rem/1.3 Georgia,serif;margin:2.4rem 0 .7rem;padding-top:.6rem;
 border-top:1px solid var(--line)}
main h3{font:600 1.08rem/1.35 inherit;margin:1.7rem 0 .5rem}
main p,main li{max-width:74ch}
main ul,main ol{padding-left:1.3rem}
code{background:var(--panel);border:1px solid var(--line);border-radius:4px;
 padding:.08em .34em;font:.88em/1.4 ui-monospace,SFMono-Regular,Consolas,monospace}
pre{background:var(--code);color:var(--code-tx);padding:1rem 1.1rem;border-radius:8px;
 overflow:auto;font-size:.86rem;line-height:1.55}
pre code{background:none;border:0;padding:0;color:inherit}
blockquote{margin:1.2rem 0;padding:.55rem 1rem;border-left:3px solid var(--accent);
 background:var(--panel);color:#37332B}
blockquote p{margin:.3rem 0}
.tabla{overflow:auto;margin:1.1rem 0}
table{border-collapse:collapse;font-size:.92rem;min-width:60%}
th,td{border:1px solid var(--line);padding:.45rem .7rem;text-align:left;vertical-align:top}
th{background:var(--panel);font-weight:600}
footer.nav{grid-column:1/-1;display:flex;justify-content:space-between;gap:1rem;
 border-top:1px solid var(--line);padding:1.4rem 0 3rem;font-size:.95rem}
.hero{padding:3rem 0 2rem;max-width:70ch}
.hero h1{font:600 2.6rem/1.15 Georgia,serif;margin:0 0 1rem}
.hero p{font-size:1.09rem;color:#3A362E}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(230px,1fr));gap:.9rem;margin:2rem 0}
.card{border:1px solid var(--line);background:#fff;border-radius:10px;padding:1rem 1.1rem}
.card b{display:block;font:600 1rem/1.3 Georgia,serif;margin-bottom:.25rem}
.card span{color:var(--dim);font-size:.87rem}
details.mob{display:none}
@media(max-width:860px){
 .wrap{grid-template-columns:1fr;gap:0}
 nav.side{position:static;max-height:none;display:none;border-bottom:1px solid var(--line)}
 nav.side.open{display:block}
 details.mob{display:block;margin:.8rem 0;font-size:.95rem}
}
"""

PLANTILLA = """<!doctype html><html lang="es"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>{titulo} · LUMEN</title>
<meta name="description" content="{desc}">
<style>{css}</style></head><body><div class="wrap">
<header class="top"><div class="brand">LUMEN <span>·</span> documentación</div>
<div class="sub">{sub}</div></header>
<details class="mob"><summary>Índice</summary>{nav}</details>
<nav class="side">{nav}</nav>
<main>{cuerpo}</main>
{pie}
</div></body></html>"""


def nav_html(slugs, actual=None):
    out = []
    for bloque, items in BLOQUES:
        out.append("<h4>%s</h4>" % bloque)
        for ruta, corto in items:
            if ruta not in slugs:
                continue
            slug = slugs[ruta]
            cls = ' class="on"' if slug == actual else ""
            out.append('<a href="/%s.html"%s>%s</a>' % (slug, cls, html.escape(corto)))
    return "\n".join(out)


def slug_de(ruta: str) -> str:
    s = ruta.removesuffix(".md").replace("docs/", "")
    s = s.replace("/README", "").replace("README", "index")
    return re.sub(r"[^a-z0-9]+", "-", s.lower()).strip("-")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default=".")
    ap.add_argument("--out", default="site")
    a = ap.parse_args()
    src, out = pathlib.Path(a.src), pathlib.Path(a.out)
    out.mkdir(parents=True, exist_ok=True)

    slugs = {r: slug_de(r) for _, items in BLOQUES for r, _ in items if (src / r).exists()}
    titulos = {r: t for _, items in BLOQUES for r, t in items}
    descs = {}

    orden = [r for _, items in BLOQUES for r, _ in items if r in slugs]
    faltan = []

    for i, ruta in enumerate(orden):
        md_txt = (src / ruta).read_text(encoding="utf-8", errors="replace")
        # enlaces .md -> .html resolviendo la ruta RELATIVA al documento
        def _resolver(m):
            enlace, ancla = m.group(1), m.group(2) or ""
            base = posixpath.dirname(ruta)
            destino = posixpath.normpath(posixpath.join(base, enlace))
            if destino in slugs:
                return "](/%s.html%s)" % (slugs[destino], ancla)
            faltan.append((ruta, enlace))
            return m.group(0)

        md_txt = re.sub(r"\]\(([^)#]+\.md)(#[^)]*)?\)", _resolver, md_txt)

        cuerpo = markdown.markdown(
            md_txt, extensions=["tables", "fenced_code", "toc", "sane_lists"],
            output_format="html5")
        # las tablas, envueltas para que hagan scroll en móvil
        cuerpo = cuerpo.replace("<table>", '<div class="tabla"><table>').replace("</table>", "</table></div>")
        # quitar el H1 del markdown: ya lo pone la plantilla
        cuerpo = re.sub(r"<h1>(.*?)</h1>", "", cuerpo, count=1, flags=re.S)

        titulo = titulos.get(ruta, ruta)
        # descripción: primera frase de prosa del documento
        plano = re.sub(r"<!--.*?-->", " ", md_txt, flags=re.S)
        plano = re.sub(r"^#{1,6}.*$", " ", plano, flags=re.M)
        plano = re.sub(r"[`*_>|#\-]", " ", plano)
        frase = re.sub(r"\s+", " ", plano).strip()
        descs[ruta] = (frase[:155] + "…") if len(frase) > 155 else frase

        prev_r = orden[i - 1] if i else None
        next_r = orden[i + 1] if i + 1 < len(orden) else None
        pie = ['<footer class="nav">']
        pie.append('<a href="/%s.html">← %s</a>' % (slugs[prev_r], html.escape(titulos[prev_r])) if prev_r else "<span></span>")
        pie.append('<a href="/%s.html">%s →</a>' % (slugs[next_r], html.escape(titulos[next_r])) if next_r else "<span></span>")
        pie.append("</footer>")

        (out / (slugs[ruta] + ".html")).write_text(PLANTILLA.format(
            titulo=html.escape(titulo), desc=html.escape(descs[ruta]), css=CSS,
            sub=html.escape(titulo), nav=nav_html(slugs, slugs[ruta]),
            cuerpo="<h1>%s</h1>%s" % (html.escape(titulo), cuerpo),
            pie="\n".join(pie)), encoding="utf-8")

    # portada
    tarjetas = []
    for bloque, items in BLOQUES:
        for ruta, corto in items:
            if ruta in slugs:
                tarjetas.append('<a class="card" href="/%s.html"><b>%s</b><span>%s</span></a>'
                                % (slugs[ruta], html.escape(corto), html.escape(descs[ruta][:110] + "…")))
    portada = """
<div class="hero">
<h1>Una red de nodos que saben cosas</h1>
<p>Un binario que convierte cualquier máquina en un nodo: intérprete M, base de datos
jerárquica, gateway compatible con OpenAI y recuperación con citas. Sin instalar nada,
sin servicio central, sin configuración que multiplicar.</p>
<p>Esta es su documentación. Empieza por <a href="/empezar.html">de cero a un nodo</a>
si quieres arrancar uno, o por <a href="/como-funciona-todo.html">cómo funciona todo</a>
si quieres entenderlo antes.</p>
</div>
<div class="grid">%s</div>
""" % "\n".join(tarjetas)
    (out / "index.html").write_text(PLANTILLA.format(
        titulo="Documentación", desc="Documentación de LUMEN: el nodo, el lenguaje, el gateway y la red.",
        css=CSS, sub="", nav=nav_html(slugs), cuerpo=portada, pie=""), encoding="utf-8")

    print("sitio: %d documentos + portada -> %s" % (len(orden), out))
    if faltan:
        print("enlaces a .md que no existen (revisar):")
        for origen, objetivo in faltan[:10]:
            print("  %s -> %s" % (origen, objetivo))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
