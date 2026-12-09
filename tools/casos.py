#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Ejecutor de CASOS: corre una rutina M y comprueba resultados esperados.

Es la puerta entre «el nodo propone código» y «el código se promueve». No usa
LLM para verificar: la verdad está en el fichero de casos, escrita a mano.

Qué garantiza:
  · PDB **nueva** por ejecución (el código no toca los datos del nodo: una
    rutina puede hacer `K ^CONFIG`, y en la MVM no hay namespaces que lo impidan;
    la frontera real es otra base en otro proceso);
  · tope de tiempo **fuera del intérprete** (un bucle infinito no se corta solo:
    se mata el proceso);
  · un caso = (global, subíndices, valor esperado) comparado como cadena.

Formato de casos (JSON):

    {
      "rutina": "NODECNT",
      "fixture": "fixture.m",          // opcional: siembra la PDB del sandbox
      "timeout": 20,
      "casos": [
        {"global": "EVO", "subs": ["res"], "esperado": "3"}
      ]
    }

Uso:
    python tools/casos.py --bin <lumen-mvm> --rutina gen/NODECNT.m --casos c.json

Salida: una línea por caso y un resumen. Código de salida 0 si pasan todos.
"""
import argparse
import json
import pathlib
import re
import re
import shutil
import subprocess
import tempfile


def m_str(s: str) -> str:
    """Cadena para el intérprete M: comillas dobles escapadas."""
    return '"%s"' % str(s).replace('"', '""')


def expr_global(global_, subs) -> str:
    """^EVO("res") a partir de la lista de subíndices."""
    if not subs:
        return "^%s" % global_
    args = ",".join(m_str(s) for s in subs)
    return "^%s(%s)" % (global_, args)


def corre(binario, pdb, rutinas, src, timeout, script=None):
    """Ejecuta M en un proceso aparte con tope. Devuelve (ok, salida).

    `script` = fichero .m que se ejecuta tal cual (para sembrar el corpus real);
    si no, se evalúa `src` con -e.
    """
    args = [binario, "-p", str(pdb), "-r", str(rutinas)]
    args += [str(script)] if script else ["-e", src]
    try:
        r = subprocess.run(
            args,
            capture_output=True, text=True, encoding="utf-8", errors="replace",
            timeout=timeout,
        )
        return True, (r.stdout or "") + (r.stderr or "")
    except subprocess.TimeoutExpired:
        return False, "TIEMPO AGOTADO (%ss): el proceso se ha matado" % timeout


def limpia(salida: str) -> str:
    """Quita el ruido de arranque del binario y devuelve el valor.

    El nodo imprime «[3 rutina(s) cargada(s)…]» y «[completed · 0.2 ms]» EN LA
    MISMA LÍNEA que el `W` (medido: la salida era `3[3 rutina(s)…]`), así que no
    vale descartar líneas: hay que quitar los segmentos entre corchetes.
    """
    sin = re.sub(r"\[[^\]]*\]", " ", salida)
    utiles = [l.strip() for l in sin.split("\n") if l.strip()]
    return " ".join(utiles).strip()


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--bin", required=True)
    ap.add_argument("--rutina", required=True, help="fichero .m de la rutina")
    ap.add_argument("--casos", required=True, help="JSON con los casos")
    ap.add_argument("--verboso", action="store_true")
    a = ap.parse_args()

    spec = json.loads(pathlib.Path(a.casos).read_text(encoding="utf-8"))
    rutina = spec["rutina"]
    timeout = int(spec.get("timeout", 20))
    casos = spec.get("casos", [])
    if not casos:
        print("sin casos: un testigo vacio no verifica nada")
        return 2

    trabajo = pathlib.Path(tempfile.mkdtemp(prefix="lumen_caso_"))
    try:
        rdir = trabajo / "r"
        rdir.mkdir()
        src_m = pathlib.Path(a.rutina)
        # se copian la rutina y sus vecinas: el fixture (si lo hay) es otra .m
        # del mismo directorio, y así el sandbox se basta sin rutas externas.
        for f in src_m.parent.glob("*.m"):
            shutil.copy(f, rdir / f.name)

        # PDB del sandbox: limpia, o sembrada con el fixture si lo hay.
        # `carga` acepta un .m de sentencias (el carga.m del corpus real): así el
        # caso se ejecuta sobre datos REALES sin copiar la base — el mapa de LMDB
        # ocupa cientos de MB aunque esté casi vacío, y copiarlo por cada caso no
        # es viable.
        pdb = trabajo / "sandbox.db"
        if spec.get("carga"):
            carga = pathlib.Path(spec["carga"])
            if not carga.exists():
                print("FALLO  carga no existe: %s" % carga)
                return 2
            ok, sal = corre(a.bin, pdb, rdir, None, timeout, script=str(carga))
            if not ok:
                print("FALLO  cargando %s: %s" % (carga.name, sal))
                return 1
            if a.verboso:
                print("  carga: %s" % " ".join(sal.split())[:120])
        elif spec.get("fixture"):
            ok, sal = corre(a.bin, pdb, rdir, "D FIXTURE^FIXTURE", timeout)
            if a.verboso:
                print("  fixture:", " ".join(sal.split())[:120])

        # ejecución de la rutina (aquí es donde un bucle se come el tope)
        ok, salida = corre(a.bin, pdb, rdir, "D %s^%s" % (rutina, rutina), timeout)
        if not ok:
            print("FALLO  %s: %s" % (rutina, salida))
            return 1
        for marca in ("error M:", "undefined variable", "SYNTAX", "UNDEFINED"):
            if marca.lower() in salida.lower():
                print("FALLO  %s: el interprete se queja -> %s"
                      % (rutina, " ".join(salida.split())[:160]))
                return 1

        pasan = 0
        for n, c in enumerate(casos, 1):
            expr = expr_global(c["global"], c.get("subs", []))
            ok2, sal2 = corre(a.bin, pdb, rdir,
                              'W $G(%s)' % expr, timeout)
            obtenido = limpia(sal2)

            esperado = str(c["esperado"])
            if obtenido == esperado:
                pasan += 1
                print("  caso %d ok    %s = %s" % (n, expr, obtenido))
            else:
                print("  caso %d FALLA %s -> obtenido %r, esperado %r"
                      % (n, expr, obtenido, esperado))
        print("\n%d/%d casos" % (pasan, len(casos)))
        return 0 if pasan == len(casos) else 1
    finally:
        shutil.rmtree(trabajo, ignore_errors=True)


if __name__ == "__main__":
    raise SystemExit(main())
