#!/usr/bin/env bash
# Barrido del umbral de memoria (^CONFIG llm_memory_min_pct) contra el banco.
#
# Mide A LA VEZ las dos cosas que se necesitan para tocar el umbral con criterio:
#   · generado : ¿acierta el fichero de origen en las paráfrasis?
#   · control  : ¿SIGUE absteniéndose cuando la respuesta no está en el corpus?
# Si al bajar el umbral suben los aciertos y el control empieza a citar, el
# umbral está comprando aciertos con invenciones.
#
# ── Reglas aprendidas a golpes (12-dic-2026) ────────────────────────────────
# 1. EXCLUSIVIDAD. Dos barridos a la vez se pisan el ^CONFIG y el log, y sale
#    un resultado con aspecto de dato que es basura: pasó con v1/v2/v3 (uno de
#    ellos sobrevivió al `kill` y siguió moviendo el umbral mientras corría el
#    siguiente). De ahí el pidfile + la comprobación de banco_rag.py.
#    Y ojo: matar el `bash` que envuelve NO mata al `python3` hijo. Matar por
#    el PID del python (`pkill -f banco_rag.py`), no por el del bash.
# 2. `MAXTOK >= 800`. Con 250 el nodo devuelve 502 ("el razonamiento agotó el
#    tope"): deepseek-flash gasta el presupuesto de salida razonando.
# 3. LOG PROPIO por ejecución. Compartir target/barrido.log entre versiones
#    mezcló vueltas de dos procesos y hubo que tirar el fichero entero.
# 4. n por vuelta: ~11 s por pregunta en el Asus. Con 70 preguntas × 4 umbrales
#    el barrido se va a ~50 min; 20–30 preguntas es lo que cabe por tanda.
#
# Uso:  bash tools/barrido_umbral.sh [n_preguntas] [umbral ...]
#       bash tools/barrido_umbral.sh 30 35 20 10
set -u
cd "$(dirname "$0")/.." || exit 1

N="${1:-20}"
shift || true
UMBRALES=("$@")
[ ${#UMBRALES[@]} -eq 0 ] && UMBRALES=(35 20 10)

PIDFILE=target/barrido.pid
if [ -f "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null; then
  echo "ABORTO: el barrido $(cat "$PIDFILE") sigue vivo. Mátalo por el PID del python:" >&2
  echo "  pkill -f banco_rag.py" >&2
  exit 1
fi
if ps | grep -v grep | grep -q "banco_rag.py"; then
  echo "ABORTO: ya hay un banco_rag.py corriendo (dos barridos se pisan)." >&2
  exit 1
fi
echo $$ > "$PIDFILE"
trap 'rm -f "$PIDFILE"' EXIT

LOG="target/barrido_$(date +%H%M%S).log"
exec >> "$LOG" 2>&1
echo "barrido n=$N umbrales=${UMBRALES[*]} · log $LOG"

export TOKEN=$(python3 -c "import yaml;print(yaml.safe_load(open('C:/Users/gonzalo/AppData/Local/hermes/config.yaml',encoding='utf-8'))['providers']['asus']['api_key'])")
export URL="http://192.168.1.20:8142/v1/chat/completions"
export MODEL=lumen-ds-memory
export MAXTOK=800

BANCO="target/banco_${N}.json"
python3 - "$N" "$BANCO" <<'PY'
import json, sys
n = int(sys.argv[1])
d = json.load(open('tools/bancos/banco_generado.json', encoding='utf-8'))
json.dump(d[:n], open(sys.argv[2], 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print('banco:', n, 'preguntas ->', sys.argv[2])
PY

fija() {
  ssh -o BatchMode=yes -o ConnectTimeout=30 Gonza@192.168.1.20 \
    "powershell -NoProfile -Command \"& 'C:\\LUMEN\\lumen-mvm.exe' -p 'C:\\LUMEN\\pdb.lmdb' -r 'C:\\LUMEN\\rutinas' -e 'D ^ZZCFG($1)'\"" \
    | grep -E "min_pct" || echo "  !! no se pudo fijar min_pct=$1"
}

for V in "${UMBRALES[@]}"; do
  echo "=== min_pct=$V $(date +%H:%M:%S) ==="
  fija "$V"
  python3 tools/banco_rag.py \
      --corpus corpus/lumen-mvm.m --corpus corpus/lumen-protocol.m \
      --generado "$BANCO" \
      --control tools/bancos/banco_control.json \
      --ident 0 --out "target/barrido_$V.json" \
    | grep -aE "^== |CONTROL:|origen AUSENTE|^corpus:"
done

echo "restaurando min_pct=35"
fija 35
echo "FIN $(date +%H:%M:%S) · log $LOG"
echo "resumen: python3 tools/resume_barrido.py 'target/barrido_*.json'"
