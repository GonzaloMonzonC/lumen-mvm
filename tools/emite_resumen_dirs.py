#!/usr/bin/env python3
"""Emite corpus/codigo-resumen-dirs.m desde corpus/resumen-dirs.json.

ids  codigo/resumen/<repo>/<dir>#<n>   fuente  CODIGO-RESUMEN-DIR
Formato identico al inventario (limpia_m, tope 510, cabecera [ruta] ).
"""
import json
import os
import sys
from pathlib import Path

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from inventario_codigo import limpia_m, troza  # noqa: E402

FUENTE = "CODIGO-RESUMEN-DIR"
SALIDA = Path("corpus/codigo-resumen-dirs.m")
ENTRADA = Path("corpus/resumen-dirs.json")


def main():
    datos = json.loads(ENTRADA.read_text(encoding="utf-8"))
    lineas, n = [], 0
    for clave in sorted(datos):
        res = (datos[clave].get("resumen") or "").strip()
        if not res:
            continue
        rid = "codigo/resumen/" + clave
        for t in troza(rid, res):
            n += 1
            did = "%s#%d" % (rid, n)
            lineas.append('S ^RAG("doc","%s","texto")="%s"' % (limpia_m(did), limpia_m(t)))
            lineas.append('S ^RAG("doc","%s","ruta")="%s"' % (limpia_m(did), limpia_m(rid)))
            lineas.append('S ^RAG("doc","%s","fuente")="%s"' % (limpia_m(did), FUENTE))
    SALIDA.write_text("\n".join(lineas) + "\n", encoding="utf-8")
    print("resumenes:", len(datos), "· trozos:", n, "·", SALIDA)


if __name__ == "__main__":
    main()
