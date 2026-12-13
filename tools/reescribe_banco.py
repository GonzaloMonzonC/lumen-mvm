#!/usr/bin/env python3
"""Reescribe preguntas al vocabulario del corpus, con el LLM del nodo.

Hipótesis a medir: el BM25 del nodo no falla por el ranking, sino porque la
pregunta parafraseada no comparte vocabulario con el trozo. Si una reescritura
previa (una llamada al LLM) mete los términos que el índice tiene, el mismo
BM25 debería subir.

Se pide SIN memoria (`memory: false`): con el RAG activo el modelo vería el
contexto recuperado y la medición se contaminaría — estaría copiando del corpus
en vez de traduciendo la pregunta.

Uso:
  URL=.../v1/chat/completions TOKEN=... MODEL=lumen-ds-memory \
  python tools/reescribe_banco.py --banco target/banco20.json --out target/banco20_rw.json
"""
import argparse
import json
import os
import time
import urllib.request

PROMPT = (
    "Reescribe esta pregunta técnica usando el VOCABULARIO que aparecería en la "
    "documentación del proyecto: nombres de funciones, estructuras, campos y verbos "
    "técnicos que estén en el código. Reglas: (1) NO la respondas; (2) NO uses "
    "ángulos, barras ni listas de alternativas: elige UN término por concepto; "
    "(3) máximo 12 palabras; (4) devuelve SOLO la pregunta reescrita, en una línea.\n\n"
    "Pregunta: %s"
)


def llama(url, token, modelo, texto, maxtok=800, intentos=2):
    cuerpo = json.dumps({
        "model": modelo,
        "memory": False,
        "messages": [{"role": "user", "content": texto}],
        "max_tokens": maxtok,
    }).encode()
    req = urllib.request.Request(url, data=cuerpo, method="POST", headers={
        "Content-Type": "application/json",
        "Authorization": "Bearer " + token})
    ultimo = ""
    for _ in range(intentos):
        try:
            with urllib.request.urlopen(req, timeout=180) as r:
                d = json.loads(r.read().decode())
            if "choices" not in d:
                return "", str(d)[:120]
            c = d["choices"][0]["message"]["content"]
            c = c.split("— modelo:")[0].strip().strip('"').strip()
            c = " ".join(c.split())
            return c, ""
        except Exception as e:  # noqa: BLE001
            ultimo = "%s: %s" % (type(e).__name__, str(e)[:80])
    return "", ultimo


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--banco", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--limite", type=int, default=20)
    a = ap.parse_args()

    url = os.environ.get("URL", "")
    token = os.environ.get("TOKEN", "")
    modelo = os.environ.get("MODEL", "lumen-ds-memory")
    if not url or not token:
        raise SystemExit("faltan URL y TOKEN")

    banco = json.load(open(a.banco, encoding="utf-8"))[:a.limite]
    salida_rw, salida_un = [], []
    for i, p in enumerate(banco, 1):
        rw, err = llama(url, token, modelo, PROMPT % p["pregunta"])
        if len(rw) < 15:
            rw = p["pregunta"]          # si falla, se cae a la original (y se anota)
        base = {"doc_origen": p.get("doc_origen", ""), "clave": p.get("clave", "")}
        salida_rw.append(dict(base, tipo="reescrita", pregunta=rw,
                              original=p["pregunta"], error=err))
        # lo que haría el nodo: buscar con la pregunta Y con su traducción
        salida_un.append(dict(base, tipo="union",
                              pregunta=p["pregunta"] + " " + rw,
                              original=p["pregunta"], reescrita=rw, error=err))
        print("%2d/%d %s" % (i, len(banco), rw[:90]), flush=True)
        if err:
            print("    !! %s" % err, flush=True)
        time.sleep(0.3)

    json.dump(salida_rw, open(a.out.replace(".json", "_rw.json"), "w", encoding="utf-8"),
              ensure_ascii=False, indent=1)
    json.dump(salida_un, open(a.out.replace(".json", "_union.json"), "w", encoding="utf-8"),
              ensure_ascii=False, indent=1)
    print("escrito:", a.out.replace(".json", "_rw.json"), "y", a.out.replace(".json", "_union.json"))


if __name__ == "__main__":
    main()
