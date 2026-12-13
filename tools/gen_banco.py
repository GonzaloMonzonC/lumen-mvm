#!/usr/bin/env python3
"""Genera un banco de preguntas a partir del corpus, usando el propio nodo.

Por que: un banco escrito a mano mide lo que se me ocurre preguntar, y ademas se
contamina con el vocabulario del corpus (las 30 preguntas actuales salen bien
porque comparten palabras con los documentos). Aqui se toma un fragmento real y
se pide al nodo una pregunta cuya respuesta este SOLO en el, PARAFRASEADA: la
verdad es el fichero de ese fragmento, y el modelo no puede copiar las palabras
clave (si las copia, mide recuperacion lexica; si parafrasea, mide la brecha).

Uso:
  URL=.../v1/chat/completions TOKEN=... python tools/gen_banco.py \
      --corpus corpus/lumen-mvm.m --corpus corpus/lumen-protocol.m \
      --n 70 --out tools/bancos/banco_generado.json
"""
import argparse
import json
import os
import random
import re
import sys
import urllib.request

PAT = re.compile(r'S \^RAG\("doc","([^"]+)","texto"\)="(.*)"\s*$')
PROMPT = (
    "Lee este fragmento de la documentacion de un proyecto de software.\n\n"
    "---\n%s\n---\n\n"
    "Escribe UNA pregunta tecnica cuya respuesta este SOLO en ese fragmento.\n"
    "Reglas: parafrasea, NO copies literalmente las palabras clave del fragmento; "
    "la pregunta debe entenderse sin ver el texto; responde SOLO con la pregunta, "
    "sin comillas ni explicaciones."
)


def carga(rutas):
    docs = []
    for r in rutas:
        with open(r, encoding="utf-8", errors="replace") as f:
            for linea in f:
                m = PAT.match(linea.rstrip("\n"))
                if m:
                    docs.append((m.group(1), m.group(2)))
    return docs


def pregunta(url, token, texto):
    cuerpo = json.dumps({
        "model": os.environ.get("MODEL", "lumen-ds"),
        "messages": [{"role": "user", "content": PROMPT % texto}],
        # 800 y no 120: deepseek-flash GASTA TOKENS DE RAZONAMIENTO. Con un tope
        # bajo el razonamiento se lo come entero y el nodo responde 502
        # "el razonamiento agotó el tope de salida y no quedó texto" (medido
        # 12-dic: era el 50% de los fallos del generador, no el proveedor).
        "max_tokens": 800,
    }).encode()
    req = urllib.request.Request(url, data=cuerpo, method="POST", headers={
        "Content-Type": "application/json", "Authorization": "Bearer " + token})
    with urllib.request.urlopen(req, timeout=120) as r:
        d = json.loads(r.read().decode())
    if "choices" not in d:
        return ""
    c = d["choices"][0]["message"].get("content", "")
    # la respuesta trae la traza del nodo ("— modelo: ..."): se corta
    c = c.split("— modelo:")[0].strip().strip('"').strip()
    return " ".join(c.split())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--corpus", action="append", required=True)
    ap.add_argument("--n", type=int, default=70)
    ap.add_argument("--min-chars", type=int, default=220)
    ap.add_argument("--semilla", type=int, default=12)
    ap.add_argument("--pausa", type=float, default=0.0,
                    help="segundos entre llamadas: el proveedor da 502 si se le acosa")
    ap.add_argument("--out", required=True)
    a = ap.parse_args()

    url = os.environ.get("URL", "")
    token = os.environ.get("TOKEN", "")
    if not url or not token:
        raise SystemExit("faltan URL y TOKEN")

    docs = [d for d in carga(a.corpus) if len(d[1]) >= a.min_chars]
    print("fragmentos candidatos:", len(docs), flush=True)
    random.seed(a.semilla)
    muestra = random.sample(docs, min(a.n, len(docs)))

    banco = []
    for i, (did, texto) in enumerate(muestra, 1):
        p = ""
        # El nodo puede devolver 502/504 del proveedor de turno: se reintenta una
        # vez y, si falla, se salta la pregunta. Un banco de 68 vale igual que 70;
        # abortar por una llamada perdida no.
        for intento in (1, 2):
            try:
                p = pregunta(url, token, texto[:1200])
                break
            except Exception as e:
                print("   (fallo intento %d: %s)" % (intento, str(e)[:60]), flush=True)
        if len(p) < 15:
            continue
        banco.append({"tipo": "generada", "pregunta": p, "clave": did,
                      "doc_origen": did.rsplit("#", 1)[0]})
        print("%3d/%d  %s" % (i, len(muestra), p[:88]), flush=True)

    json.dump(banco, open(a.out, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("banco generado:", len(banco), "->", a.out)


if __name__ == "__main__":
    main()
