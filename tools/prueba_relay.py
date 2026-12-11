#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Pruebas negativas del relay: lo que NO debe poder hacerse.

Cada caso imprime PASA/FALLA con el código y el mensaje reales del faro. Se
ejecuta contra un nodo de prueba (`--serve` en un puerto libre); no toca
ninguna base en producción.

    python tools/prueba_relay.py --url http://127.0.0.1:8199
"""
import argparse
import json
import pathlib
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import relay  # noqa: E402

BASE = pathlib.Path(__file__).resolve().parents[2]
DEMO = BASE / "expertos-demo"


class Nadie:
    """Firmante que no firma: devuelve basura, para probar el rechazo."""

    def sign(self, _datos):
        class _F:
            @staticmethod
            def hex():
                return "00" * 64
        return _F()


def caso(nombre, obtenido, esperado_code, esperado_frag=""):
    code = obtenido.get("_code", 200)
    txt = json.dumps(obtenido, ensure_ascii=False, sort_keys=True)
    ok = code == esperado_code and (esperado_frag in txt if esperado_frag else True)
    print("%-42s %s  HTTP %s · %s" % (nombre, "PASA" if ok else "FALLA", code, txt[:100]))
    return ok


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--url", default="http://127.0.0.1:8199")
    a = ap.parse_args()
    url = a.url.rstrip("/")
    k_maat, pub_maat = relay.identidad(DEMO / "maat" / "clave.key")
    k_seshat, pub_seshat = relay.identidad(DEMO / "seshat" / "clave.key")
    nadie = Nadie()

    print("── relay · pruebas negativas · %s ──\n" % url)
    res = []

    # 1) Sin firma: el buzón no se abre por la cara.
    res.append(caso("anónimo POST /relay",
                    relay.envia(nadie, "", "", url, "seshat", "aa"), 401, "firma"))
    res.append(caso("anónimo GET /relay",
                    relay.recoge(nadie, "", "", url, 0), 401, "firma"))

    # 2) Firma de un nodo con la clave de otro: no valida.
    res.append(caso("firma de maat con clave de seshat",
                    relay.envia(k_maat, pub_seshat, "seshat", url, "seshat", "aa",
                                int(time.time()), int(time.time() * 1000)),
                    401, "firma invalida"))

    # 3) Replay: el mismo (ts, seq) dos veces. La segunda no pasa.
    ts = int(time.time())
    seq = int(time.time() * 1000)
    res.append(caso("envío legítimo (control)",
                    relay.envia(k_maat, pub_maat, "maat", url, "seshat", "bb", ts, seq),
                    200, "\"ok\""))
    res.append(caso("replay del mismo (ts, seq)",
                    relay.envia(k_maat, pub_maat, "maat", url, "seshat", "bb", ts, seq),
                    401, "seq repetido"))

    # 4) Fuera de ventana temporal.
    res.append(caso("ts 600 s en el pasado",
                    relay.envia(k_maat, pub_maat, "maat", url, "seshat", "cc",
                                int(time.time()) - 600, int(time.time() * 1000)),
                    401, "ventana"))

    # 5) Destino inexistente CON firma válida: 404.
    res.append(caso("destino fuera de ^FLOTA (firmado)",
                    relay.envia(k_maat, pub_maat, "maat", url, "fantasma", "dd",
                                int(time.time()), int(time.time() * 1000)),
                    404, "no esta en ^FLOTA"))

    # 6) Destino inexistente SIN firma: 401, no 404. No se puede censar la flota.
    res.append(caso("destino fuera de ^FLOTA (anónimo)",
                    relay.envia(nadie, "", "", url, "fantasma", "dd"), 401, "firma"))

    # 7) Sobre que no es hex.
    res.append(caso("sobre no hexadecimal",
                    relay.envia(k_maat, pub_maat, "maat", url, "seshat", "zzz",
                                int(time.time()), int(time.time() * 1000)),
                    400, "hexadecimal"))

    # 8) Un nodo no recoge lo de otro: la identidad del GET es la firma.
    r = relay.recoge(k_maat, pub_maat, "maat", url, 0)
    propios = sum(1 for m in r.get("mensajes", []) if m.get("de") == "seshat")
    ok = r.get("_code", 200) == 200 and propios == 0
    print("%-42s %s  maat ve %d sobres de seshat (debe ser 0)"
          % ("maat no ve el correo de seshat", "PASA" if ok else "FALLA", propios))
    res.append(ok)

    print("\n%d/%d" % (sum(res), len(res)))
    return 0 if all(res) else 1


if __name__ == "__main__":
    raise SystemExit(main())
