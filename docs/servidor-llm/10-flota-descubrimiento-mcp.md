# La flota de nodos: descubrimiento, confianza y MCP entre pares

> **Por qué existe este documento.** El 8-dic-2026 se certificó por primera vez la
> flota completa —cuatro nodos a la vez— con una batería de 25 pruebas. Hasta
> entonces el descubrimiento LAN y el `POST /mcp` de cada nodo estaban
> implementados pero **nunca se habían ejercitado juntos**. Todo lo que sigue está
> medido contra los cuatro nodos reales; lo que no se probó, se dice.

---

## 1 · Los cuatro nodos (medido 8-dic-2026, 25/25)

| Nodo | Dirección | Modo | Rutas |
|---|---|---|---|
| **nodo-a** | `10.0.0.14:8140` | `free+ds+tom` | free + DeepSeek + Tom |
| **nodo-b** | `10.0.0.20:8142` | `free+ds` | free + DeepSeek |
| **nodo-c** | `10.0.0.21:8143` | `free+ds` | free + DeepSeek |
| **nodo-d** | `127.0.0.1:8141` | `free+ds` | free + DeepSeek |

Los cuatro corren `mvm-nas 0.3.1` (LUMEN M-Light 3.0.0-rust).

⚠️ **Cada nodo escucha en un puerto distinto.** Sondear 8142 o 8143 en nodo-a da
"sin respuesta" y lleva a concluir falsamente que está apagado: nodo-a es **8140**.

### Qué significa `modo`

No es un literal: se calcula en `rutas_nodo()` (`src/serve.rs:2448`) a partir del
estado real del nodo.

| Componente | Condición que lo enciende |
|---|---|
| `free` | `^LLMFREE` **no vacía** (la cadena de modelos OpenRouter) |
| `ds` | `DEEPSEEK_API_KEY` presente (env **o** `^CONFIG("llm_key_deepseek")`) |
| `tom` | `^CONFIG("tom_worker_url")` no vacía |

| Modo resultante | Combinación |
|---|---|
| `free-only` | solo free |
| `free+ds` | free + DeepSeek |
| `free+ds+tom` | las tres |
| `sin-rutas` | ninguna |

---

## 2 · La batería de certificación

`bateria_enjambre.py` — 25 pruebas en cinco bloques. Resultado del 8-dic-2026 con
los cuatro nodos arriba: **25/25**.

| Bloque | Qué prueba | Resultado |
|---|---|---|
| **A · Independencia** | cada nodo responde solo y sirve su propio LLM | 8/8 |
| **B · Identidad** | cuatro identificadores distintos | 5/5 |
| **C · RAG propio** | cada uno recupera y cita de SU corpus | 4/4 |
| **D · Indexación** | un doc escrito en `^RAG` se recupera | 2/2 |
| **E · MCP entre nodos** | los cuatro exponen `/mcp`; un nodo pide ayuda a otro | 6/6 |

Evidencia del bloque E — el más importante, porque es el que demuestra que la red
existe de verdad:

```
nodo-c → nodo-b · tools/call llm_chat
  {"nodo":"nodo-b","provider":"openrouter","model":...,"texto":"..."}
```

Y del bloque D, indexación verificable: se escribe un documento con la palabra
inventada `zurriburri` en `^RAG("doc",…)` y el motor lo devuelve acto seguido.

---

## 3 · Descubrimiento LAN (UDP)

`src/net.rs`. Anuncio **firmado** (ed25519) a `239.255.77.77:9444` cada 20 s,
con capacidades e identidad. Solo anuncia el proceso de larga vida (`--serve`);
`-e`, `--cron` y `--chat` no anuncian, para que dos procesos del mismo nodo no
compartan `clave.key` y choquen en el `seq`.

Lo que se ve se vuelca en `^NODOS`, con `cap`, `confianza`, `clave`, `seq`, `ts` y
`visto`. Hay **poda**: un nodo que deja de latir desaparece de `^NODOS` tras
`^CONFIG("lan_poda")` segundos (300 por defecto). Sin poda, un nodo apagado
seguiría "presente" para siempre y el mapa de la red mentiría.

