#!/usr/bin/env python3
"""Mide la recuperación del RAG de un nodo con DOS bancos.

  banco conceptual: preguntas en lenguaje natural sobre conceptos del proyecto.
  banco de identificacion: preguntas sobre identificadores concretos (funciones,
  claves de config, ficheros) que aparecen en muy pocos documentos.

La verdad no se escribe a mano: para cada pregunta se calcula, LEYENDO EL CORPUS,
que documentos contienen su termino clave. Un acierto es que la respuesta cite
alguno de esos documentos. Asi el banco no puede mentir a favor del nodo.

Uso:
  URL=http://host:8142/v1/chat/completions TOKEN=... \
  python tools/banco_rag.py --corpus corpus/lumen-mvm.m --corpus corpus/lumen-protocol.m \
      --conceptual target/banco_conceptual.json --ident 22 --out target/banco_resultado.json
"""
import argparse
import json
import os
import re
import sys
import time
import urllib.request

CITA = re.compile(r"\[([^\[\]]+?)#\d+\]")


def carga_corpus(rutas):
    """Devuelve {doc_id: texto} leyendo los .m del indexador."""
    docs = {}
    pat = re.compile(r'S \^RAG\("doc","([^"]+)","texto"\)="(.*)"\s*$')
    for r in rutas:
        with open(r, encoding="utf-8", errors="replace") as f:
            for linea in f:
                m = pat.match(linea.rstrip("\n"))
                if m:
                    docs[m.group(1)] = m.group(2)
    return docs


def ruta_de(doc_id):
    return doc_id.rsplit("#", 1)[0]


def verdad(docs, clave):
    """Rutas de los documentos que contienen el termino clave."""
    k = clave.lower()
    return {ruta_de(d) for d, t in docs.items() if k in t.lower()}


def pregunta(url, token, texto, timeout=120):
    cuerpo = json.dumps({
        "model": "lumen-memory",
        "memory": True,
        "messages": [{"role": "user", "content": texto}],
        "max_tokens": 400,
    }).encode()
    req = urllib.request.Request(url, data=cuerpo, method="POST", headers={
        "Content-Type": "application/json",
        "Authorization": "Bearer " + token,
    })
    t0 = time.time()
    with urllib.request.urlopen(req, timeout=timeout) as r:
        d = json.loads(r.read().decode())
    ms = int((time.time() - t0) * 1000)
    if "choices" not in d:
        return "", ms, str(d)[:120]
    return d["choices"][0]["message"]["content"], ms, ""


def banco_ident(docs, n):
    """Identificadores raros (pocos documentos) para el banco de identificacion."""
    if n <= 0:
        return []
    cand = {}
    patron = re.compile(r"\b([a-z][a-z0-9_]{6,}(?::[a-z0-9_]+)?)\b")
    for d, t in docs.items():
        for tok in set(patron.findall(t.lower())):
            if "http" in tok or tok.isdigit():
                continue
            cand.setdefault(tok, set()).add(ruta_de(d))
    # raros: en 1 o 2 documentos, y de longitud util
    raros = sorted([(t, r) for t, r in cand.items() if 1 <= len(r) <= 2],
                   key=lambda x: (-len(x[0]), x[0]))
    out, vistos = [], set()
    for tok, rutas in raros:
        if tok in vistos:
            continue
        vistos.add(tok)
        out.append({"tipo": "ident", "pregunta": "Donde aparece %s en el proyecto? Cita el documento." % tok,
                    "clave": tok})
        if len(out) >= n:
            break
    return out


def corre(url, token, banco, docs):
    res = []
    for p in banco:
        vd = verdad(docs, p["clave"])
        texto, ms, err = pregunta(url, token, p["pregunta"])
        citas = {c.split("#")[0] if "#" in c else c for c in CITA.findall(texto)}
        # las citas pueden venir como "ruta#1147" dentro del corchete
        citas = {c.rsplit("#", 1)[0] for c in citas}
        acierto = bool(citas & vd) if vd else None
        res.append({
            "pregunta": p["pregunta"], "clave": p["clave"], "tipo": p["tipo"],
            "esperado": sorted(vd)[:4], "citas": sorted(citas)[:4],
            "acierto": acierto, "abstuvo": "NO_CONSTA" in texto, "ms": ms, "error": err,
        })
        print(("[OK]  " if acierto else ("[N/C] " if acierto is None else "[FALLO]"))
              + " " + p["pregunta"][:70] + " · " + str(ms) + " ms", flush=True)
    return res


def resume(res, etiqueta):
    con_verdad = [r for r in res if r["acierto"] is not None]
    sin_verdad = [r for r in res if r["acierto"] is None]
    ok = sum(1 for r in con_verdad if r["acierto"])
    abst = sum(1 for r in con_verdad if r["abstuvo"])
    ms = sorted(r["ms"] for r in con_verdad) or [0]
    print("\n== %s ==  preguntas=%d con_verdad=%d aciertos=%d (%.0f%%) abstenciones=%d mediana=%d ms"
          % (etiqueta, len(res), len(con_verdad), ok,
             100.0 * ok / max(1, len(con_verdad)), abst, ms[len(ms) // 2]))
    # Banco de CONTROL: preguntas cuya respuesta NO esta en el corpus. Lo que se
    # mide aqui no es el acierto, es la ABSTENCION: si baja el umbral y deja de
    # abstenerse, el umbral esta comprando aciertos con invenciones.
    if sin_verdad:
        ab = sum(1 for r in sin_verdad if r["abstuvo"])
        print("   CONTROL: %d preguntas fuera del corpus, se abstiene en %d (%.0f%%)"
              % (len(sin_verdad), ab, 100.0 * ab / len(sin_verdad)))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--corpus", action="append", required=True)
    ap.add_argument("--conceptual", required=True)
    ap.add_argument("--ident", type=int, default=22)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()

    url = os.environ.get("URL", "")
    token = os.environ.get("TOKEN", "")
    if not url or not token:
        raise SystemExit("faltan URL y TOKEN en el entorno")

    docs = carga_corpus(a.corpus)
    print("corpus: %d trozos, %d documentos" % (len(docs), len({ruta_de(d) for d in docs})))

    conc = json.load(open(a.conceptual, encoding="utf-8"))
    for p in conc:
        p["tipo"] = "conceptual"
    ident = banco_ident(docs, a.ident)

    res_c = corre(url, token, conc, docs)
    res_i = corre(url, token, ident, docs)
    resume(res_c, "conceptual")
    resume(res_i, "identificacion")

    json.dump({"conceptual": res_c, "ident": res_i}, open(a.out, "w", encoding="utf-8"),
              ensure_ascii=False, indent=1)
    print("detalle:", a.out)


if __name__ == "__main__":
    main()
