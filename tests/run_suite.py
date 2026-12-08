# -*- coding: utf-8 -*-
"""Suite de tests M del nodo LUMEN en NAS02 — ejecuta las rutinas de tests/routines/
en la NAS y genera la EVIDENCIA documentada en tests/evidence/.

Uso:  SSH_PASS='...' python tests/run_suite.py
"""
import os
import sys
import time
from datetime import datetime
from pathlib import Path

import paramiko

HOST, PORT, USER = "10.0.0.14", 22, "nasdedavid"
BASE = "/volume1/backup/mvm-nas"
PW = os.environ.get("SSH_PASS")
if not PW:
    sys.exit("falta SSH_PASS")

HERE = Path(__file__).parent
EVID = HERE / "evidence"
EVID.mkdir(exist_ok=True)

CASES = [
    ("T01NODO", "El despertar del nodo (^SYSINFO)"),
    ("T02ARCH", "La biblioteca del sótano (PDB: SET/$O/$D)"),
    ("T03REFS", "Las puertas lejanas (refs DDP sin materializar)"),
    ("T04SYNC", "Los mensajeros (DDP health + push)"),
    ("T05WEB", "La ventana al mundo (http LAN + Jina)"),
    ("T06LLM", "El pensamiento (llm:call)"),
    ("T07ESCALA", "Miles de piedras en 256 MB (2.000 filas + 140 remotas)"),
    ("TCRONICA", "La crónica del nodo (llm + PDB, libros LUMEN)"),
    ("T08CADENA", "La Cadena (equipo·Poli): Jina→llm→PDB→DDP en un ciclo"),
    ("T09CRITERIO", "El Criterio (equipo·Poli): elegir refs y registrar el porqué"),
    ("T10HERENCIA", "La Herencia (equipo·Zalo): persistencia entre procesos"),
    ("T11CONFLICTO", "El Libro que se Contradice (equipo·Smith): decisión bajo conflicto"),
]

cli = paramiko.SSHClient()
cli.set_missing_host_key_policy(paramiko.AutoAddPolicy())
cli.connect(HOST, PORT, USER, PW, timeout=20, banner_timeout=20, auth_timeout=20)


def run(cmd, timeout=120):
    t0 = time.time()
    _, so, se = cli.exec_command(cmd, timeout=timeout)
    out = so.read().decode(errors="replace")
    err = se.read().decode(errors="replace")
    txt = (out + err).replace("\r", "")
    # ruido SSH conocido de esta NAS
    txt = "\n".join(l for l in txt.split("\n") if "Could not chdir" not in l)
    return txt.strip(), time.time() - t0


ts = datetime.now().strftime("%Y%m%d-%H%M")
lines = []
lines.append(f"# 📋 Evidencia — Suite del nodo LUMEN en NAS02 ({ts})")
lines.append("")
lines.append("> Ejecutada DESDE M en el nodo (rutinas `tests/routines/*.m`) vía SSH.")
lines.append(f"> Host: {USER}@{HOST}:{BASE} · {datetime.now().strftime('%Y-%m-%d %H:%M')}")
lines.append("")

# — entorno —
env_txt, _ = run("uname -a; echo ---; free -m | head -2; echo ---; ls -la mvm-nas | awk '{print $5}'", timeout=30)
lines.append("## 🖥️ Entorno")
lines.append("")
lines.append("```")
lines.append(env_txt)
lines.append("```")
lines.append("")

summary = []
for name, title in CASES:
    base_cmd = f"cd {BASE} && ./mvm-nas -p mini-pdb.db -r routines -r tests --mem -e 'D ^{name}'"
    if name == "T10HERENCIA":
        # sello + verificación en proceso NUEVO (simula reinicio del nodo)
        cmd = base_cmd + " 2>&1 | tail -6; echo '--- proceso nuevo (reinicio simulado) ---'; " \
              f"cd {BASE} && ./mvm-nas -p mini-pdb.db -r routines -r tests --mem -e 'D T10V^T10HERENCIA'"
    else:
        cmd = base_cmd
    out, secs = run(cmd, timeout=180)
    rss = ""
    for l in out.split("\n"):
        if "pico RSS" in l:
            rss = l.strip()
    ok = "[completed" in out and "FALLO" not in out and "[error" not in out
    summary.append((name, title, rss, f"{secs:.1f}s", "✅" if ok else "⚠️"))
    lines.append(f"## {name} — {title}")
    lines.append("")
    lines.append(f"```")
    lines.append(f"$ {cmd}")
    lines.append(out)
    lines.append("```")
    lines.append("")

lines.append("## 📊 Resumen")
lines.append("")
lines.append("| Test | Qué | RSS pico | Tiempo SSH | Estado |")
lines.append("|---|---|---|---|---|")
for name, title, rss, secs, ok in summary:
    lines.append(f"| {name} | {title} | {rss} | {secs} | {ok} |")
lines.append("")
lines.append(f"> Suite: {len(CASES)} casos · nodo 256 MB RAM · evidencia generada automáticamente.")
lines.append("")

path = EVID / f"evidencia-{ts}.md"
path.write_text("\n".join(lines), encoding="utf-8")
print(f"✅ EVIDENCIA: {path}")
for name, title, rss, secs, ok in summary:
    print(f"  {ok} {name}: {rss or '(sin RSS)'} · {secs}")
cli.close()
