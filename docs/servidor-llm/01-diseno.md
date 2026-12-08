# Servidor LLM MVM — diseño consolidado (task_206)

**v1 · 20-sep-2026 · estado: diseño original; implementación actual: `README.md` de esta carpeta.**
Debate completo y voces del equipo: `00-debate.md`. Implementación: spike F1 tras validación.

> **Nota 2026-12-04 (código real):** `lumen-auto` intenta DeepSeek **flash** primero y,
> si falla, sigue con `^LLMFREE`. `lumen-free` va solo a la cadena free; `lumen-ds` va
> solo a flash y `lumen-ds-pro` solo a `deepseek-v4-pro` (opt-in explícito, más caro).
> `lumen-memory` = auto + memoria. La memoria se activa en cualquier alias con
> `X-Lumen-Memory: 1` o `"memory": true`. `lumen-fast` sigue en 502.
> Ver [`08-aliases-permisos.md`](08-aliases-permisos.md) y el diseño de
> [`09-keys-roles-presupuestos.md`](09-keys-roles-presupuestos.md).

## 0. Resumen

Cada nodo MVM (`mvm-nas`) puede arrancar un **gateway LLM OpenAI-compatible** (`--serve`):
expone `/v1/models` + `/v1/chat/completions` y enruta cada petición por la **cadena free**
(`^LLMFREE`, misma semántica que `%MR`) con **rescate DeepSeek v4-flash**. El nodo **no
infiere** — proxya con las API keys que ya guarda (segmentación por nodo ✓). Primer
consumidor: **el propio Hermes** (provider custom → agentes/crons a $0); segundo: **el panel
de nodos** (vía `/v1/stats`). Petición de Gonzalo: *«de ahí saldrán temas para el panel de
modelos Free q a fin de cuentas sería un dashboard para monitorizar bien cada nodo»* — el
servidor define QUÉ es observable; el panel lo pinta después.

## 1. Alcance — qué es y qué NO es

**Es (F1):** endpoint de inferencia LAN por nodo · ruteo free-first con contabilidad y
reintentos · auth Bearer · stats unificados · Rust std (std::net + serde_json/minreq ya en el
árbol, 0 deps pesadas nuevas).

**NO es (vetado en debate):**
- ❌ Inferencia local en el nodo (el nodo solo proxya; el tier `local` es para el nodo-PC, F3).
- ❌ Orquestación/failover multi-nodo en F1 (eso es F2).
- ❌ Caché de respuestas LLM sin opt-in.
- ❌ Keys o tokens en `/v1/stats`.
- ❌ TLS/auth compleja en F1 (LAN + Bearer; TLS por el túnel existente cuando toque salir).
- ❌ HTTP dentro del lock de la PDB (el lock solo en secciones µs-ms; el HTTP va fuera).
- ❌ «Vacío = éxito»: el proveedor free devuelve **vacío ~40 % sin error** (medido) → se
  contabiliza como fallo y se itera; jamás se devuelve/persiste un vacío como bueno.

## 2. Arquitectura

```
cliente (Hermes / scripts / productos / nodos)
  │  POST /v1/chat/completions   (Authorization: Bearer)
  ▼
mvm-nas --serve   (proceso dedicado; hilo por petición; cap 4 in-flight → 429)
  ├─ snapshot ^LLMFREE(1..N)            ← sección crítica corta
  ├─ por modelo EN ORDEN: llm_http_call("openrouter", m)   ← FUERA del lock
  │    fallo (net/http/empty/business) → siguiente modelo
  ├─ rescate deepseek-v4-flash (si ^LLMSRV("paid")=1 y queda presupuesto diario)
  └─ contabilidad: ^ROUTER(stats) [compartido con %MR] + ^LLMUSE(fecha,cliente,modelo)
  ▼
respuesta OpenAI  (stream:true → SSE de un evento + [DONE] en F1; token a token = F2)
```

