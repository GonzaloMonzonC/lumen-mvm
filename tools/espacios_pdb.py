#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Genera el mapa de ESPACIOS DE NOMBRES de la PDB a partir del código.

Para cada global (^CONFIG, ^RAG, ^FLOTA…): cuántas veces se usa de verdad, qué
forma tienen sus subíndices y en qué ficheros aparece. Los patrones salen de
normalizar los argumentos: las claves concretas se sustituyen por <clave>, los
ídolos por <id>, los números por <n>.

Es el documento que enseña a estructurar globales nuevas: no «qué es una PDB»
(eso ya lo cuenta el PRIMER), sino **cómo se están usando las que hay**.

Uso:
    python tools/espacios_pdb.py --rutinas ../lumen-mvm/routines \
        --src ../mvm-nas/src --salida docs/pdb/espacios-de-nombres.md
"""
import argparse
import pathlib
import re
from collections import Counter, defaultdict

RE_GLOB = re.compile(r"\^([A-Za-z%][A-Za-z0-9#%]*)")
RE_SUBS = re.compile(r"\^([A-Za-z%][A-Za-z0-9#%]*)\(")


def normaliza(args: str) -> str:
    """^RAG("doc","%ARB.m#3","texto") -> ^RAG(<espacio>,<clave>,<campo>)"""
    partes, nivel, actual, comillas = [], 0, "", False
    for c in args:
        if c == '"':
            comillas = not comillas
            if comillas:
                actual += "\x01"        # marca: este argumento venía entre comillas
            continue
        if comillas:
            actual += c
            continue
        if c == "(":
            nivel += 1
        elif c == ")":
            if nivel == 0:
                break
            nivel -= 1
        if c == "," and nivel == 0:
            partes.append(actual)
            actual = ""
        else:
            actual += c
    partes.append(actual)

    def tip(x: str, i: int) -> str:
        x = x.strip()
        if not x:
            return "<vacío>"
        if x.startswith("\x01"):
            # el primer argumento entrecomillado es el espacio lógico SOLO si hay
            # más niveles: ^RAG("doc",…) sí; ^CONFIG("llm_tokens") es una clave.
            return "<espacio>" if (i == 0 and len(partes) > 1) else "<clave>"
        if re.fullmatch(r"-?\d+(\.\d+)?", x):
            return "<n>"
        if re.fullmatch(r"[A-Z][A-Z0-9]{1,12}", x) and x.isupper():
            return "<CONST>"
        if re.fullmatch(r"\$[A-Z]{1,3}", x) or x.startswith("$"):
            return "<$intr>"
        return "<expr>"

    return ",".join(tip(p, i) for i, p in enumerate(partes))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--rutinas", required=True)
    ap.add_argument("--src", default="")
    ap.add_argument("--salida", required=True)
    a = ap.parse_args()

    ficheros = sorted(pathlib.Path(a.rutinas).glob("*.m"))
    if a.src:
        # Varias carpetas separadas por comas: el nodo tiene globals en el motor
        # (lumen-protocol) y en el servidor (mvm-nas/src). Con una sola, el mapa
        # salía incompleto — bajó de 151 a 148 sin que se notara.
        for d in [x for x in a.src.split(",") if x.strip()]:
            ficheros += sorted(pathlib.Path(d.strip()).glob("*.rs"))
    if not ficheros:
        raise SystemExit("sin fuentes")

    usos = Counter()
    patrones = defaultdict(Counter)
    donde = defaultdict(set)

    for f in ficheros:
        texto = f.read_text(encoding="utf-8", errors="replace")
        for m in RE_GLOB.finditer(texto):
            usos[m.group(1)] += 1
            donde[m.group(1)].add(f.name)
        for m in RE_SUBS.finditer(texto):
            i = m.end()
            nivel, buf = 0, ""
            for c in texto[i:]:
                if c == "(":
                    nivel += 1
                elif c == ")":
                    if nivel == 0:
                        break
                    nivel -= 1
                elif c == '"':
                    pass
                buf += c
                if len(buf) > 200:
                    break
            patrones[m.group(1)][normaliza(buf)] += 1

    lineas = [
        "# Espacios de nombres de la PDB",
        "",
        "Generado por `tools/espacios_pdb.py` a partir del código. **No editar a mano.**",
        "",
        "Una PDB es un árbol: cada global es una raíz y sus subíndices la rama.",
        "Este documento recoge cómo se usan las que existen, con el número de usos",
        "medido y la forma de sus subíndices. Sirve para dos cosas: entender una",
        "global ajena antes de tocarla, y no inventar una nueva cuando ya hay una.",
        "",
        "## Convenciones observadas",
        "",
        "- Nombres en **mayúsculas**, cortos (`^CONFIG`, `^RAG`, `^FLOTA`).",
        "- La primera clave suele ser el **espacio lógico** (`^RAG(\"doc\",…)`).",
        "- Los campos van **al final** y con nombre (`\"texto\"`, `\"ruta\"`, `\"fuente\"`):",
        "  así se puede recorrer la estructura sin saber cuántos campos hay.",
        "- El censo sale del **código**: una global escrita sólo desde una rutina `.m`",
        "  puede faltar hasta regenerar (p. ej. `^DOCTOR`, que escribe `%DOCTOR`).",
        "- Configuración del nodo en `^CONFIG`, siempre con clave en minúsculas.",
        "- Los ids de documento llevan su origen: `routines/%ARB.m#3`.",
        "",
        "## Globales, de más a menos usada",
        "",
        "| Global | Usos | Ficheros | Patrón más frecuente |",
        "|---|---:|---:|---|",
    ]
    # TODAS, no las 30 más usadas: con el top 30 desaparecían las globales
    # nuevas (^FORO tenía 31 usos y no salía), que son justo las que uno viene
    # a buscar aquí.
    for g, n in usos.most_common():
        pat = patrones[g].most_common(1)
        patron = ("^%s(%s)" % (g, pat[0][0])) if pat else "—"
        lineas.append("| `^%s` | %d | %d | `%s` |" % (g, n, len(donde[g]), patron[:80]))

    lineas += ["", "## Notas medidas que valen para cualquier global", "",
               "- `$DATA(^X)` devuelve **10** si hay descendientes, no 1: comprobar",
               "  `!= 0`, no `= 1` (bug real corregido el 8-dic-2026).",
               "- `$ORDER` necesita empezar por `\"\"` y terminar en `Q:K=\"\"`.",
               "- Las claves son **cadenas**: el orden es alfabético, no numérico.",
               "- Recorrer con `$ORDER` por nivel; recorrer TODO el árbol en cada tick",
               "  es lo que saturó la NAS (327 GB en 5 días).",
               "- En 32 bits el mapa de LMDB topa en ~1400 MB.",
               "- Las globales que **solo** usa el servidor en Rust se nombran como",
               "  texto (`get_str(host, \"RUTA\", …)`) y este mapa no las ve: el",
               "  escáner busca `^GLOBAL` en rutinas y fuentes del motor.", ""]

    p = pathlib.Path(a.salida)
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text("\n".join(lineas) + "\n", encoding="utf-8")
    print("escrito %s · %d globales · top: %s"
          % (p, len(usos), ", ".join("^" + g for g, _ in usos.most_common(5))))


if __name__ == "__main__":
    main()
