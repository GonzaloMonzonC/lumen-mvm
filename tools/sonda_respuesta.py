"""¿Aporta apagar el razonamiento en la RESPUESTA (no solo en la reescritura)?

Sonda con un prompt del estilo real de voz.m (formato + reglas + TROZOS + TONO + pregunta),
3 pasadas con el comportamiento actual y 3 con reasoning_effort:"none".
Mide ms, razonamiento (chars), largo y finish; imprime la respuesta para juzgarla a ojo.

    python tools/sonda_respuesta.py
"""
import json
import time
import urllib.error
import urllib.request

from deepseek_cli import llave_deepseek

URL = "https://api.deepseek.com/chat/completions"

FORMATO = ("Responde en espanol en 3 a 6 frases, en prosa seguida y sin titulos ni etiquetas "
           "(nada de 'Que es:' ni 'Como funciona:')")

P = (
    FORMATO + ". Usa los TROZOS y di con ellos que es, como funciona y para que sirve, con las "
    "cifras que aparezcan. CONTESTA con lo que digan los TROZOS aunque sea parcial: si "
    "mencionan el tema, responde con eso. No inventes cifras, datos ni nombres de LUMEN, y "
    "no confundas LUMEN con el microframework de PHP: LUMEN aqui es el motor cognitivo con "
    "PDB, M-Light y MVM. Cuando cites LITERALMENTE una frase de los TROZOS o del FOCO, "
    "ponla entre comillas angulares «» (asi se lee con otra voz y se distingue lo citado "
    "de lo tuyo).\n"
    "Empieza SIEMPRE con una linea con exactamente este formato: TONO: neutral (o "
    "entusiasta, o serio, o duda). Despues, la respuesta.\n"
    "TROZOS DEL RESTO DE LA DOCUMENTACION:\n"
    "— [protocol/digest-recalculable#0] El digest recalculable es la «Segunda pieza del "
    "diseño de reconvergencia», fechada el 2026-11-26, con código en lumen-nodo/src/digest.rs, "
    "y su propósito es «detectar que dos réplicas materializaron distinto». Existe porque "
    "«aunque la función de convergencia sea pura, el código que la aplica puede tener un bug», "
    "de modo que «Un aplicador malo produce divergencia permanente y silenciosa»; de ahí la "
    "frase de Smith, «Poder recalcular desde cero y comparar digest entre réplicas. Si no "
    "puedes recalcular, no tienes CRDT, tienes gossip con esperanza». El diseño lo llama «la "
    "obligación que no se puede saltar» y fija tres pasos: «1. Recalcular el estado desde los "
    "hechos, desde cero», «2. Publicar el digest del resultado» y «3. Otro nodo compara: si "
    "difieren, hay un bug del aplicador», con el criterio de que «Es detectar, no prevenir».\n"
    "PREGUNTA:\n¿Qué es el digest recalculable?"
)


def una(llave, extra=None):
    cuerpo = {"model": "deepseek-flash", "max_tokens": 800, "temperature": 0.2,
              "messages": [{"role": "user", "content": P}]}
    if extra:
        cuerpo.update(extra)
    req = urllib.request.Request(URL, data=json.dumps(cuerpo).encode(), method="POST",
                                 headers={"Content-Type": "application/json",
                                          "Authorization": "Bearer " + llave,
                                          "User-Agent": "Mozilla/5.0 Chrome/120"})
    t0 = time.time()
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            d = json.loads(r.read().decode())
    except urllib.error.HTTPError as e:
        return {"ms": int((time.time() - t0) * 1000), "err": "HTTP %s %s" % (e.code, e.read().decode()[:120])}
    ms = int((time.time() - t0) * 1000)
    m = d["choices"][0]["message"]
    return {"ms": ms, "razon": len(m.get("reasoning_content") or ""),
            "finish": d["choices"][0].get("finish_reason"),
            "tok": (d.get("usage") or {}).get("completion_tokens"),
            "txt": (m.get("content") or "").strip()}


if __name__ == "__main__":
    llave = llave_deepseek()
    for nombre, extra in (("CON razonamiento (actual)", None),
                          ("reasoning_effort=none", {"reasoning_effort": "none"})):
        print("==", nombre)
        for i in range(3):
            r = una(llave, extra)
            if "err" in r:
                print("  ERR", r)
                continue
            print("  %5d ms · razon=%4d · finish=%s · tok=%s · len=%d" %
                  (r["ms"], r["razon"], r["finish"], r["tok"], len(r["txt"])))
            if i == 0:
                print("     " + r["txt"].replace("\n", " ")[:300])