Componentes: modo `--serve` de mvm-nas · ruta HTTP de `do_llm_call` (host.rs:183) extraída a
fn compartida con el device `llm:call` · `serde_json` (ya en el árbol) para parseo/emisión ·
store con secciones críticas (LMDB multi-proceso con retry-busy; SQLite con retry «locked»).

## 3. Endpoints (especificación F1)

### GET /v1/models
```json
{"object":"list","data":[
 {"id":"nex-agi/nex-n2.5-pro:free","object":"model","owned_by":"openrouter"},
 {"id":"lumen-auto","object":"model","owned_by":"mvm"},
 {"id":"lumen-free","object":"model","owned_by":"mvm"},
 {"id":"lumen-memory","object":"model","owned_by":"mvm"},
 {"id":"lumen-ds","object":"model","owned_by":"mvm"},
 {"id":"lumen-ds-pro","object":"model","owned_by":"mvm"},
 {"id":"lumen-fast","object":"model","owned_by":"mvm"}
]}
```

### POST /v1/chat/completions
Request OpenAI estándar: `{model, messages:[{role,content}], stream?, max_tokens?, temperature?}`.
- `lumen-auto` (default si falta `model`) → **DS primero**; si falla o no hay key,
  cadena free. `lumen-free` → solo cadena free.
- id concreto de la cadena → se intenta **primero** ese, luego el resto de la cadena.
- `lumen-free` → solo cadena; si todo falla → 502 con `attempts`.
- `lumen-memory` → `lumen-auto` + RAG de `^RAG` + historial por `X-Lumen-Session`.
  La memoria también se puede activar en `lumen-free` o `lumen-ds` con
  `X-Lumen-Memory: 1` o `"memory": true` (ver
  [`07-lumen-memory.md`](07-lumen-memory.md)).
- `lumen-ds` → DeepSeek **flash** directo, fijo. No usa la cadena free. Ver
  [`08-aliases-permisos.md`](08-aliases-permisos.md).
- `lumen-ds-pro` → DeepSeek **v4-pro** directo; solo se usa si el cliente lo pide
  explícitamente (más caro).
- `lumen-fast` → 502 (free-only); ver la nota de aliases.
- id desconocido → **se acepta y se mapea a `lumen-auto`** (compat Hermes: jamás 400 por un id
  desconocido; el id pedido se registra en `x_mvm` y stats). `400` solo para JSON malformado.
- **`tools`/`tool_choice`**: F1 los ignora (documentado); **passthrough de `tools`/`tool_calls` =
  F1.5 obligatorio antes del uso AGÉNTICO de Hermes** (§12).
- `stream:true` → SSE: un evento `data:` con el texto + `data: [DONE]` (F1).
- Respuesta espejo OpenAI (`choices[0].message.content`, `model` = modelo ganador real,
  `usage` estimado chars/4, campo aditivo `x_mvm:{via,attempts,ms}` — no rompe clientes).
- Errores: **401** sin Bearer · **400** JSON malformado · **413** body >4 MB · **429** saturado
  o presupuesto agotado (**con `Retry-After`**) · **502** cadena+rescate fallidos, con detalle
  `attempts` honesto (fix Lisa: si el rescate cae por saldo/402, se surfacea tal cual).

### GET /health
`{ok, nodo, version, uptime_s}` — para el watchdog.

### GET /v1/stats  ← **el contrato del panel**
```json
{
 "nodo":"nodo-a","version":"…","uptime_s":12345,"salud":"ok",
 "cadena":{"n":7,"actualizada":"2026-09-20T07:02","modelos":["…","…"]},
 "router":{"stats":{"free":{"ok":225,"fail":138},"deepseek":{"ok":12},
           "err":{"net":3,"http":1,"empty":96,"business":2}, "<modelo>":{"ok":…}},
           "ultima":{"via":"free","cuando":"67833,55776"}},
 "uso":{"hoy":{"llamadas":14,"por_cliente":{"hermes":9,"oido":5},
        "por_modelo":{…},"chars_out":51234},"7d":[…]},
 "recurso":{"rss_kb":3300,"pdb":"mini-pdb.lmdb","filas":9937}
}
```

