"""Compara encabezados del .md con los del .html generado, pagina a pagina.

Detecta truncados del render (un `<` sin cerrar se come el resto del documento).
"""
import re, sys, pathlib

sys.path.insert(0, str(pathlib.Path('tools').resolve()))
import site_gen

RAIZ = pathlib.Path('.').resolve()


def slug_de(ruta):
    """Mismo criterio de nombre que site_gen: docs/a/b.md -> a-b, README -> padre."""
    p = ruta[len('docs/'):] if ruta.startswith('docs/') else ruta
    p = p[:-3] if p.endswith('.md') else p
    p = p.replace('/', '-')
    if p.endswith('-README') or p == 'README':
        p = p[:-7] if p.endswith('-README') else 'index'
    return p

problemas = 0
for _bloque, docs in site_gen.BLOQUES:
    for ruta, titulo in docs:
        md = (RAIZ / ruta).read_text(encoding='utf-8')
        # encabezados de nivel 2 y 3 (los que cuentan como secciones)
        en_md = len(re.findall(r'^#{2,3}\s+\S', md, flags=re.M))
        html_path = RAIZ / 'site' / (slug_de(ruta) + '.html')
        if html_path is None or not html_path.exists():
            print('SIN HTML   %-45s' % ruta)
            problemas += 1
            continue
        html = html_path.read_text(encoding='utf-8')
        en_html = len(re.findall(r'<h[23][ >]', html))
        estado = 'OK ' if en_html >= en_md else 'TRUNCADO'
        if en_html < en_md:
            problemas += 1
        print('%s md=%-3d html=%-3d %s' % (estado, en_md, en_html, ruta))
print('\n%d pagina(s) con problema' % problemas)
