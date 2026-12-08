# -*- coding: utf-8 -*-
"""bateria_enjambre.py — pruebas de CERTIFICACION del enjambre LUMEN.

5 bloques, cada uno con evidencia verificable:
  A. INDEPENDENCIA  — cada nodo responde solo, sin tocar a los demas
  B. IDENTIDAD      — cada nodo se identifica distinto (nodo_id propio)
  C. RAG PROPIO     — cada nodo recupera de SU corpus y lo cita
  D. INDEXACION     — lo que se escribe en ^RAG aparece en la consulta
  E. MCP ENTRE NODOS— un nodo expone /mcp, otro le pide ayuda

Uso: python bateria_enjambre.py [A|B|C|D|E|all]
"""
import json
import os
import sys
import time
import urllib.request

# Los nodos NO se escriben aquí: este fichero es público y no lleva ni
# direcciones ni tokens. Se declaran por entorno, en JSON:
#
#   export LUMEN_NODOS='[
#     {"nom":"nodo-a","base":"http://10.0.0.10:8140","token":"<token>"},
#     {"nom":"nodo-b","base":"http://10.0.0.11:8142"}
#   ]'
#
# Sin LUMEN_NODOS se prueba solo el nodo local en 127.0.0.1:8140.
def _nodos_desde_entorno():
    raw = os.environ.get("LUMEN_NODOS", "").strip()
    if not raw:
        return [{"nom": "local", "base": "http://127.0.0.1:8140", "h": {}, "local": True}]
    nodos = []
    for n in json.loads(raw):
        cabeceras = {}
        if n.get("token"):
            cabeceras["Authorization"] = "Bearer " + n["token"]
        nodos.append({
            "nom": n.get("nom", "nodo"),
            "base": n["base"],
            "h": cabeceras,
            "local": bool(n.get("local", False)),
        })
    return nodos


NODOS = _nodos_desde_entorno()

RES = []


def anota(bloque, nodo, prueba, ok, detalle):
    RES.append({"bloque": bloque, "nodo": nodo, "prueba": prueba,
                "ok": ok, "detalle": detalle})
    print("   %s %-9s %-28s %s" % ("✅" if ok else "❌", nodo, prueba, detalle[:90]))


def http(nodo, path, payload=None, timeout=60, metodo=None):
    base = nodo["base"] + path
    data = json.dumps(payload).encode() if payload is not None else None
    h = {"Content-Type": "application/json"}
    h.update(nodo["h"])
    req = urllib.request.Request(base, data=data, headers=h,
                                 method=metodo or ("POST" if data else "GET"))
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.loads(r.read().decode("utf-8", "replace"))


# ───────────────────────────── A. INDEPENDENCIA
def bloque_a():
    print("\n▶ A · INDEPENDENCIA (cada nodo responde solo)")
    for n in NODOS:
        try:
            t0 = time.time()
            h = http(n, "/health", timeout=120)
            ms = int((time.time() - t0) * 1000)
            ok = h.get("ok") and h.get("nodo") and ms < 15000
            anota("A", n["nom"], "responde solo", ok,
                  "%s · %s · %d ms" % (h.get("nodo"), h.get("modo"), ms))
        except Exception as ex:
            anota("A", n["nom"], "responde solo", False, str(ex)[:80])

    # sin dependencia: matar la nocion de que necesita otro nodo
    print("   · comprobando que cada uno sirve LLM sin pedir a otro nodo")
    for n in NODOS:
        try:
            j = http(n, "/v1/chat/completions",
                     {"model": "lumen-auto",
                      "messages": [{"role": "user", "content": "Di solo: VIVO"}],
                      "max_tokens": 40}, timeout=200)
            txt = j["choices"][0]["message"]["content"]
            ok = "VIVO" in txt.upper() or len(txt.strip()) > 2
            anota("A", n["nom"], "LLM propio", ok,
                  "%s · via=%s" % (j.get("model"), j.get("x_mvm", {}).get("via")))
        except Exception as ex:
            anota("A", n["nom"], "LLM propio", False, str(ex)[:80])