## 4. Ruteo (algoritmo exacto)

1. Snapshot de `^LLMFREE(1..N)` (sección crítica corta; si vacío → seed del default como %MR).
2. Por modelo EN ORDEN: `llm_http_call("openrouter", m, prompt, system, timeout_m=60s)`.
   - **Éxito** = respuesta no vacía, `len >= min_len` (config, def 1) y sin prefijos de error.
   - **Taxonomía de fallo** (fix Zalo): `net` (timeout/conexión) · `http` (status≠200) ·
     `empty` (200 con cuerpo vacío — el 40 %) · `business` (`LLM_ERROR`). Contadores por clase
     en `^ROUTER("stats","err",clase)`; ok/fail por modelo como hoy.
   - **Presupuesto total de petición** (def 150 s) — agotado → se para y se responde con lo que haya.
3. Sin éxito free → **rescate** `deepseek-v4-flash` (90 s) si `^LLMSRV("paid")=1` y queda
   presupuesto diario (`paid_daily_max`, def conservador); si no → 502 con `attempts`.
   **DECISIÓN GONZALO (20-sep): free-only hasta F2** — el rescate queda IMPLEMENTADO pero
   APAGADO por defecto (`^LLMSRV("paid")=0`); `lumen-fast` devuelve 502 «paid desactivado
   (F2)» mientras. Así el spike mide la cadena free en solitario.
4. Contabilidad: **mismas claves** `^ROUTER("stats",…)` que escribe `%MR` (una sola fuente;
   el chat humano, el gateway y los jobs comparten foto) + `^ROUTER("ultima",…)` con la misma
   semántica. `^LLMUSE(fecha, cliente, modelo)` += llamadas/chars/ms.
5. **Retención `^LLMUSE`: 90 días** — poda diaria (fix Zalo: nada sin rotación).

## 5. Concurrencia y backpressure

- Hilo por petición, **cap N=4 in-flight** (config) → por encima: **429** inmediato (sin cola
  ilimitada). Los LLM tardan 2–26 s: el hilo duerme en red, no en CPU.
- PDB: snapshot/stats en secciones críticas cortas; LMDB multi-proceso con retry-busy (patrón
  del runner); nodos SQLite: retry corto sobre «database is locked».
- Nunca HTTP dentro del lock (veto Zalo).

## 6. Seguridad

- `Authorization: Bearer <token>` por nodo (env `LUMEN_LLM_TOKEN`; **no** en PDB, **no** en logs).
- Comparación constant-time; 401 uniforme.
- `/v1/stats` sin keys/tokens/prompts — solo métricas y contadores.

## 7. Operación

- `mvm-nas --serve [--port 8140]` — proceso dedicado (runner `--cron` y consola no se tocan).
- Deploy: **PC (dev) → nodo-a → A**. Watchdog: check `/health` (F1.5). Rollback: matar proceso.
- Logs `logs/llmsrv.log` (rotación diaria; sin prompts por defecto).

## 8. Fases y criterios de éxito

**F1 — spike (1 sesión, tras validación):**
1. Hermes (PC) como provider custom contra `http://127.0.0.1:8140/v1` → conversación E2E con `via=free`.
2. Overhead gateway medible (target <300 ms sobre llamada directa LAN).
3. Sin token → 401 · con token → 200.
4. Nodo sin degradación: runner/latido `ok`, RSS estable (antes/después).
5. Fallos free contabilizados (forzar vacío → aparece en stats, no se traga).
6. `stream:true` verificado contra Hermes real — si no traga el SSE de un evento, SSE real sube a F1.

