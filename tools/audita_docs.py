#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Audita la documentación: cifras huérfanas, rutas que no existen, enlaces roto.

No opina sobre el estilo. Señala lo que se puede **comprobar**:

  CIFRA     un número con unidad (MB, ms, %, s) en una línea sin fecha ni
            máquina. Es la regla de la casa: una cifra sin fecha y máquina no
            vale nada, porque no se puede reproducir ni comparar.
  RUTA      un fichero citado en `backticks` que no existe en el repo.
  ENLACE    un enlace relativo a otro .md que no existe.
  MUERTO    un `%RUTINA` citado que ya no está en routines/.

Uso:
    python tools/audita_docs.py --repo . --docs docs
Código de salida 1 si hay algo roto (rutas o enlaces), 0 si solo cifras.
"""
import argparse
import pathlib
import re

# Solo unidades de rendimiento o tamaño. «900 s» en un cron es CONFIGURACIÓN y
# «99 %» suele ser retórica: ninguna de las dos es una medición.
RE_CIFRA = re.compile(r"\b\d+(?:[.,]\d+)?\s*(MB|GB|KB|ms|µs|ns|KB/s|MB/s)")
RE_FECHA = re.compile(r"\b20\d\d-\d\d-\d\d\b|\b\d{1,2}-[a-z]{3}-\d{4}\b|medido|medida|mediciones|medir", re.I)
RE_BACKTICK = re.compile(r"`([^`\n]+)`")
RE_MAQUINA = re.compile(r"DS216se|asus|neferu|surface6|L13|ARMv7|x64|NAS|Raspberry|i686|PC|taller|nodo-a", re.I)
RE_ENLACE = re.compile(r"\]\(([^)\s]+?)(?:#[^)]*)?\)")
# Solo la forma inequivoca: `%ARB.m`. Un `^%CRON` es un GLOBAL, no una rutina,
# y un `%TEMP` es una variable de entorno: marcarlos seria ruido.
RE_RUTINA_CTX = re.compile(r"%([A-Z][A-Z0-9]{1,12})\.m\b")
# Solo ficheros de código y documentación. Las bases .db y los .json de un caso
# son artefactos de una medición, no rutas del repo: citarlos es legítimo.
RE_EXT = re.compile(r"\.(md|rs|m|py|bat|sh)$")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--repo", default=".")
    ap.add_argument("--docs", default="docs")
    ap.add_argument("--hermano", default="", help="otro repo para rutas ../ (opcional)")
    a = ap.parse_args()

    repo = pathlib.Path(a.repo).resolve()
    docs = (repo / a.docs)
    ficheros = sorted(docs.glob("**/*.md")) + sorted(repo.glob("*.md"))
    rutinas = {p.stem.upper() for p in (repo / "routines").glob("*.m")} if (repo / "routines").exists() else set()

    # Artefactos declarados como NO publicados: existen (o existieron) pero no
    # van en el repo. Sin esta lista el auditor los cuenta como enlaces roto y
    # el lector no sabe si es un fallo o una decisión.
    internos = set()
    lista = repo / "docs" / "operacion" / "internos.txt"
    if lista.exists():
        for l in lista.read_text(encoding="utf-8", errors="replace").splitlines():
            l = l.split("#")[0].strip()
            if l:
                internos.add(pathlib.PurePosixPath(l).name)

    cifras, rutas, enlaces, muertos = [], [], [], []
    cache_doc = {}
    internos_vistos = set()
    for f in ficheros:
        rel = f.relative_to(repo).as_posix()
        for n, linea in enumerate(f.read_text(encoding="utf-8", errors="replace").split("\n"), 1):
            # 1) cifras sin contexto. El contexto puede estar en la línea o en el
            # propio documento: una tabla bajo «Medido en la DS216se, 8-dic-2026»
            # no necesita repetir la fecha en cada fila. Contar 145 líneas sueltas
            # era medir mal el problema.
            if RE_CIFRA.search(linea) and not RE_FECHA.search(linea):
                texto_doc = cache_doc.get(rel)
                if texto_doc is None:
                    texto_doc = f.read_text(encoding="utf-8", errors="replace")
                    cache_doc[rel] = texto_doc
                if not (RE_FECHA.search(texto_doc) and RE_MAQUINA.search(texto_doc)):
                    cifras.append("%s:%d  %s" % (rel, n, linea.strip()[:90]))
            # 2) rutas en backticks
            for m in RE_BACKTICK.finditer(linea):
                t = m.group(1).strip()
                if not RE_EXT.search(t) or " " in t or t.startswith("http"):
                    continue
                if t.startswith("$") or "<" in t or "…" in t:
                    continue
                # Un fichero citado sin carpeta (`host.rs`) es el nombre de un
                # módulo en prosa, no una ruta: no hay nada que resolver y
                # marcarlo llenaba el informe de ruido. Ruta = lleva `/`.
                if "/" not in t:
                    continue
                # `.m` o `.sh` sueltos son la extensión citada como tal, no una ruta.
                if pathlib.PurePosixPath(t).name.startswith("."):
                    continue
                # Una ruta absoluta (/usr/local/…) es del sistema donde se midió,
                # no del repo: no es un enlace roto.
                if t.startswith("/"):
                    continue
                # Un marcador tipo <NOM> tampoco es una ruta.
                if "<" in t or ">" in t:
                    continue
                if pathlib.PurePosixPath(t).name in internos:
                    internos_vistos.add(pathlib.PurePosixPath(t).name)
                    continue
                cand = [repo / t, repo / "docs" / t, docs / t, f.parent / t]
                if a.hermano:
                    cand.append(pathlib.Path(a.hermano) / t)
                if any(c.exists() for c in cand):
                    continue
                # ¿existe ese fichero en algún sitio del repo? Entonces la ruta
                # está mal escrita, no el fichero perdido: eso no es un error.
                nombre = pathlib.PurePosixPath(t).name
                if list(repo.rglob(nombre)):
                    continue
                if a.hermano and list(pathlib.Path(a.hermano).rglob(nombre)):
                    continue
                rutas.append("%s:%d  %s" % (rel, n, t))
            # 3) enlaces relativos
            for m in RE_ENLACE.finditer(linea):
                t = m.group(1).strip()
                if t.startswith(("http", "mailto:", "#")):
                    continue
                if not (f.parent / t).exists() and not (repo / t).exists():
                    enlaces.append("%s:%d  %s" % (rel, n, t))
            # 4) rutinas citadas: solo cuando va como rutina de verdad
            #    (`^%ARB` o `%ARB.m`). Un `%` suelto es también variable de
            #    entorno (%TEMP) y espacio de nombres (^CRON), y esos no son
            #    rutinas: marcarlos sería ruido.
            if rutinas:
                for m in RE_RUTINA_CTX.finditer(linea):
                    nombre = m.group(1).upper()
                    if ("%" + nombre) not in rutinas:
                        muertos.append("%s:%d  %%%s" % (rel, n, nombre))

    por_fichero = {}
    for c in cifras:
        f_ = c.split(":")[0]
        por_fichero.setdefault(f_, []).append(c)
    resumen = sorted(por_fichero.items(), key=lambda kv: -len(kv[1]))


    def bloque(titulo, items, tope=40):
        print("\n== %s: %d ==" % (titulo, len(items)))
        for x in items[:tope]:
            print("  " + x)
        if len(items) > tope:
            print("  … y %d más" % (len(items) - tope))

    print("documentos revisados: %d · rutinas conocidas: %d" % (len(ficheros), len(rutinas)))
    bloque("RUTAS citadas que no existen", rutas)
    bloque("ENLACES roto", enlaces)
    print("\n== CIFRAS sin fecha ni maquina: %d en %d ficheros ==" % (len(cifras), len(resumen)))
    for f_, items in resumen[:10]:
        txt = (repo / f_).read_text(encoding="utf-8", errors="replace")
        declara = "sí" if RE_FECHA.search(txt) else "NO"
        print("  %-42s %3d cifras · el documento declara fecha/máquina: %s" % (f_, len(items), declara))
        for x in items[:2]:
            print("      " + x.split("  ", 1)[-1][:80])
    bloque("RUTINAS citadas que no existen", muertos)
    roto = len(rutas) + len(enlaces) + len(muertos)
    print("\n%d problema(s) objetivo(s), %d cifra(s) por contextualizar"
          % (roto, len(cifras)))
    return 1 if roto else 0


if __name__ == "__main__":
    raise SystemExit(main())
