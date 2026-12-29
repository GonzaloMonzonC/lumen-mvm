#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Genera el MANUAL del MVM a partir del propio repo — sin inventar nada.

Para cada intrínseca ($O, $D, $G…) y cada device ($DEVICE("llm:call")…):

  · recuento MEDIDO de usos en las rutinas
  · hasta 3 líneas literales del fuente, con fichero y número de línea
  · frases de la documentación del repo que la mencionan (citadas)

No afirma nada que no esté escrito. Lo que no aparece, no se pone.

Uso:
    python tools/manual_mvm.py --rutinas routines --docs docs \
        --salida manual.m

El fichero de salida son sentencias M (`S ^RAG("doc",...)`) listas para cargar
con `lumen-mvm -p <pdb> manual.m`. Cada documento queda con fuente
"gen:determinista", de modo que se puede medir —o retirar— sin tocar el resto
del corpus.

Dos defectos que costaron una tarde y quedan resueltos aquí:
  1. En M una cadena NO puede contener saltos de línea: el texto se une con "·".
  2. Escapar comillas ("") dentro de ("") falla en la práctica: se sustituyen
     por comillas simples. Con el escapado, MANUAL/$O se escribía en el fichero
     y el motor no lo cargaba (parecía un fallo del RAG).
"""
import argparse
import pathlib
import re
from collections import Counter

RUIDO = {"$HOME", "$PATH", "$USER", "$PWD", "$SHELL", "$TMP", "$LANG", "$APPDATA",
         "$LOCALAPPDATA", "$PROGRAMFILES", "$RANDOM"}

# `(?<!\$)` para no capturar la segunda mitad de una llamada extrínseca:
# `$$V^%SS(...)` es «etiqueta V de la rutina %SS», no la intrínseca $V.
RE_INTR = re.compile(r"(?<!\$)\$([A-Z]{1,3})\b")
RE_DEV = re.compile(r'\$DEVICE\("([a-z0-9:_]+)"')


def limpia(s: str) -> str:
    """Texto seguro para una cadena M: sin saltos y sin comillas dobles."""
    return s.replace('"', "'").replace("\n", " ").replace("\r", " ")


def id_limpio(s: str) -> str:
    """Id de documento sin comillas: MANUAL/$DEVICE(llm:call).

    Las comillas dentro de un id obligaban a escaparlas y el escáner de
    identificadores se corta en el paréntesis, así que el documento del device
    no podía empatar con la consulta. Con el id limpio, el nombre del documento
    y el símbolo que pregunta el usuario coinciden.
    """
    return s.replace('"', "").replace("'", "")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--rutinas", default="routines")
    ap.add_argument("--docs", default="docs")
    ap.add_argument("--extra-docs", default="", help="segundo dir de docs (opcional)")
    ap.add_argument("--salida", default="manual.m")
    ap.add_argument("--max-chars", type=int, default=520)
    ap.add_argument("--md", default="", help="escribe tambien el manual en Markdown")
    ap.add_argument("--semantica", default="docs/manual/semantica.md",
                    help="tabla curada de QUE HACE cada simbolo")
    ap.add_argument("--min-usos", type=int, default=2)
    a = ap.parse_args()

    semantica = {}
    sp = pathlib.Path(a.semantica)
    if sp.exists():
        for linea in sp.read_text(encoding="utf-8").splitlines():
            m = re.match(r"\|\s*`([^`]+)`\s*\|\s*([^|]+)\|\s*([^|]*)\|", linea)
            if m:
                semantica[m.group(1).strip()] = (m.group(2).strip(), m.group(3).strip())
    rutinas = sorted(pathlib.Path(a.rutinas).glob("*.m"))
    if not rutinas:
        raise SystemExit("no hay rutinas en %s" % a.rutinas)

    usos_i, donde_i = Counter(), {}
    usos_d, donde_d = Counter(), {}
    for p in rutinas:
        vistos = set()      # (fichero, linea) ya usados como ejemplo
        for n, linea in enumerate(p.read_text(encoding="utf-8", errors="replace").split("\n"), 1):
            for m in RE_INTR.finditer(linea):
                k = "$" + m.group(1)
                usos_i[k] += 1
                # Contar todas las llamadas de la línea está bien; guardar el
                # ejemplo una sola vez, también: si no, la ficha repite
                # `%AG.m:37` tres veces cuando la línea tiene tres $C.
                if (p.name, n) in vistos:
                    continue
                vistos.add((p.name, n))
                donde_i.setdefault(k, [])
                if len(donde_i[k]) < 3:
                    donde_i[k].append((p.name, n, linea.strip()[:150]))
            for m in RE_DEV.finditer(linea):
                k = '$DEVICE("%s")' % m.group(1)
                usos_d[k] += 1
                if (p.name, n) in vistos:
                    continue
                vistos.add((p.name, n))
                donde_d.setdefault(k, [])
                if len(donde_d[k]) < 3:
                    donde_d[k].append((p.name, n, linea.strip()[:150]))

    docs = sorted(pathlib.Path(a.docs).glob("**/*.md"))
    # El propio manual está dentro de docs/: si no se excluye, se cita a sí mismo
    # (medido: la ficha de $P acabó citando la frase de su propia ficha).
    salida_md = pathlib.Path(a.md).resolve() if a.md else None
    docs = [d for d in docs if d.resolve() != salida_md and d.name != "semantica.md"]
    if a.extra_docs:
        docs += sorted(pathlib.Path(a.extra_docs).glob("**/*.md"))

    def frases(nombre: str):
        pat = re.compile(r"(?<![\w$])" + re.escape(nombre) + r"(?![\w])")
        cands = []
        for d in docs:
            try:
                texto = d.read_text(encoding="utf-8", errors="replace")
            except OSError:
                continue
            for linea in texto.split("\n"):
                l = linea.strip()
                if len(l) < 25 or l.startswith(("|", "#")):
                    continue
                if pat.search(l):
                    cands.append(l)
        # Preferir una frase COMPLETA: las líneas de un .md van partidas a mano,
        # así que la primera que aparece suele acabar a media palabra.
        for c in cands:
            if c.rstrip().endswith((".", ":", ")")) and len(c) <= 200:
                return [c]
        return [cands[0][:170] + "…"] if cands else []

    def doc(nombre, usos, ejemplos, que):
        partes = ["%s — %s." % (nombre, que),
                  "Usos medidos en las rutinas del repo: %d." % usos]
        if ejemplos:
            partes.append("Ejemplos literales del fuente:")
            for f, n, t in ejemplos:
                partes.append("  %s:%d  %s" % (f, n, t))
        fr = frases(nombre.replace('$DEVICE("', "").replace('")', ""))
        if fr:
            partes.append("Segun la documentacion del repo: " + " / ".join(fr))
        return " · ".join(partes)[:a.max_chars]

    lineas = ["; manual del MVM — generado por tools/manual_mvm.py"]
    datos = []          # (nombre, usos, ejemplos, texto, tipo) para la salida MD
    entradas = 0
    for k, c in usos_i.most_common(60):
        if k in RUIDO or c < a.min_usos:
            continue
        did = "MANUAL/%s" % k
        txt = doc(k, c, donde_i.get(k, []), "intrinseca del M-Light")
        datos.append((k, c, donde_i.get(k, []), txt, "intrinseca"))
        lineas.append('S ^RAG("doc","%s","texto")="%s"' % (id_limpio(did), limpia(txt)))
        lineas.append('S ^RAG("doc","%s","ruta")="MANUAL"' % id_limpio(did))
        lineas.append('S ^RAG("doc","%s","fuente")="gen:determinista"' % id_limpio(did))
        entradas += 1

    vistos_dev = set()
    for k, c in usos_d.most_common(30):
        # `$DEVICE("llm:"_"free",…)` construye el nombre en tiempo de ejecución:
        # "llm:" no es un device, es medio nombre. No se documenta.
        if k.endswith(':")'):
            continue
        vistos_dev.add(k)
        did = "MANUAL/%s" % k
        txt = doc(k, c, donde_d.get(k, []), "device del nodo")
        datos.append((k, c, donde_d.get(k, []), txt, "device"))
        lineas.append('S ^RAG("doc","%s","texto")="%s"' % (id_limpio(did), limpia(txt)))
        lineas.append('S ^RAG("doc","%s","ruta")="MANUAL"' % id_limpio(did))
        lineas.append('S ^RAG("doc","%s","fuente")="gen:determinista"' % id_limpio(did))
        entradas += 1

    # 29-dic-2026: devices que existen (con SEMANTICA escrita en semantica.md) pero
    # que NO se usan en las rutinas del repo: py:call, ext:call, json:set,
    # pdb:json, shell:exec... El manual solo veia usos -> no aparecian.
    for k in sorted(semantica):
        if k in vistos_dev or not k.startswith('$DEVICE("') or k == '$DEVICE':
            continue
        did = "MANUAL/%s" % k
        txt = doc(k, 0, [], "device del nodo (sin usos en las rutinas del repo)")
        datos.append((k, 0, [], txt, "device"))
        lineas.append('S ^RAG("doc","%s","texto")="%s"' % (id_limpio(did), limpia(txt)))
        lineas.append('S ^RAG("doc","%s","ruta")="MANUAL"' % id_limpio(did))
        lineas.append('S ^RAG("doc","%s","fuente")="gen:determinista"' % id_limpio(did))
        entradas += 1
    if a.md:
        md = [
            "# Manual del MVM",
            "",
            "Generado desde el código por `tools/manual_mvm.py`. **No editar a mano.**",
            "",
            "Cada entrada lleva el número de usos medido en las rutinas del repo, "
            "ejemplos literales del fuente con `fichero:línea`, y las frases de la "
            "documentación que la mencionan. Nada está redactado por un modelo: "
            "lo que no aparece en el repo, no está aquí.",
            "",
            "## Índice",
            "",
            "**Cobertura: %d de %d símbolos con semántica escrita.** Los demás solo "
            "tienen usos y ejemplos: se marcan con un aviso porque la explicación "
            "no existe en el repositorio, y inventarla sería peor que dejarla "
            "pendiente." % (len([d for d in datos if d[0] in semantica]), len(datos)),
            "",
        ]
        md += ["- [`%s`](#%s) — %s, %d usos"
               % (k, k.lower().replace("$", "").replace("(", "").replace(")", "")
                  .replace('"', "").replace(":", "").replace("_", "-"),
                  t, c)
               for k, c, _e, _x, t in datos]
        md += ["", "---", ""]
        for k, c, ejemplos, txt, tipo in datos:
            md += ["## `%s`" % k, "", "**%s del nodo** · %d usos en las rutinas del repo."
                   % (tipo.capitalize(), c), ""]
            if k in semantica:
                que, nota = semantica[k]
                md += ["**Qué hace.** " + que, ""]
                if nota:
                    md += ["*" + nota + "*", ""]
            else:
                md += ["⚠ **Sin descripción en el repositorio.** Solo se conocen "
                       "sus usos y ejemplos. Para documentarlo, añade una fila a "
                       "`docs/manual/semantica.md`.", ""]
            if ejemplos:
                md += ["```m"]
                for f, n, t in ejemplos:
                    md.append("%s:%d  %s" % (f, n, t))
                md += ["```", ""]
            fr = [p for p in txt.split(" · ") if p.startswith("Segun la documentacion")]
            if fr:
                md += ["> " + fr[0].replace("Segun la documentacion del repo: ", ""), ""]
        pathlib.Path(a.md).parent.mkdir(parents=True, exist_ok=True)
        pathlib.Path(a.md).write_text("\n".join(md) + "\n", encoding="utf-8")
        print("manual MD: %d entradas -> %s" % (len(datos), a.md))

    pathlib.Path(a.salida).write_text("\n".join(lineas) + "\n", encoding="utf-8")
    print("manual: %d entradas (intrinsecas %d + devices %d) -> %s"
          % (entradas, len(usos_i), len(usos_d), a.salida))


if __name__ == "__main__":
    main()