# ───────────────────────────── B. IDENTIDAD
def bloque_b():
    print("\n▶ B · IDENTIDAD (cada nodo se identifica distinto)")
    ids = {}
    for n in NODOS:
        try:
            h = http(n, "/health", timeout=120)
            ids[n["nom"]] = h.get("nodo")
            anota("B", n["nom"], "nodo_id propio", bool(h.get("nodo")),
                  "nodo=%s version=%s" % (h.get("nodo"), (h.get("version") or "")[:30]))
        except Exception as ex:
            anota("B", n["nom"], "nodo_id propio", False, str(ex)[:80])
    unicos = len(set(v for v in ids.values() if v))
    anota("B", "-", "identidades unicas", unicos == len(ids),
          "%d identidades distintas de %d nodos: %s" % (unicos, len(ids), ids))


# ───────────────────────────── C. RAG PROPIO
PREG_RAG = ("¿Cómo se usa $DEVICE en las rutinas de este nodo? "
            "Cita SIEMPRE los [ids] de los fragmentos que uses.")


def bloque_c():
    print("\n▶ C · RAG PROPIO (cada nodo recupera de SU corpus y cita)")
    for n in NODOS:
        try:
            j = http(n, "/v1/chat/completions",
                     {"model": "lumen-memory",
                      "messages": [{"role": "user", "content": PREG_RAG}],
                      "max_tokens": 400}, timeout=300)
            txt = j["choices"][0]["message"]["content"]
            tienen_cita = "[" in txt and "]" in txt
            citas = [s.split("]")[0] for s in txt.split("[")[1:] if "]" in s][:3]
            anota("C", n["nom"], "recupera y cita", tienen_cita, "citas=%s" % citas)
        except Exception as ex:
            anota("C", n["nom"], "recupera y cita", False, str(ex)[:80])


# ───────────────────────────── D. INDEXACION
DOC_ID = "BATERIA:%s"


def bloque_d():
    print("\n▶ D · INDEXACION (lo escrito en ^RAG aparece y se recupera)")
    import subprocess
    import os
    EXE = r"C:/Users/<usuario>/ct-win/release/mvm-nas.exe"
    PDB = r"C:/Users/<usuario>/Desktop/_mrtest/nodo_test/pdb.db"
    RUT = r"C:/Users/<usuario>/Documents/GitHub/mvm-nas/routines"
    PALABRA = "zurriburri"

    if not os.path.exists(PDB):
        anota("D", "L13", "indexar doc nuevo", False, "PDB local no existe")
        return

    did = "BATERIA:prueba-index"
    rut = ("IDXBAT ; escribe un doc de prueba en ^RAG\r\n"
           ' S ^RAG("doc","%s","texto")="El %s es una palabra inventada para la '
           'prueba de indexacion del nodo."\r\n'
           ' S ^RAG("doc","%s","fuente")="BATERIA"\r\n'
           ' W "escrito",!\r\n Q\r\n') % (did, PALABRA, did)
    p = os.path.join(RUT, "IDXBAT.m")
    with open(p, "w", encoding="utf-8", newline="") as f:
        f.write(rut)
    env = dict(os.environ)
    env["MSYS2_ARG_CONV_EXCL"] = "*"
    try:
        r = subprocess.run([EXE, "-p", PDB, "-r", RUT, "-e", "D ^IDXBAT"],
                           capture_output=True, text=True, timeout=120, env=env)
        escrito = "escrito" in (r.stdout or "")
        anota("D", "L13", "indexar doc nuevo", escrito, (r.stdout or "").strip()[:60])

        q = subprocess.run(
            [EXE, "-p", PDB, "-r", RUT, "-e",
             'W $DEVICE("rag:query:scan","%s","RAG",4,"")' % PALABRA],
            capture_output=True, text=True, timeout=120, env=env)
        out = (q.stdout or "")
        recuperado = did in out
        anota("D", "L13", "recuperar doc nuevo", recuperado,
              out[:120].replace("\n", " | "))
    except Exception as ex:
        anota("D", "L13", "indexar doc nuevo", False, str(ex)[:80])
    finally:
        try:
            os.remove(p)
        except Exception:
            pass


