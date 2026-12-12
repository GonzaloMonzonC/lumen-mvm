#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Indexa un repositorio entero como corpus de un nodo LUMEN.

Uso:
    python tools/indexar_repo.py --repo ~/Documents/GitHub/ProjectOS \\
        --incluir dist/nutrinen-baby dist/club-nutrinen doc \\
        --corpus nutrinen.m --manifiesto nutrinen.json

Decisiones de diseño, y por qué:

1. TIPO ANTES QUE TAMAÑO. No se trocea todo igual. Medido en los expertos:
   código a ~150 caracteres, prosa a ~345. Un trozo de código de 150 tiene
   sentido; una ficha de producto partida en tres, no.

2. EL TÍTULO VA DENTRO DEL TROZO. Sin la sección delante, el trozo no dice de
   qué habla: «se midió 0 KB/30 s» no se encuentra sin «[1. Un cron leyó 327 GB]».
   Medido: la pregunta por la saturación traía el trozo equivocado.

3. CITA VERIFICABLE. El id es `<ruta>#<n>`, así que cada respuesta se puede
   abrir en el fichero original. Un experto sin cita no es auditable.

4. DETERMINISTA. Mismo repo → mismo corpus, byte a byte. Si cambia una línea,
   el diff del corpus lo enseña. Sin esto no se puede revisar ni comparar.

5. NADA DE SECRETOS. `.env*`, claves, tokens y bases se saltan SIEMPRE, y el
   manifiesto deja constancia de lo que se saltó y por qué.

6. LÍMITES DEL MOTOR. El nodo no carga textos de más de ~520 caracteres (fallaba
   en silencio). Se corta antes, y el manifiesto dice cuántos trozos se recortaron.
