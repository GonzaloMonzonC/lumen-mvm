# -*- coding: utf-8 -*-
"""Dry-run LOCAL de la suite: DB desechable configurada. Claves desde .env/secrets
(nunca a git); env del subproceso LIMPIO (sin LUMEN_HTTP_ALLOW ni keys → se prueba
la cadena ^CONFIG + fallback)."""
import json
import os
import re
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).parent.parent
MVM = str(ROOT / "target" / "release" / "mvm-nas.exe")
DB = ROOT / "suite-local.db"


def load_key(name):
    k = os.environ.get(name)
    if k:
        return k
    cfg = Path.home() / "AppData" / "Local" / "hermes" / "poli_config.json"
    if cfg.exists():
        j = json.loads(cfg.read_text(encoding="utf-8")) or {}
        v = j.get(name.lower()) or j.get(name)
        if v:
            return v
    sec = Path.home() / ".hermes" / "secrets.env"
    for line in sec.read_text(encoding="utf-8", errors="replace").splitlines():
        if line.strip().startswith(name + "="):
            return line.split("=", 1)[1].strip()
    txt = (Path.home() / "AppData" / "Local" / "hermes" / ".env").read_text(encoding="utf-8", errors="replace")
    m = re.search(name + r'\s*=\s*[\"\']?([^\"\'\s]+)', txt)
    return m.group(1) if m else ""


DS = load_key("DEEPSEEK_API_KEY")
DDP = load_key("DDP_HMAC_KEY")
print("keys len:", len(DS), len(DDP))

shutil.copy(ROOT / "mini-pdb.db", DB)

cfg = (
    'K ^CONFIG '
    'S ^CONFIG("ddp_peer")="http://127.0.0.1:8081" '
    f'S ^CONFIG("ddp_hmac_key")="{DDP}" '
    'S ^CONFIG("http_allow")="10.0.0.10" '
    f'S ^CONFIG("llm_key_deepseek")="{DS}" '
    'W "config ok",!'
)
ENV = {k: v for k, v in os.environ.items() if k not in ("LUMEN_HTTP_ALLOW", "DEEPSEEK_API_KEY")}
r = subprocess.run([MVM, "-p", str(DB), "-e", cfg], cwd=ROOT, capture_output=True, text=True, timeout=60, env=ENV)
print("config:", (r.stdout or "").strip() or (r.stderr or "").strip()[-100:])

CASES = ["T01NODO", "T02ARCH", "T03REFS", "T04SYNC", "T05WEB", "T06LLM", "T07ESCALA",
         "TCRONICA", "T08CADENA", "T09CRITERIO", "T10HERENCIA", "T11CONFLICTO"]
for t in CASES:
    r = subprocess.run(
        [MVM, "-p", str(DB), "-r", "routines", "-r", "tests/routines", "--mem", "-e", f"D ^{t}"],
        cwd=ROOT, capture_output=True, text=True, timeout=180, env=ENV,
    )
    out = (r.stdout or "").strip()
    err = (r.stderr or "").strip()
    alltxt = out + ("\n" + err if err else "")
    filtered = [l for l in alltxt.split("\n") if "[rutina" not in l and "cargada(s)" not in l]
    tail = "\n".join(filtered[-14:])
    print(f"\n===== {t} =====")
    print(tail)

DB.unlink(missing_ok=True)
print("\ndry-run completo.")
