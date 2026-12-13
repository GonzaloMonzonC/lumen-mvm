#!/usr/bin/env bash
# Tanda grande: banco nuevo de 120 (con clave de trozo) + las tres variantes.
#
# 1. gen_banco: 120 preguntas generadas del corpus, guardando `clave` = id de trozo
# 2. reescribe_banco: reescritura al vocabulario del corpus (prompt endurecido)
# 3. bm25_baseline: original / solo-reescrita / union, con detalle por pregunta
# 4. compara_variantes: McNemar emparejado original vs union
#
# Coste: ~120 llamadas + ~120 reescrituras en el Asus (~2-3 s cada una).
set -u
cd "C:/Users/gonzalo/Documents/GitHub/lumen-mvm" || exit 1
LOG=target/tanda120.log
: > "$LOG"
exec >> "$LOG" 2>&1

export TOKEN=$(python3 -c "import yaml;print(yaml.safe_load(open('C:/Users/gonzalo/AppData/Local/hermes/config.yaml',encoding='utf-8'))['providers']['asus']['api_key'])")
export URL="http://192.168.1.20:8142/v1/chat/completions"
export MODEL=lumen-ds
export MAXTOK=800

echo "== 1. banco de 120 $(date +%H:%M:%S) =="
python3 tools/gen_banco.py \
    --corpus corpus/lumen-mvm.m --corpus corpus/lumen-protocol.m \
    --n 120 --min-chars 220 --semilla 12 --pausa 0.2 \
    --out tools/bancos/banco120.json | tail -3

echo "== 2. reescritura $(date +%H:%M:%S) =="
MODEL=lumen-ds-memory python3 tools/reescribe_banco.py \
    --banco tools/bancos/banco120.json --out target/rw120.json --limite 120 | tail -3

echo "== 3. evaluacion $(date +%H:%M:%S) =="
CORPUS="--corpus corpus/lumen-mvm.m --corpus corpus/lumen-protocol.m"
for V in orig rw union; do
  case $V in
    orig)  B=tools/bancos/banco120.json ;;
    rw)    B=target/rw120_rw.json ;;
    union) B=target/rw120_union.json ;;
  esac
  echo "--- $V"
  python3 tools/bm25_baseline.py $CORPUS --banco "$B" --ks 1,3,5,10 \
      --detalle "target/det120_$V.json" | grep -E "hit@|MRR"
done

echo "== 4. McNemar $(date +%H:%M:%S) =="
python3 tools/compara_variantes.py target/det120_orig.json target/det120_union.json \
    --a original --b union
python3 tools/compara_variantes.py target/det120_orig.json target/det120_rw.json \
    --a original --b solo-reescrita
echo "FIN $(date +%H:%M:%S)"
