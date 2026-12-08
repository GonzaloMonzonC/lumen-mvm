# LUMEN Memory — proveedor OpenAI con memoria y RAG (experimental)

**Fecha:** 2026-12-04 · **Estado:** implementado y **desplegado en nodo-a** (ARMv7).

`mvm-nas --serve` ya es un gateway OpenAI-compatible. La memoria es una capa
determinista para **cualquier alias** (`auto`, `free`, `ds` o un modelo concreto):
recupera contexto de `^RAG`, mantiene historial por sesión y lo inyecta en la petición.
El rol `free` la tiene **automática** en su workspace; los demás roles la activan con
header/body. `lumen-memory` sigue existiendo como atajo de **`lumen-auto` + memoria**.
`lumen-ds-memory` es el atajo de **`lumen-ds` + memoria**: DeepSeek Flash fijo, sin
fallback a free, y no necesita header.

## Uso

```bash
# Memoria con DeepSeek
curl http://127.0.0.1:8140/v1/chat/completions \
  -H 'Authorization: Bearer ***' \
  -H 'Content-Type: application/json' \
  -H 'X-Lumen-Memory: 1' \
  -H 'X-Lumen-Session: conversacion-42' \
  -d '{"model":"lumen-ds","messages":[{"role":"user","content":"¿Qué es el protocolo X?"}]}'

# Memoria con la cadena free
curl ... -H 'X-Lumen-Memory: 1' \
  -d '{"model":"lumen-free","messages":[...]}'
```

También se acepta `"memory": true` o
`"metadata":{"lumen_memory":true}` en el body. El alias `lumen-memory` fuerza
memoria y usa la ruta `lumen-auto`. Las keys `free` llevan memoria automática en su
workspace; las keys se envían como `Authorization: Bearer lm_...`.

- Sin `X-Lumen-Session`, se usa la sesión `default` del cliente autenticado.
- El cliente se identifica con el Bearer (`^CONFIG("llm_tokens")`) o `X-LLM-Client`.

## Qué hace

1. Recupera el último mensaje `user`.
2. Consulta `^RAG("doc",id,"texto")` con `rag:query` (TF-IDF) y hasta `k` documentos.
3. Inyecta un mensaje `system` con el contexto y la instrucción de citar `[id]`.
4. Si el cliente no envía historial (`assistant`), añade los últimos turnos guardados.
5. Llama al modelo upstream según el alias:
   - `lumen-auto`: DS flash primero y, si falla, cadena free.
   - `lumen-free`: solo cadena free.
   - `lumen-ds`: solo DeepSeek flash.
   - `lumen-ds-memory`: solo DeepSeek flash + memoria forzada.
   - `lumen-ds-pro`: solo DeepSeek v4-pro (opt-in explícito).
6. Guarda el turno real (`U:` / `A:`) en la PDB y devuelve `x_lumen` con las fuentes.

La llamada HTTP al modelo sigue **fuera** del lock de la PDB. La memoria se lee y se escribe
en secciones cortas.

## Configuración

```m
S ^CONFIG("llm_memory_k")="4"
S ^CONFIG("llm_memory_max_chars")="4000"
```

- `llm_memory_k`: documentos RAG (por defecto 4, máximo interno 20).
- `llm_memory_max_chars`: recorte del contexto inyectado (por defecto 4000).
- `lumen-ds` usa siempre `deepseek-flash`; `deepseek-v4-pro` solo con el alias
  explícito `lumen-ds-pro`.

## Almacenamiento

```text
^SESSION("llm",<cliente>,<sesión>,"hist","n")      = número total de líneas
^SESSION("llm",<cliente>,<sesión>,"hist","first")  = primer índice vivo
^SESSION("llm",<cliente>,<sesión>,"hist",<i>)      = "U: ..." | "A: ..."
```

Se conservan los últimos **24 mensajes** (12 turnos). `hist first` permite borrar
solo los mensajes que caducan en cada turno; no se recorre todo el histórico con
`mem_kill` en cada escritura. Las sesiones antiguas sin `first` lo reconstruyen a
partir de `n` la primera vez. No se mezcla con `^SESSION("chat",...)`, que pertenece
a la consola local y a los agentes M.

## Respuesta

Además del contrato OpenAI, la respuesta incluye:

