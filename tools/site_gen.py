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
        ("docs/parser-mlight-fallos.md", "Fallos del parser"),
    ]),
    ("El gateway", [
        ("docs/servidor-llm/README.md", "Introducción"),
        ("docs/servidor-llm/01-diseno.md", "Diseño"),
        ("docs/servidor-llm/02-api.md", "API"),
        ("docs/servidor-llm/03-claves.md", "Claves y roles"),
        ("docs/servidor-llm/04-memoria-rag.md", "Memoria y corpus"),
        ("docs/servidor-llm/05-flota-mcp.md", "Flota y MCP"),
        ("docs/servidor-llm/06-operacion.md", "Operación"),
        ("docs/servidor-llm/07-foro.md", "El foro entre nodos"),
        ("docs/servidor-llm/08-rutas-dinamicas.md", "Rutas dinámicas"),
        ("docs/servidor-llm/09-relay.md", "El relay entre nodos"),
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
:root{--bg:#0a0a0f;--card:#111118;--line:#1a1a24;--tx:#f3f4f6;--tx2:#d1d5db;
--dim:#9ca3af;--faint:#6b7280;--cyan:#22d3ee;--purple:#a855f7}
*{box-sizing:border-box}
/* barras de desplazamiento: las del tema, no las nativas del sistema.
   Las nativas claras (con flechas) rompian el negro del resto de la pagina. */
html{scrollbar-color:#2b2b3b var(--bg);scrollbar-width:thin}
::-webkit-scrollbar{width:11px;height:11px}
::-webkit-scrollbar-track{background:transparent}
::-webkit-scrollbar-thumb{background:#262634;border:3px solid transparent;border-radius:99px;
 background-clip:content-box}
::-webkit-scrollbar-thumb:hover{background:#3a3a52;border:3px solid transparent;
 background-clip:content-box}
::-webkit-scrollbar-corner{background:transparent}
pre::-webkit-scrollbar,pre::-webkit-scrollbar-track{background:transparent}
pre::-webkit-scrollbar{height:9px}
pre::-webkit-scrollbar-thumb{background:#2a2a3a;border:2px solid transparent;
 background-clip:content-box}
pre::-webkit-scrollbar-thumb:hover{background:#3d3d55;border:2px solid transparent;
 background-clip:content-box}
body{margin:0;background:var(--bg);color:var(--tx2);min-height:100vh;
 font:16px/1.7 Inter,-apple-system,BlinkMacSystemFont,"Segoe UI",system-ui,sans-serif;
 background-image:radial-gradient(ellipse 80% 50% at 50% -20%,rgba(34,211,238,.05),transparent 70%),
  linear-gradient(to right,rgba(26,26,36,.55) 1px,transparent 1px),
  linear-gradient(to bottom,rgba(26,26,36,.55) 1px,transparent 1px);
 background-size:100% 100%,64px 64px,64px 64px;background-attachment:fixed}
a{color:var(--cyan);text-decoration:none}a:hover{text-decoration:underline}
.mono{font-family:"JetBrains Mono",ui-monospace,SFMono-Regular,Consolas,monospace}
.wrap{display:grid;grid-template-columns:264px minmax(0,1fr);max-width:1260px;margin:0 auto;
 gap:2.4rem;padding:0 1.4rem}
header.top{grid-column:1/-1;display:flex;align-items:center;gap:.9rem;flex-wrap:wrap;
 padding:1.3rem 0 1rem;border-bottom:1px solid var(--line);position:relative}
header.top::before{content:"";position:absolute;left:0;right:0;top:0;height:3px;
 background:linear-gradient(90deg,var(--cyan),var(--purple))}
header.top .brand{font:600 1.02rem/1 Inter,sans-serif;letter-spacing:-.01em;color:var(--tx)}
header.top .brand span{color:var(--cyan)}
header.top .sub{font:.72rem/1 "JetBrains Mono",monospace;letter-spacing:.16em;
 text-transform:uppercase;color:var(--faint)}
nav.side{position:sticky;top:1rem;align-self:start;max-height:calc(100vh - 2rem);
 overflow:auto;padding:1.1rem 0 3rem;font-size:.92rem}
nav.side h4{margin:1.4rem 0 .45rem;font:.68rem/1 "JetBrains Mono",monospace;
 letter-spacing:.16em;text-transform:uppercase;color:var(--faint)}
nav.side a{display:block;padding:.26rem 0;color:var(--tx2);border-left:2px solid transparent;
 padding-left:.7rem;margin-left:-.7rem;transition:color .2s,border-color .2s}
nav.side a:hover{color:var(--tx);text-decoration:none;border-color:var(--line)}
nav.side a.on{color:var(--cyan);border-color:var(--cyan);font-weight:500}
main{padding:1.7rem 0 6rem;min-width:0}
main h1{font:600 2rem/1.2 Inter,sans-serif;letter-spacing:-.02em;color:var(--tx);margin:.1rem 0 1.5rem}
main h2{font:600 1.28rem/1.3 Inter,sans-serif;letter-spacing:-.01em;color:var(--tx);
 margin:2.6rem 0 .8rem;padding-top:.9rem;border-top:1px solid var(--line)}
main h3{font:600 1.02rem/1.4 Inter,sans-serif;color:var(--tx);margin:1.8rem 0 .5rem}
main p,main li{max-width:76ch;color:var(--tx2)}
main strong{color:var(--tx)}
main ul,main ol{padding-left:1.2rem}
main li::marker{color:var(--faint)}
code{font-family:"JetBrains Mono",monospace;background:#0e0e14;border:1px solid var(--line);
 border-radius:5px;padding:.1em .38em;font-size:.86em;color:var(--cyan)}
pre{background:#08080c;border:1px solid var(--line);border-radius:12px;padding:1rem 1.15rem;
 overflow:auto;font-size:.845rem;line-height:1.65;position:relative}
pre code{background:none;border:0;padding:0;color:var(--tx2);font-size:inherit}
blockquote{margin:1.3rem 0;padding:.7rem 1.1rem;border-left:2px solid var(--cyan);
 background:rgba(34,211,238,.045);border-radius:0 10px 10px 0;color:var(--dim)}
blockquote p{margin:.35rem 0;max-width:76ch}
blockquote strong{color:var(--tx)}
.tabla{overflow:auto;margin:1.2rem 0;border:1px solid var(--line);border-radius:12px}
table{border-collapse:collapse;font-size:.9rem;width:100%}
th,td{padding:.55rem .8rem;text-align:left;vertical-align:top;border-bottom:1px solid var(--line)}
th{background:#0e0e15;color:var(--tx);font:600 .78rem/1.4 "JetBrains Mono",monospace;
 letter-spacing:.06em;text-transform:uppercase}
tr:last-child td{border-bottom:0}
tbody tr:hover{background:rgba(34,211,238,.03)}
footer.nav{grid-column:1/-1;display:flex;justify-content:space-between;gap:1rem;
 border-top:1px solid var(--line);padding:1.5rem 0 3rem;font-size:.92rem}
.hero{padding:3.2rem 0 2rem;max-width:72ch}
.hero .kicker{font:.72rem/1 "JetBrains Mono",monospace;letter-spacing:.18em;text-transform:uppercase;
 color:var(--cyan);margin-bottom:1.1rem}
.hero h1{font:600 2.7rem/1.12 Inter,sans-serif;letter-spacing:-.03em;margin:0 0 1.1rem;color:var(--tx)}
.hero p{font-size:1.06rem;color:var(--dim);max-width:66ch}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(240px,1fr));gap:.85rem;margin:2.2rem 0}
.card{display:block;border:1px solid var(--line);background:rgba(17,17,24,.8);border-radius:14px;
 padding:1rem 1.1rem;transition:transform .25s cubic-bezier(.4,0,.2,1),border-color .25s}
.card:hover{transform:translateY(-4px);border-color:rgba(34,211,238,.35);text-decoration:none}
.card b{display:block;font:600 .98rem/1.35 Inter,sans-serif;color:var(--tx);margin-bottom:.3rem}
.card span{color:var(--faint);font-size:.85rem;line-height:1.5}
details.mob{display:none}
@media(max-width:880px){
 .wrap{grid-template-columns:1fr;gap:0}
 nav.side{position:static;max-height:none;display:none;border-bottom:1px solid var(--line)}
 nav.side.open{display:block}
 details.mob{display:block;margin:.9rem 0;color:var(--dim);font-size:.95rem}
 .hero h1{font-size:2rem}
 main h1{font-size:1.6rem}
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
        cuerpo = re.sub(r"<h1[^>]*>.*?</h1>", "", cuerpo, count=1, flags=re.S)

        titulo = titulos.get(ruta, ruta)
        # descripción: primera frase de prosa del documento
        # Descripcion: primer parrafo de PROSA de verdad (sin citas, tablas,
        # codigo, titulos ni fechas). Si no hay, la tarjeta va sin descripcion:
        # mejor vacia que con un recorte del encabezado.
        NL = chr(10)
        limpio = re.sub(r'<!--.*?-->', ' ', md_txt, flags=re.S)
        limpio = re.sub(r'```.*?```', ' ', limpio, flags=re.S)
        limpio = re.sub(r'^\s*(#{1,6}|>|\||\*\s|-\s|\d+\.\s).*$', ' ', limpio, flags=re.M)
        limpio = limpio.replace('---', ' ')
        frase = ''
        for parrafo in re.split(NL + r'\s*' + NL, limpio):
            t = re.sub(r'\s+', ' ', re.sub(r'[`*|#[\]\]]', ' ', parrafo)).strip()
            if len(t) < 60 or re.search(r'\b(19|20)\d{2}\b', t):
                continue
            corte = t.find('. ')
            if 40 < corte < 200:
                frase = t[:corte + 1]
            elif len(t) > 150:
                frase = t[:150].rsplit(' ', 1)[0] + '…'
            else:
                frase = t
            break
        descs[ruta] = frase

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
<pre><code>curl -L -o lumen-mvm https://github.com/GonzaloMonzonC/lumen-mvm/releases/latest/download/lumen-mvm-x86_64-linux-musl
chmod +x lumen-mvm
./lumen-mvm -p nodo.db -r routines --serve --bind 127.0.0.1 --port 8142</code></pre>
<p>Esta es su documentación. Sigue por <a href="/empezar.html">de cero a un nodo</a>
para arrancarlo paso a paso, o por <a href="/como-funciona-todo.html">cómo funciona todo</a>
si quieres entenderlo primero. Y si no quieres instalar nada, el
<a href="https://colab.research.google.com/github/GonzaloMonzonC/lumen-mvm/blob/main/examples/colab/lumen_quickstart.ipynb">cuaderno de Colab</a>
lo hace todo en el navegador.</p>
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
