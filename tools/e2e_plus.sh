#!/usr/bin/env bash
# Prueba end-to-end de los dos modos sobre las mismas 20 preguntas.
# No decide nada (el LLM mete varianza): es un control de que el plus no rompe
# nada y una primera impresión de como va en el chat.
set -u
cd "C:/Users/gonzalo/Documents/GitHub/lumen-mvm" || exit 1
LOG=target/e2e_plus.log
: > "$LOG"
exec >> "$LOG" 2>&1

export TOKEN=$(python3 -c "import yaml;print(yaml.safe_load(open('C:/Users/gonzalo/AppData/Local/hermes/config.yaml',encoding='utf-8'))['providers']['asus']['api_key'])")
export URL="http://192.168.1.20:8142/v1/chat/completions"
export MAXTOK=800

python3 - <<'PY'
import json
d = json.load(open('tools/bancos/banco120.json', encoding='utf-8'))
json.dump(d[:20], open('target/banco120_20.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print('banco120_20: 20')
PY

for M in lumen-ds-memory lumen-ds-memory-plus; do
  echo "=== $M $(date +%H:%M:%S) ==="
  MODEL=$M python3 tools/banco_rag.py \
      --corpus corpus/lumen-mvm.m --corpus corpus/lumen-protocol.m \
      --generado target/banco120_20.json \
      --control tools/bancos/banco_control.json \
      --ident 0 --out "target/e2e_$M.json" \
    | grep -aE "^== |CONTROL:"
done
echo "FIN $(date +%H:%M:%S)"