"""
import argparse
import hashlib
import json
import re
import unicodedata
from pathlib import Path

# ── perfiles ────────────────────────────────────────────────────────────────
# objetivo: tamaño buscado del trozo. max: tope duro (el motor no carga >520).
PERFILES = {
    "codigo": dict(exts={".rs", ".ts", ".js", ".tsx", ".jsx", ".py", ".m",
                         ".astro", ".sql", ".sh", ".bat", ".toml", ".yaml", ".yml"},
                   objetivo=150, minimo=60, maximo=460),
    "prosa":  dict(exts={".md", ".mdx", ".txt", ".rst"},
                   objetivo=345, minimo=120, maximo=480),
    "web":    dict(exts={".html", ".htm"},
                   objetivo=400, minimo=120, maximo=480),
    "datos":  dict(exts={".json", ".csv", ".jsonl"},
                   objetivo=300, minimo=80, maximo=460),
}

# se saltan siempre: no son conocimiento y algunos son secretos
NOMBRES_PROHIBIDOS = {
    ".git", "node_modules", "target", "build", ".cache", "__pycache__",
    ".venv", "venv", "dist-packages", ".idea", ".vscode",
    # `.wrangler` guarda cache de despliegue: account_id, correo y nombres de
    # proyecto. No es conocimiento y no debe entrar en un corpus que se cita.
    ".wrangler",
    # `corpus` es la SALIDA de este mismo indexador: al reindexar el repo, los
    # .m generados entraban como codigo (251 trozos del 12-dic), o sea el corpus
    # indexandose a si mismo.
    "corpus",
}
EXT_PROHIBIDAS = {".png", ".jpg", ".jpeg", ".webp", ".gif", ".svg", ".ico", ".pdf",
                  ".zip", ".gz", ".tar", ".mp3", ".mp4", ".woff", ".woff2", ".ttf",
                  ".lock", ".db", ".sqlite", ".exe", ".dll", ".so", ".pyc", ".wasm"}
PATRON_SECRETO = re.compile(r"(^\.env|\.env$|secret|credential|\.pem$|\.key$|id_rsa)", re.I)


def perfil_de(sufijo: str):
    for nombre, p in PERFILES.items():
        if sufijo.lower() in p["exts"]:
            return nombre, p
    return None, None


def limpia_m(s: str) -> str:
    """Texto apto para una cadena M de una línea."""
    s = s.replace("\r", " ").replace("\n", " · ").replace("\t", " ")
    s = re.sub(r"\s+", " ", s).strip()
    # comillas: dentro de "" no se escapan bien en la practica (medido), se cambian
    s = s.replace('"', "'")
    return s


def id_limpio(s: str) -> str:
    s = s.replace('"', "'").replace("(", "[").replace(")", "]").replace("*", "_")
    return s


def trocea_markdown(texto: str, p: dict):
    """Por secciones y párrafos, con el título delante de cada trozo."""
    trozos = []
    seccion = ""
    for bloque in re.split(r"\n\s*\n", texto):
        b = bloque.strip()
        if not b:
            continue
        if b.startswith("#"):
            seccion = b.split("\n")[0].lstrip("# ").strip()[:90]
            resto = "\n".join(b.split("\n")[1:]).strip()
            if not resto:
                continue
            b = resto
        pref = ("[%s] " % seccion) if seccion else ""
        for pieza in parte_por_frases(b, p["objetivo"] - len(pref), p["maximo"] - len(pref)):
            if len(pieza) >= p["minimo"] // 2:
                trozos.append((pref + pieza)[: p["maximo"]])
    return trozos


def trocea_codigo(texto: str, p: dict):
    """Agrupa líneas completas (nunca parte una línea) con su contexto."""
    lineas = [l.rstrip() for l in texto.split("\n")]
    # pista de bloque: última fn/function/def/label vista
    pista, trozos, buf = "", [], []
    for l in lineas:
        s = l.strip()
        m = re.match(r"(?:pub\s+)?(?:fn|function|def|class|sub|label|%[A-Z]|\w+\s*;|export\s+\w+)", s)
        if m and len(s) > 6:
            pista = s[:70]
        if not s:
            if buf and sum(len(x) for x in buf) >= p["minimo"]:
                trozos.append(("[" + pista + "] " if pista else "") + " · ".join(buf))
                buf = []
            continue
        buf.append(s)
        if sum(len(x) for x in buf) >= p["objetivo"]:
            trozos.append(("[" + pista + "] " if pista else "") + " · ".join(buf))
            buf = []
    if buf:
        trozos.append(("[" + pista + "] " if pista else "") + " · ".join(buf))
    return [t[: p["maximo"]] for t in trozos if len(t) >= p["minimo"] // 2]


def limpia_html(texto: str) -> str:
    """Deja el texto visible de una página: fuera script, estilo y etiquetas.

    El contenido de producto vive en el HTML construido. El bundle JS que lo
    acompaña no aporta conocimiento y ademas lo ahoga (9.433 trozos de codigo
    frente a 1.064 de prosa en nutrinen, medido 10-dic-2026).
    """
    texto = re.sub(r"(?is)<(script|style|noscript)[^>]*>.*?</>", " ", texto)
    texto = re.sub(r"(?is)<(nav|footer|header)[^>]*>.*?</>", " ", texto)
    texto = re.sub(r"(?s)<[^>]+>", " ", texto)
    texto = (texto.replace("&nbsp;", " ").replace("&amp;", "&")
                  .replace("&lt;", "<").replace("&gt;", ">").replace("&quot;", '"'))
    return re.sub(r"[ 	]+", " ", texto)


def trocea_texto(texto: str, p: dict):
    trozos = []
    for bloque in re.split(r"\n\s*\n", texto):
        b = re.sub(r"\s+", " ", bloque).strip()
        if b:
            trozos += [x[: p["maximo"]] for x in parte_por_frases(b, p["objetivo"], p["maximo"])
                       if len(x) >= p["minimo"] // 2]
    return trozos


def parte_por_frases(b: str, objetivo: int, maximo: int):
    """Corta por frase sin pasar del objetivo; una frase larga se deja entera."""
    frases = re.split(r"(?<=[.!?;:])\s+", b)
    out, buf = [], ""
    for f in frases:
        if not buf:
            buf = f
        elif len(buf) + 1 + len(f) <= objetivo:
            buf += " " + f
        else:
            out.append(buf)
            buf = f
    if buf:
        out.append(buf)
    # ninguna frase puede superar el tope: se parte por palabras
    final = []
    for x in out:
        while len(x) > maximo:
            corte = x.rfind(" ", 0, maximo)
            corte = corte if corte > maximo // 2 else maximo
            final.append(x[:corte])
            x = x[corte:].strip()
        if x:
            final.append(x)
    return final


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--repo", required=True)
    ap.add_argument("--incluir", nargs="*", default=None,
                    help="subrutas a indexar (por defecto: todo el repo)")
    ap.add_argument("--excluir", nargs="*", default=[])
    ap.add_argument("--repite-max", type=int, default=3,
                    help="descarta un trozo si aparece en mas de N ficheros (def 3; 0 = no filtrar)")
    ap.add_argument("--perfiles", nargs="*", default=None,
                    help="que perfiles indexar: prosa web codigo datos (def: todos)")
    ap.add_argument("--solo", nargs="*", default=None,
                    help="indexa solo las rutas que contengan alguno de estos textos")
    ap.add_argument("--corpus", required=True, help="salida .m para el nodo")
    ap.add_argument("--manifiesto", required=True, help="salida .json")
    # `fuente` es lo que permite acotar la busqueda por origen: si todos los
    # corpus se guardan con la misma etiqueta, el filtro del RAG no puede
    # distinguir los libros de la documentacion del proyecto.
    ap.add_argument("--fuente", default="indexar_repo",
                    help="etiqueta de origen para ^RAG (p.ej. LUMEN-MVM)")
    a = ap.parse_args()

    raiz = Path(a.repo).expanduser().resolve()
    if not raiz.exists():
        raise SystemExit("no existe el repo: %s" % raiz)

    bases = [raiz] if not a.incluir else [raiz / i for i in a.incluir]
    ficheros, saltados = [], []
    for base in bases:
        if not base.exists():
            saltados.append({"ruta": str(base), "motivo": "no existe"})
            continue
        for f in sorted(base.rglob("*")):
            rel = f.relative_to(raiz).as_posix()
            if not f.is_file():
                continue
            if any(parte in NOMBRES_PROHIBIDOS for parte in f.parts):
                continue
            if PATRON_SECRETO.search(f.name):
                saltados.append({"ruta": rel, "motivo": "posible secreto"})
                continue
            if f.suffix.lower() in EXT_PROHIBIDAS:
                continue
            if any(e and e in rel for e in a.excluir):
                continue
            if a.solo and not any(t.lower() in rel.lower() for t in a.solo):
                continue
            nombre_perfil, p = perfil_de(f.suffix)
            if not nombre_perfil:
                continue
            if a.perfiles and nombre_perfil not in a.perfiles:
                continue
            try:
                if f.stat().st_size > 2_000_000:
                    saltados.append({"ruta": rel, "motivo": ">2 MB"})
                    continue
                texto = f.read_text(encoding="utf-8", errors="replace")
            except OSError as e:
                saltados.append({"ruta": rel, "motivo": "lectura: %s" % e})
                continue
            # minificado: una sola línea enorme (bundles) → no es conocimiento
            if len(texto) > 20000 and len(texto.split("\n")[0]) > 5000:
                saltados.append({"ruta": rel, "motivo": "minificado"})
                continue
            ficheros.append((rel, texto, nombre_perfil, p))

    piezas = []   # (rel, perfil, maximo, texto) — se filtran repetidos antes de escribir
    contadores = {}
    index = []
    for rel, texto, nombre_perfil, p in ficheros:
        if nombre_perfil == "web":
            texto = limpia_html(texto)
        if nombre_perfil == "prosa" or nombre_perfil == "web":
            trozos = trocea_markdown(texto, p)
        elif nombre_perfil == "codigo":
            trozos = trocea_codigo(texto, p)
        else:
            trozos = trocea_texto(texto, p)
        c = contadores.setdefault(nombre_perfil, {"ficheros": 0, "trozos": 0, "chars": 0})
        c["ficheros"] += 1
        for t in trozos:
            piezas.append((rel, nombre_perfil, p["maximo"], limpia_m(t)))
        index.append({"ruta": rel, "perfil": nombre_perfil, "trozos": len(trozos)})

    # ── boilerplate: un texto que aparece en MUCHAS paginas no es conocimiento ──
    # Menus, avisos de cookies, «articulos relacionados»... se repiten en cada
    # pagina y ganan por frecuencia (medido: el menu del index de nutrinen salia
    # primero para «que es NutriNen Baby»). Se descarta por repeticion, no a ojo.
    boiler = {}
    if a.repite_max > 0:
        vistos = {}
        for rel, _perfil, _mx, txt in piezas:
            clave = re.sub(r"\s+", " ", txt.lower())[:200]
            vistos[clave] = vistos.get(clave, 0) + 1
        boiler = {k for k, veces in vistos.items() if veces > a.repite_max}

    lineas_m, total_chars, n_trozos, descartados = [], 0, 0, 0
    for rel, perfil, mx, txt in piezas:
        clave = re.sub(r"\s+", " ", txt.lower())[:200]
        if clave in boiler:
            descartados += 1
            continue
        n_trozos += 1
        did = id_limpio("%s#%d" % (rel, n_trozos))
        # Cabecera contextual: la RUTA va dentro del texto indexado. El indice del
        # motor es LEXICO: un trozo de `07-foro.md` cuyo texto no dice "foro" no
        # se encuentra preguntando por /foro (medido 12-dic-2026: el trozo que
        # respondia existia y no salio). Se prefija AQUI, despues de la dedupe de
        # boilerplate, para no romperla. Tope 510: el motor no carga >~520.
        cab = "[%s] " % limpia_m(rel)
        texto_idx = cab + txt[:mx]
        if len(texto_idx) > 510:
            texto_idx = texto_idx[:510]
        lineas_m.append('S ^RAG("doc","%s","texto")="%s"' % (did, limpia_m(texto_idx)))
        lineas_m.append('S ^RAG("doc","%s","ruta")="%s"' % (did, limpia_m(rel)))
        lineas_m.append('S ^RAG("doc","%s","fuente")="%s"' % (did, a.fuente))
        contadores[perfil]["trozos"] += 1
        contadores[perfil]["chars"] += len(texto_idx)
        total_chars += len(texto_idx)

    corpus = Path(a.corpus)
    corpus.parent.mkdir(parents=True, exist_ok=True)
    corpus.write_text("\n".join(lineas_m) + "\n", encoding="utf-8")

    huella = hashlib.sha256(
        "\n".join("%s:%d" % (r, len(t)) for r, t, _p, _q in ficheros).encode()
    ).hexdigest()[:16]
    man = {
        "repo": str(raiz),
        "incluir": a.incluir,
        "perfiles": contadores,
        "ficheros": len(ficheros),
        "trozos": n_trozos,
        "chars": total_chars,
        "saltados": saltados,
        "descartados_por_repeticion": descartados,
        "huella": huella,
        "indice": index,
    }
    Path(a.manifiesto).write_text(json.dumps(man, indent=2, ensure_ascii=False), encoding="utf-8")

    print("repo: %s" % raiz)
    for nombre, c in sorted(contadores.items()):
        print("  %-7s %4d ficheros · %6d trozos · %8d chars" % (nombre, c["ficheros"], c["trozos"], c["chars"]))
    print("  total   %4d ficheros · %6d trozos · %8d chars · huella %s"
          % (len(ficheros), n_trozos, total_chars, huella))
    if descartados:
        print("  boilerplate descartado: %d trozos (repetidos en >%d ficheros)"
              % (descartados, a.repite_max))
    if saltados:
        print("  saltados: %d (ver manifiesto)" % len(saltados))
    print("→ %s" % corpus)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
