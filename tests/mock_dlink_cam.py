#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Mock DCS-935L — simulacro de cámara D-Link para validar el device `camera`
del MVM sin hardware real. Imita endpoints REALES de la DCS-935L:

  GET /cgi/jpg/image.cgi   → snapshot JPEG (auth básica)   [ruta real 935L]
  GET /image/jpeg.cgi      → alias legacy (familias 930L/933L)
  GET /jpg/image.jpg       → alias
  GET /cgi/mjpg/mjpg.cgi   → stream MJPEG multipart (auth) [ruta real 935L]
  GET /health              → {ok:true} sin auth (sondas LAN)
  GET / y /login.html      → HTML fake (para probar detección "no es JPEG")

Controles de fallo (estilo simulacro — contador SERVER-SIDE):
  --no-auth    → no exige credenciales
  --fail N     → las N primeras peticiones de snapshot → 500
  --failauth   → 401 SIEMPRE (aunque la credencial sea correcta)
  --slow MS    → retrasa MS antes de cada respuesta (prueba timeouts)

Uso: python mock_dlink_cam.py [--host 127.0.0.1] [--port 9755] [--user admin] [--pass dlink]
"""
import argparse
import base64
import io
import json
import threading
import time
from datetime import datetime
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

try:
    from PIL import Image, ImageDraw
except ImportError:  # pragma: no cover
    raise SystemExit("mock: requiere Pillow (pip install pillow)")

ARGS = None
STATE = {"snap_requests": 0, "total": 0}
LOCK = threading.Lock()


def _b64(s: str) -> str:
    return base64.b64encode(s.encode()).decode()


def make_jpeg(counter: int) -> bytes:
    W, H = 640, 360
    img = Image.new("RGB", (W, H), (18, 26, 44))
    d = ImageDraw.Draw(img)
    hue = (counter * 37) % 255
    d.rectangle([30, 30, W - 30, H - 30], outline=(80, 220, 255), width=3)
    d.rectangle([W // 2 - 80, H // 2 - 50, W // 2 + 80, H // 2 + 50], fill=(hue, 60, 120))
    ts = datetime.now().strftime("%H:%M:%S")
    d.text((45, 50), "DCS-935L MOCK", fill=(255, 255, 255))
    d.text((45, 80), f"{ts} · frame {counter}", fill=(200, 255, 200))
    buf = io.BytesIO()
    img.save(buf, "JPEG", quality=80)
    return buf.getvalue()


class H(BaseHTTPRequestHandler):
    server_version = "alphapd/2.0 (mock)"

    def log_message(self, fmt, *a):
        pass  # silencio: solo logueamos las requests útiles

    def _auth_ok(self) -> bool:
        if ARGS.no_auth:
            return True
        if ARGS.failauth:
            return False
        got = self.headers.get("Authorization", "")
        want = "Basic " + _b64(f"{ARGS.user}:{ARGS.pw}")
        return got == want

    def _reject(self):
        body = b"401 Unauthorized (mock DCS-935L)"
        self.send_response(401)
        self.send_header("WWW-Authenticate", 'Basic realm="DCS-935L"')
        self.send_header("Content-Type", "text/plain")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)
        print(f"[mock] {self.command} {self.path} -> 401")

    def _send(self, code: int, ctype: str, body: bytes):
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)
        print(f"[mock] {self.command} {self.path} -> {code} ({len(body)} B)")

    def do_GET(self):
        path = self.path.split("?")[0].rstrip("/") or "/"
        with LOCK:
            STATE["total"] += 1
            state_total = STATE["total"]

        if path == "/health":
            body = json.dumps({"ok": True, "mock": "DCS-935L", "total": state_total}).encode()
            self._send(200, "application/json", body)
            return

        if ARGS.slow_ms:
            time.sleep(ARGS.slow_ms / 1000.0)

        if path in ("/", "/login.html"):
            if not self._auth_ok():
                self._reject()
                return
            self._send(200, "text/html", b"<html><body>DCS-935L (mock) login ok, no snapshot here</body></html>")
            return

        snapshot_paths = ("/cgi/jpg/image.cgi", "/image/jpeg.cgi", "/jpg/image.jpg", "/snapshot.jpg")
        mjpeg_paths = ("/cgi/mjpg/mjpg.cgi", "/cgi/mjpg/mjpeg.cgi")

        if path in snapshot_paths or path in mjpeg_paths:
            if not self._auth_ok():
                self._reject()
                return
            with LOCK:
                STATE["snap_requests"] += 1
                req_n = STATE["snap_requests"]
            if ARGS.fail and req_n <= ARGS.fail:
                self._send(500, "text/plain", b"500 internal (mock @fail)")
                return
            if path in snapshot_paths:
                self._send(200, "image/jpeg", make_jpeg(req_n))
                return
            # MJPEG multipart: 5 frames y cierra (v1 del mock)
            boundary = b"mockframe"
            hdr = (b"--" + boundary + b"\r\nContent-Type: image/jpeg\r\n\r\n")
            parts = []
            for i in range(5):
                parts.append(hdr + make_jpeg(req_n * 10 + i) + b"\r\n")
            parts.append(b"--" + boundary + b"--\r\n")
            self._send(200, "multipart/x-mixed-replace; boundary=" + boundary.decode(), b"".join(parts))
            return

        self._send(404, "text/plain", b"404 mock: ruta no")


def main():
    global ARGS
    p = argparse.ArgumentParser(description="Mock DCS-935L (simulacro camera device)")
    p.add_argument("--host", default="127.0.0.1")
    p.add_argument("--port", type=int, default=9755)
    p.add_argument("--user", default="admin")
    p.add_argument("--pass", dest="pw", default="dlink")
    p.add_argument("--no-auth", action="store_true")
    p.add_argument("--fail", type=int, default=0, help="las N primeras snapshots -> 500")
    p.add_argument("--failauth", action="store_true", help="401 siempre")
    p.add_argument("--slow", dest="slow_ms", type=int, default=0, help="retraso ms")
    ARGS = p.parse_args()

    srv = ThreadingHTTPServer((ARGS.host, ARGS.port), H)
    print(
        f"mock DCS-935L escuchando en http://{ARGS.host}:{ARGS.port} · "
        f"auth={'off' if ARGS.no_auth else ARGS.user + '/***'}"
        f"{' · FAILAUTH' if ARGS.failauth else ''}"
        f"{' · fail=' + str(ARGS.fail) if ARGS.fail else ''}"
        f"{' · slow=' + str(ARGS.slow_ms) + 'ms' if ARGS.slow_ms else ''}",
        flush=True,
    )
    srv.serve_forever()


if __name__ == "__main__":
    main()