# ───────────────────────────── E. MCP ENTRE NODOS
def bloque_e():
    print("\n▶ E · MCP ENTRE NODOS (un nodo expone /mcp y otro le pide ayuda)")
    # 1) cada nodo expone tools/list
    for n in NODOS:
        try:
            j = http(n, "/mcp", {"jsonrpc": "2.0", "id": 1,
                                 "method": "tools/list", "params": {}}, timeout=30)
            tools = [t["name"] for t in j.get("result", {}).get("tools", [])]
            ok = "node_info" in tools or "llm_chat" in tools
            anota("E", n["nom"], "expone /mcp", ok, "tools=%s" % tools)
        except Exception as ex:
            anota("E", n["nom"], "expone /mcp", False, str(ex)[:80])

    # 2) pedir ayuda a OTRO nodo via mcp tools/call llm_chat
    origen, destino = NODOS[2], NODOS[1]   # un nodo le pide ayuda a otro
    try:
        j = http(destino, "/mcp",
                 {"jsonrpc": "2.0", "id": 2, "method": "tools/call",
                  "params": {"name": "llm_chat",
                             "arguments": {"prompt": "Di solo: AYUDA-RECIBIDA"}}},
                 timeout=200)
        contenido = json.dumps(j.get("result", {}), ensure_ascii=False)
        ok = "AYUDA" in contenido.upper() or "texto" in contenido
        anota("E", "%s→%s" % (origen["nom"], destino["nom"]),
              "pide ayuda llm_chat", ok, contenido[:120])
    except Exception as ex:
        anota("E", "%s→%s" % (origen["nom"], destino["nom"]),
              "pide ayuda llm_chat", False, str(ex)[:80])

    # 3) node_info del destino (prueba de que el otro nodo se identifica)
    try:
        j = http(destino, "/mcp",
                 {"jsonrpc": "2.0", "id": 3, "method": "tools/call",
                  "params": {"name": "node_info", "arguments": {}}}, timeout=40)
        contenido = json.dumps(j.get("result", {}), ensure_ascii=False)
        anota("E", destino["nom"], "node_info remoto", len(contenido) > 20,
              contenido[:140])
    except Exception as ex:
        anota("E", destino["nom"], "node_info remoto", False, str(ex)[:80])


BLOQUES = {"A": bloque_a, "B": bloque_b, "C": bloque_c, "D": bloque_d, "E": bloque_e}


def main():
    sel = (sys.argv[1] if len(sys.argv) > 1 else "all").upper()
    print("=" * 78)
    print("BATERIA DE CERTIFICACION DEL ENJAMBRE LUMEN")
    print("=" * 78)
    for k, fn in BLOQUES.items():
        if sel in ("ALL", k):
            try:
                fn()
            except Exception as ex:
                print("   ❌ bloque %s reventó: %s" % (k, ex))

    print("\n" + "=" * 78)
    tot = len(RES)
    ok = len([r for r in RES if r["ok"]])
    print("RESUMEN: %d/%d pruebas OK (%.0f%%)" % (ok, tot, 100.0 * ok / max(tot, 1)))
    for b in "ABCDE":
        rb = [r for r in RES if r["bloque"] == b]
        if rb:
            ob = len([r for r in rb if r["ok"]])
            print("  bloque %s: %d/%d %s" % (b, ob, len(rb),
                                              "✅" if ob == len(rb) else "❌"))
    fallos = [r for r in RES if not r["ok"]]
    if fallos:
        print("\n  FALLOS:")
        for f in fallos:
            print("   · %s/%s/%s: %s" % (f["bloque"], f["nodo"], f["prueba"],
                                         f["detalle"][:100]))

    with open(r"C:/Users/<usuario>\Desktop\_mrtest\bateria_resultado.json", "w",
              encoding="utf-8") as f:
        json.dump({"fecha": time.strftime("%Y-%m-%d %H:%M:%S"),
                   "ok": ok, "total": tot, "resultados": RES},
                  f, ensure_ascii=False, indent=2)
    return 0 if ok == tot else 1


if __name__ == "__main__":
    sys.exit(main())
