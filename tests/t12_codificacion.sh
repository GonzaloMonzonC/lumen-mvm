#!/usr/bin/env bash
# t12_codificacion.sh — regresion de CODIFICACION del nodo (T12)
#
# Cubre dos fallos REALES:
#   (A) ago-2026: el motor partia bytes en vez de chars -> mojibake en TODO
#       el source con acentos; y comentarios con no-ASCII se ejecutaban.
#   (B) oct-2026: un .m guardado en Latin-1 (editor viejo, copia de un MSM)
#       hacia que `read_to_string` fallara y el `?` ABORTARA EL NODO ENTERO.
#
# Uso:  ./tests/t12_codificacion.sh [ruta-al-binario]
# Sale con 0 si todo verde, 1 si algo falla.
set -u

BIN="${1:-$HOME/Documents/GitHub/mvm-nas/target/release/mvm-nas.exe}"
[ -x "$BIN" ] || BIN="$HOME/Documents/GitHub/mvm-nas/deploy/bin/mvm-nas-x86_64.exe"
WORK="$(mktemp -d)"
# El binario es NATIVO de Windows: no entiende rutas MSYS (/tmp/...). Traducir
# a ruta nativa antes de pasarsela (si no: "SQLite open(/tmp/..): unable to
# open database file" — sintoma engañoso que parece un fallo de la PDB).
if command -v cygpath >/dev/null 2>&1; then
  WORK="$(cygpath -w "$WORK")"
fi
trap 'rm -rf "$WORK"' EXIT

fails=0
pass() { echo "  PASS  $1"; }
fail() { echo "  FALLO $1"; fails=$((fails+1)); }

# --- semilla minima de PDB (el nodo necesita una) --------------------------
SEED=""
for c in "$HOME/Documents/GitHub/mvm-nas/deploy/mini-pdb.db" \
         "$HOME/Documents/GitHub/mvm-nas/mini-pdb.db"; do
  [ -f "$c" ] && SEED="$c" && break
done
[ -n "$SEED" ] || { echo "no encuentro una mini-pdb.db de semilla"; exit 1; }
cp "$SEED" "$WORK/mini-pdb.db"

echo "T12 · La Voz Intacta — codificacion del nodo"
echo "  binario: $BIN"
echo

# --- Caso 1: acentos y simbolos sobreviven el viaje completo ---------------
mkdir -p "$WORK/utf8"
cat > "$WORK/utf8/%T12A.m" <<'MEOF'
%T12A ;
 W "año menú — ✓ ─── ",$L("señor"),!
 Q
MEOF
out="$("$BIN" -p "$WORK/mini-pdb.db" -r "$WORK/utf8" -e 'D ^%T12A' 2>/dev/null)"
if printf '%s' "$out" | grep -q 'año menú — ✓ ─── 5'; then
  pass "UTF-8 valido: acentos y simbolos intactos + \$L cuenta caracteres (5)"
else
  fail "UTF-8 valido: salida inesperada -> [$out]"
fi

# --- Caso 2: no-ASCII en COMENTARIO no se ejecuta --------------------------
mkdir -p "$WORK/coment"
cat > "$WORK/coment/%T12B.m" <<'MEOF'
%T12B ; comentario con acentos: año, señal — y caja ─── y emoji 🧠
 ; otro comentario: flecha → y check ✓
 S x=21*2
 W x,!
 Q
MEOF
out="$("$BIN" -p "$WORK/mini-pdb.db" -r "$WORK/coment" -e 'D ^%T12B' 2>&1)"
if printf '%s' "$out" | grep -q '^42$' && ! printf '%s' "$out" | grep -qi 'undefined variable'; then
  pass "no-ASCII en comentario: no se ejecuta ni dispara 'undefined variable'"
else
  fail "no-ASCII en comentario: [$out]"
fi

# --- Caso 3: un .m en Latin-1 NO tumba el nodo ----------------------------
mkdir -p "$WORK/latin1"
printf '%%T12C ; rutina en Latin-1\n W "men\xe9 \xf1 ok",!\n Q\n' > "$WORK/latin1/%T12C.m"
# junto a una rutina UTF-8 buena, para probar la convivencia
cp "$WORK/utf8/%T12A.m" "$WORK/latin1/%T12A.m"
out="$("$BIN" -p "$WORK/mini-pdb.db" -r "$WORK/latin1" -e 'W "nodo vivo",!' 2>&1)"
rc=$?
if [ $rc -eq 0 ] && printf '%s' "$out" | grep -q 'nodo vivo' && printf '%s' "$out" | grep -qi 'Latin-1'; then
  pass "Latin-1: el nodo ARRANCA (avisa y lee como Latin-1) en vez de abortar"
else
  fail "Latin-1: el nodo no sobrevivio (rc=$rc) -> [$out]"
fi

# --- Caso 4: la rutina Latin-1 ademas se EJECUTA --------------------------
out="$("$BIN" -p "$WORK/mini-pdb.db" -r "$WORK/latin1" -e 'D ^%T12C' 2>/dev/null)"
if printf '%s' "$out" | grep -q 'mené ñ ok'; then
  pass "Latin-1: la rutina carga y ejecuta (mené ñ ok)"
else
  fail "Latin-1: no ejecuto -> [$out]"
fi

# --- Caso 5: todo el juego de rutinas del repo carga ----------------------
REPO_ROUTINES="$HOME/Documents/GitHub/mvm-nas/routines"
if command -v cygpath >/dev/null 2>&1; then
  REPO_ROUTINES="$(cygpath -w "$REPO_ROUTINES")"
fi
if [ -d "$REPO_ROUTINES" ]; then
  out="$("$BIN" -p "$WORK/mini-pdb.db" -r "$REPO_ROUTINES" -e 'W "ok",!' 2>&1)"
  n="$(printf '%s' "$out" | grep -oE '[0-9]+ rutina\(s\) cargada' | grep -oE '^[0-9]+')"
  if printf '%s' "$out" | grep -q '^ok$'; then
    pass "rutinas del repo: $n cargadas desde HEAD (con acentos)"
  else
    fail "rutinas del repo: no cargaron -> [$(printf '%s' "$out" | tail -2)]"
  fi
fi

echo
if [ $fails -eq 0 ]; then
  echo "T12 VERDE — el nodo no pierde la voz."
  exit 0
fi
echo "T12 ROJO — $fails caso(s) fallido(s)."
exit 1
