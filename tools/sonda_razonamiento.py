"""Sonda: ¿acepta el proveedor apagar o rebajar el RAZONAMIENTO en la llamada?

La reescritura de consulta (`lumen-ds-memory-plus`) es una llamada a deepseek-flash que
tarda 2,5-3,3 s porque el modelo razona. Aquí se prueba, con la MISMA pregunta y a pelo
contra api.deepseek.com, si algún parámetro lo apaga o lo acorta.

NO imprime la llave (la coge de ^CONFIG vía MCP, como el resto de tools).

    python tools/sonda_razonamiento.py
"""
import json
import sys
import time
import urllib.error
import urllib.request

from deepseek_cli import llave_deepseek

URL = "https://api.deepseek.com/chat/completions"

PROMPT = (
    "Reescribe esta pregunta tecnica usando el VOCABULARIO que apareceria en la "
    "documentacion del proyecto: nombres de funciones, estructuras, campos y verbos "
    "tecnicos que esten en el codigo. Reglas: (1) NO la respondas; (2) NO uses "
    "angulos, barras ni listas de alternativas: elige UN termino por concepto; "
    "(3) maximo 12 palabras; (4) devuelve SOLO la pregunta reescrita, en una linea.\n\n"
    "Pregunta: ¿Que es el digest recalculable?"
)


def probar(nombre, extra=None, model="deepseek-flash", n=2):
    llave = llave_deepseek()
    print(f"== {nombre}")
    for _ in range(n):
        cuerpo = {"model": model, "max_tokens": 800, "temperature": 0.0,
                  "messages": [{"role": "user", "content": PROMPT}]}
        if extra:
            cuerpo.update(extra)
        req = urllib.request.Request(
            URL, data=json.dumps(cuerpo).encode(), method="POST",
            headers={"Content-Type": "application/json",
                     "Authorization": "Bearer " + llave,
                     "User-Agent": "Mozilla/5.0 Chrome/120"})
        t0 = time.time()
        try:
            with urllib.request.urlopen(req, timeout=120) as r:
                d = json.loads(r.read().decode())
            ms = int((time.time() - t0) * 1000)
            m = d["choices"][0]["message"]
            txt = (m.get("content") or "").strip().replace("\n", " ")[:70]
            raz = len(m.get("reasoning_content") or "")
            fu = d.get("usage", {}) or {}
            print(f"  OK {ms:6d} ms · razon={raz:5d} · finish={d['choices'][0].get('finish_reason')}"
                  f" · tok={fu.get('completion_tokens')} · «{txt}»")
        except urllib.error.HTTPError as e:
            print(f"  HTTP {e.code} {int((time.time() - t0) * 1000):5d} ms · {e.read().decode()[:150]}")
        except Exception as e:
            print(f"  ERR {int((time.time() - t0) * 1000):5d} ms · {str(e)[:150]}")


if __name__ == "__main__":
    casos = [
        ("baseline (deepseek-flash)", None, "deepseek-flash"),
        ("reasoning_effort=none", {"reasoning_effort": "none"}, "deepseek-flash"),
        ("reasoning_effort=low", {"reasoning_effort": "low"}, "deepseek-flash"),
        ("thinking.type=disabled", {"thinking": {"type": "disabled"}}, "deepseek-flash"),
        ("enable_thinking=false", {"enable_thinking": False}, "deepseek-flash"),
        ("reasoning.effort=none", {"reasoning": {"effort": "none"}}, "deepseek-flash"),
        ("chat_template_kwargs.enable_thinking=false",
         {"chat_template_kwargs": {"enable_thinking": False}}, "deepseek-flash"),
        ("model=deepseek-chat", None, "deepseek-chat"),
        ("model=deepseek-chat + reasoning_effort=none",
         {"reasoning_effort": "none"}, "deepseek-chat"),
    ]
    solo = sys.argv[1:] if len(sys.argv) > 1 else None
    for nombre, extra, model in casos:
        if solo and not any(s in nombre for s in solo):
            continue
        probar(nombre, extra, model)