Medido: cada nodo ve a los otros tres y los marca `confianza=si`.

### 🔴 El descubrimiento NO auto-registra en `^FLOTA` — y hace bien

Es una pregunta natural: si un nodo se anuncia solo, ¿por qué no se apunta solo a
la flota? **Porque sería un agujero.** El descubrimiento únicamente *consulta*
`^FLOTA` para decidir la etiqueta `confianza`:

```rust
let conf = registro.contiene_clave(&a.clave_hex());
host_set(host, "NODOS", &[&id, "confianza"], if conf {"si"} else {"no"});
```

Si auto-confirmara, cualquier máquina de la LAN que se anunciara entraría en la
flota y podría ejecutar rutinas remotas con `mcp_run`. La confianza es una lista
blanca explícita, no un efecto secundario del descubrimiento.

Confirmación por el otro lado: `pdb_set` remoto **rechaza** el namespace:

```
{"error":"namespace FLOTA no escribible por MCP"}
```

---

## 4 · MCP entre nodos

Cada nodo expone `POST /mcp` (JSON-RPC 2.0). Herramientas: `node_info` ·
`pdb_get` · `pdb_data` · `pdb_order` · `pdb_set` · `llm_chat` · `mcp_check` ·
`mcp_run`.

### `llm_chat` — colaboración sin firma

```json
{"jsonrpc":"2.0","id":1,"method":"tools/call",
 "params":{"name":"llm_chat","arguments":{"prompt":"..."}}}
```

El nodo responde **con su propia cadena** y devuelve `nodo`, `provider`, `model` y
`texto`. Medido: `nodo-c → nodo-b` ✅.

### `mcp_run` — ejecución remota de una rutina (cinco puertas)

1. **Prefijo**: la rutina empieza por `^CONFIG("mcp_prefijo")` (defecto `MCP`), sin `^` ni espacios.
2. **Firma ed25519**: cabeceras `X-Lumen-Clave`, `X-Lumen-Firma`, `X-Lumen-Ts`, `X-Lumen-Seq`.
3. **Confianza**: la clave (hex de 32 bytes, la pública) tiene que estar en `^FLOTA(<barco>,"clave")` **del nodo receptor**.
4. **Ventana**: `|ahora − ts| ≤ 300 s`.
5. **Replay**: `seq > último seq` guardado en `^MCPSEQ(<clave>)`.

Mensaje canónico firmado:

```
MCP-RUN/v1\n<clave_pub_hex_lower>\n<rutina>\n<ts>\n<seq>
```

Verificado de punta a punta:

```
nodo-d → nodo-c · mcp_run MCPINFO
  {"routine":"MCPINFO","seq":3295480,
   "output":"NODO=nodo-c RAG_DOCS=241 MODO_RUTAS=35 [Completed]"}
```

El output lo generó el motor **de nodo-c**: su nombre, su número de documentos
RAG, la longitud de su clave DeepSeek. No es una simulación del llamante.

Las puertas también se probaron **en negativo**: sin firma →
*"mcp_run exige firma de nodo"*; con rutina sin el prefijo → *"rutina no
permitida: solo prefijo MCP"*; con clave no registrada → *"la clave … no esta en
^FLOTA"*.

---

## 5 · La identidad del nodo: `clave.key`

`clave.key` = **semilla ed25519 de 32 bytes en hex** (65 bytes de fichero). La clave
pública se deriva; es la que aparece en los anuncios y en `^FLOTA`.

```python
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
sk = Ed25519PrivateKey.from_private_bytes(bytes.fromhex(semilla_hex))
pk = sk.public_key().public_bytes(
    encoding=serialization.Encoding.Raw,
    format=serialization.PublicFormat.Raw).hex()
```

---

## 6 · Ocho trampas que costaron horas

Todas verificadas en vivo. Ninguna es teórica.

### 6.1 · `clave.key` es **relativo al directorio de trabajo**

`src/net.rs:72`:

```rust
let ruta = std::env::var("LUMEN_CLAVE").unwrap_or_else(|_| "clave.key".to_string());
```