**F2:** SSE token a token · failover multi-nodo (peers) · reporte de uso al registro (extensión
`/reporte`) · adapter Ollama `/api/chat`.
**F3:** **Lumen@Home** — TLS por gateway/túnel, cuotas por consumidor, provider `local` en la cadena.

## 9. Temas para el panel (lo que este server hace observable)

Con `/v1/stats` por nodo, el panel pinta **una tarjeta por nodo**: estado · cadena vigente y su
fecha · modelos ok/fail (^ROUTER) · uso/día por cliente y modelo (^LLMUSE) · recursos
(RSS/filas). Es la MISMA foto que ya alimenta la cadena free + el uso nuevo real — el panel no
necesita infraestructura nueva, solo consumir endpoints. (Diseño del panel = tras validar F1.)

## 10. Lagunas → resoluciones

| Laguna | Resolución |
|---|---|
| Timeout/presupuesto por modelo (Zalo) | §4: timeout por modelo + presupuesto total 150 s |
| `^LLMUSE` sin rotación (Zalo) | retención 90 días + poda diaria |
| Sin límite de concurrencia (Zalo) | cap 4 + 429 sin cola ilimitada |
| Fallo enmascara causa (Zalo) | taxonomía net/http/empty/business en stats |
| SSE 1-evento rompe clients estrictos (Zalo) | criterio F1 #6 lo verifica contra Hermes real |
| Contención `^ROUTER` hot (Zalo) | separar ^ROUTER (ruta) de ^LLMUSE (uso); escrituras pequeñas |
| Rescate DS sin saldo (Lisa) | 502 honesto con `attempts`; presupuesto paid configurable |
| Tom no disponible (2 intentos) | ángulo de implementación cubierto en esta síntesis; validación operativa en el spike |

_(Lagunas de la ronda destructiva Smith: anexo abajo cuando llegue.)_

## 11. Decisiones para Gonzalo (validación)

1. **Rescate DeepSeek**: ¿activado por defecto con presupuesto diario (paridad con %MR) o
   free-only hasta F2? — recomendación: paridad + presupuesto conservador.
2. Puerto **8140** y nombre del modo `--serve` — ¿ok?
3. ¿Spike F1 en el próximo hueco (PC primero, E2E con Hermes de consumidor)?

## 12. Anexo — ronda destructiva Smith (parcial: asesor porto) · integrado

Hallazgos VÁLIDOS del job `smith_1` (caza de lagunas), ya incorporados arriba:
1. **Tools/function calling**: el Hermes agéntico llama con `tools` — sin passthrough de
   `tools`/`tool_calls` el uso agéntico NO funciona → **F1.5 obligatorio** (criterio §8 #7).
2. **Deadline-aware por intento**: cada intento con `min(timeout_modelo, restante_del_presupuesto)`
   — evita que la cadena free se coma el tiempo del rescate (§4).
3. **Errores no reintentables**: 401/403 upstream (key inválida) → **cortar la cadena** y marcarlo,
   no seguir modelo a modelo quemando tiempo (§4).
4. **429 con `Retry-After`** (+ jitter en clientes que reintenten) — §3.
5. **Bind seguro**: por defecto 127.0.0.1 o interfaz LAN explícita (`--bind`), nunca 0.0.0.0
   abierto — §7.
6. **/health readiness** (`?ready=1` ¿hubo éxito reciente en la cadena?) — F1.5.
7. **`model` arbitrario** → aceptar y mapear (no 400) — §3.

Descartados por ya cubiertos o no aplicar: comparación constant-time (§6 ✓), retención `^LLMUSE`
(§4 ✓), keys fuera de la PDB (env ✓), «deepseek-v4-flash» (**nombre verificado contra la API real
el 10-sep** — skill `llm-router`; el fallback único sí queda anotado como robustez F2).
Nota: el resto del partial era cadena-de-pensamiento interna del asesor; el cierre completo de
Smith (síntesis de 3 dominios) se anexará aquí si aporta algo nuevo.
