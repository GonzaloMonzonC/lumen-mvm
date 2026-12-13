#!/usr/bin/env bash
# Barrido de k (nº de trozos que se inyectan) con min_pct fijo en 35.
# Por qué: el barrido de min_pct no movió nada porque con k=2 el tope de trozos
# es el que corta, no el umbral. Aquí se mueve el tope.
set -u
cd "C:/Users/gonzalo/Documents/GitHub/lumen-mvm" || exit 1
LOG=target/barrido_k.log
: > "$LOG"
exec >> "$LOG" 2>&1

export TOKEN=$(python3 -c "import yaml;print(yaml.safe_load(open('C:/Users/gonzalo/AppData/Local/hermes/config.yaml',encoding='utf-8'))['providers']['asus']['api_key'])")
export URL="http://192.168.1.20:8142/v1/chat/completions"
export MODEL=lumen-ds-memory
export MAXTOK=800

fija() {
  ssh -o BatchMode=yes -o ConnectTimeout=30 Gonza@192.168.1.20 \
    "powershell -NoProfile -Command \"& 'C:\\LUMEN\\lumen-mvm.exe' -p 'C:\\LUMEN\\pdb.lmdb' -r 'C:\\LUMEN\\rutinas' -e 'D ^ZZCFG($1,$2)'\"" \
    | grep -E "min_pct" || echo "  !! no se pudo fijar k=$2"
}

for K in 5 10; do
  echo "=== k=$K $(date +%H:%M:%S) ==="
  fija 35 "$K"
  python3 tools/banco_rag.py \
      --corpus corpus/lumen-mvm.m --corpus corpus/lumen-protocol.m \
      --generado target/banco120_20.json \
      --control tools/bancos/banco_control.json \
      --ident 0 --out "target/k_$K.json" \
    | grep -aE "^== |CONTROL:"
done

echo "restaurando k=2"
fija 35 2
echo "FIN $(date +%H:%M:%S)"