Arrancar el mismo nodo desde dos directorios distintos crea **dos identidades**.
Medido: `_mrtest/clave.key` (semilla `b0a2d4b2` → pública `938b1831`) y
`_mrtest/nodo_test/clave.key` (semilla `167cadbb` → pública `0b52eec5`). El nodo
anunciaba una u otra según desde dónde lo lanzaras, y la flota dejaba de confiar
en él sin motivo aparente.

**Regla: fijar `LUMEN_CLAVE` a una ruta absoluta** junto a la PDB al lanzar.

### 6.2 · `^FLOTA` se cachea al arrancar

Registrar una clave en `^FLOTA` **no surte efecto hasta reiniciar el servicio**.
Síntoma desconcertante: la PDB tiene la clave (64 chars), y `mcp_run` responde
*"la clave … no esta en ^FLOTA (confianza no)"*. Verificado dos veces.

**Orden correcto: registrar, y después reiniciar.** No al revés.

### 6.3 · `^SYSINFO("nodo")` es derivado

Escribir en él **no cambia nada**. La subclave real es `^CONFIG("nombre_nodo")`
(`src/main.rs:283` siembra `^SYSINFO("nodo")` desde `nombre_nodo` → `SYS.NODO` →
hostname). El propio código lo documenta desde el 7-dic.

Síntoma si se hace mal: nodos anunciándose como `LAPTOP-ORH7667N` en vez de `nodo-b`.

### 6.4 · La subclave de la clave DeepSeek es `llm_key_deepseek`

El código construye `llm_key_{provider}` (`src/serve.rs:407`). Escribir en
`^CONFIG("DEEPSEEK_API_KEY")` no sirve: el nodo sigue en `free-only` y `lumen-ds`
devuelve *"DEEPSEEK_API_KEY no configurada en el nodo"* con la clave delante.

**Bien:** `S ^CONFIG("llm_key_deepseek")="sk-…"`
**Mal:** `S ^CONFIG("DEEPSEEK_API_KEY")="sk-…"`

### 6.5 · Los alias válidos no incluyen `deepseek-chat`

`lumen-auto` · `lumen-free` · `lumen-memory` · `lumen-ds` · `lumen-ds-memory` ·
`lumen-ds-pro`. Pedir `deepseek-chat` da `403 no permitido para el rol admin`.

Y ojo con el rol: `lumen-ds` y `lumen-ds-pro` solo los abre el rol
Subscriber/Pro/Admin; con rol Free dan 403.

### 6.6 · El token de acceso legacy va como `nombre:token`

`^CONFIG("llm_tokens")` debe ser `hermes:<TOKEN>` (coma-separado para varios). Si
está vacío, el nodo arranca **sin auth** (`⚠ LUMEN_LLM_TOKEN sin definir — auth
DESACTIVADA`), que no es lo mismo que "acepta todo".

Existe también el formato moderno `lm_<id>_<secret64hex>`, con la clave en
`^LLMKEY(id,"hash")` = HMAC-SHA256(pepper, secret). El pepper es
`LUMEN_KEY_PEPPER` o, si no está definida, `lumen-dev-pepper`.

### 6.7 · En la NAS no hay `pgrep` ni `ps aux` completo, ni SFTP

Para saber **qué PDB usa un proceso**:

```bash
for p in /proc/[0-9]*; do
  d=$(readlink $p/cwd 2>/dev/null)
  c=$(tr '\0' ' ' < $p/cmdline 2>/dev/null)
  case "$c" in *mvm-nas*) echo "${p#/proc/}|$d|$c";; esac
done
```

Y `open_sftp()` falla con `SSHException: Channel closed`. Para subir una rutina:

```bash
echo '<base64>' | base64 -d > routines/X.m
```

### 6.8 · nodo-a tiene DOS PDB, y el `--serve` debe arrancar desde la buena

La trampa más cara de la sesión. En la NAS conviven dos bases:

| Directorio | `tom_worker_url` | `^FLOTA` | Docs `^RAG` | Veredicto |
|---|---|---|---|---|
| **`/volume1/backup/nodo-a/`** | ✅ | 3 | **2.319** | **la buena** |
| `/volume1/backup/mvm-nas/` | ❌ vacío | — | 575 | la de pruebas |