```json
"x_lumen": {
  "mode": "memory",
  "route": "lumen-ds",
  "session": "conversacion-42",
  "client": "tester",
  "memory_ids": ["doc1"],
  "memory_chars": 56,
  "history_messages": 2
}
```

En `stream:true` se mantiene el SSE actual; `x_lumen` no viaja en ese modo.

## Verificación realizada

- `GET /v1/models` lista `lumen-auto`, `lumen-free`, `lumen-memory`, `lumen-ds` y `lumen-ds-pro`.
- `X-Lumen-Memory: 1` inyecta RAG/historial en `lumen-free`, `lumen-ds`, `lumen-ds-pro` y `lumen-auto`.
- `lumen-auto`: sin flag no recibe contexto ni historial; con flag, DS flash primero y fallback free (salvo rol `free`, que va directo a free).
- `free`: memoria automática en su workspace, sin flag.
- `lumen-ds` con flag: recibe contexto e historial.
- `lumen-ds-pro` con flag: recibe contexto e historial y usa v4-pro.
- `lumen-auto` con DS caído: usa free y deja el fallo DS en `x_mvm.intentos`.
- `cargo test --bin mvm-nas memory_tests`: **5/5**, incluido el test de pruning de 40 mensajes.
- `lumen-ds-memory` con sesión nueva → memoria forzada, ruta DS fija y `x_lumen.route=lumen-ds-memory`.
- En nodo-a: `lumen-ds-memory` sesión nueva → `history_messages=0`; segunda llamada → `history_messages=2`; modelo `deepseek-flash`, `via=deepseek`.
- En nodo-a: sesión `audit-A` con dos llamadas → `hist=0` y luego `hist=2`; sesión `audit-B` → `hist=0`; `/v1/models` 200 con la owner key.
- `/v1/chat/completions` de `lumen-free` real → 200; `lumen-ds` con `max_tokens` suficiente → 200.

## Límites actuales

- Solo memoria y RAG; **no ejecuta tools**. El tool loop/MCP es el siguiente paso.
- `^RAG` filtra por `^RAG("doc",id,"workspace")` si el documento lo declara; los documentos sin metadato siguen siendo globales.
- Sin streaming token a token ni `x_lumen` en SSE; `stream:true` sigue siendo un único evento.
- El historial **no se inyecta** si el cliente manda ya un turno `assistant`; es el contrato actual, no un fallo de la sesión.
- Sin `X-Lumen-Session`, se usa `default`; dos keys del mismo workspace comparten ese historial. Usar sesiones explícitas o workspaces separados.
- El proveedor no tiene SLA de producto; `lumen-auto` puede caer a free. `lumen-ds` no cae a free por diseño.
- `lumen-ds-memory` tampoco cae a free: si DeepSeek falla, devuelve error; es DS fijo + memoria.
- El RAG necesita que el corpus esté indexado (`D RAGIDX^%RAG("CRONICA")` o el indexador correspondiente).

## Despliegue en nodo-a (2026-12-04)

- Binario ARMv7 `3a21ec53f996daedac5d6f8602bcccb0` (musleabi), compilado desde `mvm-nas`.
- `llmsrv_launch.sh` exporta `LUMEN_KEY_PEPPER` y `LUMEN_LMDB_MAPSIZE_MB=1400`; el token legacy
  de `llmsrv.key` sigue como admin de respaldo.
- `/health` correcto; `/v1/models` 200 con la owner key; `lumen-free` real 200.
- Memoria verificada en producción: `lumen-memory` con sesión nueva → `history_messages=0`;
  segunda llamada con la misma sesión → `history_messages=2`.
- Rollback: `mvm-nas.pre-ds-memory-20261204`, `mvm-nas.pre-memory-prune-20261204`,
  `mvm-nas.old-keys-20261204` y `pdb-keys-20261204.tgz`.

## Siguiente paso

1. Añadir endpoint de búsqueda de memoria (`/v1/memory/search`) y tool MCP de lectura.
2. Diseñar `lumen-agent` con tools MCP/MVM sin romper `lumen-memory` ni `lumen-auto`.
3. Añadir SSE real y `x_lumen` en streaming.
4. Migrar documentos RAG antiguos a `workspace`.
