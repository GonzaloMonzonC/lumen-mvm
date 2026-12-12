#!/usr/bin/env bash
# Barrido del umbral de memoria (^CONFIG llm_memory_min_pct) contra el banco.
# Mide a la vez: acierto en parafraseadas Y abstencion en el banco de control
# (preguntas cuya respuesta NO esta en el corpus). Si al bajar el umbral suben
# los aciertos pero el control empieza a citar, el umbral compra invenciones.
#
# 12-dic-2026 (v3): 30 preguntas y MAXTOK=800. Con 250 el nodo devuelve 502
# ("el razonamiento agotó el tope") y con 70 preguntas el barrido se iba a 50 min.
set -u
cd "C:/Users/gonzalo/Documents/GitHub/lumen-mvm" || exit 1
LOG=target/barrido.log
: > "$LOG"
exec >> "$LOG" 2>&1

export TOKEN=$(python3 -c "import yaml;print(yaml.safe_load(open('C:/Users/gonzalo/AppData/Local/hermes/config.yaml',encoding='utf-8'))['providers']['asus']['api_key'])")
export URL="http://192.168.1.20:8142/v1/chat/completions"
export MODEL=lumen-ds-memory
export MAXTOK=800

python3 - <<'PY'
import json
d = json.load(open('tools/bancos/banco_generado.json', encoding='utf-8'))
json.dump(d[:30], open('target/banco30.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print('banco30:', len(d[:30]))
PY

fija() {
  ssh -o BatchMode=yes -o ConnectTimeout=30 Gonza@192.168.1.20 \
    "powershell -NoProfile -Command \"& 'C:\\LUMEN\\lumen-mvm.exe' -p 'C:\\LUMEN\\pdb.lmdb' -r 'C:\\LUMEN\\rutinas' -e 'D ^ZZCFG($1)'\"" \
    | grep -E "min_pct" || echo "  !! no se pudo fijar min_pct=$1"
}

for V in 35 20 10; do
  echo "=============== min_pct=$V $(date +%H:%M:%S) ==============="
  fija "$V"
  python3 tools/banco_rag.py \
      --corpus corpus/lumen-mvm.m --corpus corpus/lumen-protocol.m \
      --generado target/banco30.json \
      --control tools/bancos/banco_control.json \
      --ident 0 --out "target/sweep_$V.json" \
    | grep -E "^== |CONTROL:|origen AUSENTE|^corpus:"
done

echo "restaurando min_pct=35"
fija 35
echo "FIN BARRIDO $(date +%H:%M:%S)"