Arrancar el `--serve` desde `mvm-nas/` degrada nodo-a a `free-only`, le quita
`tom` y sirve un corpus cuatro veces menor. Y el síntoma engaña: `lumen-ds` tardaba
**127 s** desde la PDB mala y **2,7 s** desde la buena. La lentitud que parecía del
hardware era del arranque equivocado.

---

## 7 · Cuando un nodo "falla", sospecha primero de la sonda

En esta sesión hubo **tres falsos positivos**, y los tres fueron del test:

| Falso positivo | Causa real |
|---|---|
| nodo-a devolvía 401 en tres pruebas | la batería llevaba hardcodeado un Bearer que ya no existía |
| nodo-c y nodo-d "no recuperaban" del RAG | la pregunta pedía *"si el contexto está vacío di NO_CONTEXTO"* y el modelo se lo tomaba al pie de la letra |
| nodo-b "no citaba" | no se le pedía citar; el motor devolvía los fragmentos correctamente |

**Regla:** antes de tocar un nodo, verificar el motor directamente.

```m
W $DEVICE("rag:index:stats","RAG"),!                    ; "sin LMDB" = sin índice invertido (normal)
W $DEVICE("rag:query:scan","<pregunta>","RAG",4,""),!   ; BM25 forzado sobre ^RAG
W $DEVICE("rag:query:idx","<pregunta>","RAG",4,""),!    ; solo índice invertido
```

`rag_query` intenta el índice invertido y **cae al scan** si no hay. Si `query:scan`
devuelve documentos y `query` no, el problema está en el índice, no en los datos.

---

## 8 · Lo que esta batería NO prueba

Escrito para que nadie lo lea como "todo verificado":

- **Failover real ante caída**: se probó el circuit breaker del cliente, pero no se
  mató un nodo en mitad de una operación distribuida.
- **Carga concurrente**: las 25 pruebas son secuenciales. No hay medida de
  comportamiento bajo contención.
- **Rotación de claves**: cambiar `clave.key` de un nodo y propagarlo no está probado.
- **Descubrimiento entre subredes**: todo en la misma LAN (10.0.0.0/24).
- **Persistencia de `^FLOTA` entre reinicios**: se verificó que se cachea y que hay
  que reiniciar, pero no se ha medido una secuencia larga de altas y bajas.
- **El hedging** se midió y **no compensa** en esta LAN (nodos homogéneos, red ~0 ms):
  pierde ~350 ms con el primario sano. Lo que sí aporta es el circuit breaker.

---

## 9 · Reproducirlo

Los scripts viven en la skill `lumen-enjambre-nodos` (y copias en `~/Desktop/_mrtest/`).

```bash
python bateria_enjambre.py all                      # 25 pruebas, resumen por bloque
python certificacion_mcp.py                         # mcp_run firmado nodo-d → nodo-c
python indexar_corpus_nodo.py --nodo nodo-b --size    # medir corpus (no escribe)
python indexar_corpus_nodo.py --nodo nodo-b           # escribe corpus_asus.m
python cliente_enjambre.py "pregunta"               # failover con circuit breaker
```

⚠️ **La batería lleva el Bearer de nodo-a en el código.** Si cambia el token, hay que
actualizarlo o los tres bloques que tocan nodo-a fallan con 401 — y parece que el nodo
está roto cuando el roto es el test. Es el falso positivo nº 1 de la sección 7.

### Tiempos: no fiarse de una sola medida

Los tiempos de las rutas **varían mucho entre llamadas**. Dos tandas del mismo día
en nodo-a, misma máquina y mismo código:

| Ruta | Tanda 1 | Tanda 2 |
|---|---|---|
| `lumen-ds` | 2,7 s | 4,8 s |
| `lumen-ds-pro` | 4,4 s | 4,1 s |
| `lumen-memory` | 31,7 s | 17,7 s |
| `lumen-free` | 12,5 s | 46,0 s |

La ruta free depende del modelo que toque en la cadena (y de `429`/`400` del
proveedor); DS es la estable. **Cualquier cifra de latencia de este sistema debe
publicarse como rango y con fecha**, nunca como un número único.
