# Spike F1 — servidor LLM del nodo: RESULTADOS (20-sep-2026)

**Estado: ✅ F1 (spike local en el PC) COMPLETO.** Código: `llm_call_sync` (lumen-protocol) +
`mvm-nas --serve`. **Free-only** (decisión de Gonzalo, 20-sep) — sin rescate a DeepSeek.

## Qué se probó (en el PC, con la cadena REAL de 7 modelos de nodo-a)

| Prueba | Resultado |
|---|---|
| `GET /health` sin token | 200 · identidad + versión + uptime |
| `GET /v1/models` sin token | **401** ✓ (auth enforced) |
| `GET /v1/models` con token | cadena 7 modelos + aliases `lumen-auto` / `lumen-free` |
| `POST /v1/chat/completions` | **200 · 1.997 ms** · ganador `nex-agi/nex-n2.5-pro:free` · `via=free` |
| `stream:true` (SSE) | 200 · chunk + finish + `[DONE]` |
| `GET /v1/stats` | contrato completo (cadena · router/err · uso con cliente · recurso) |
| Backpressure 5 en paralelo | **`[200,200,200,200,429]`** — cap 4 exacto |
| Cadena con modelo inválido | **502** · `attempts[error_kind=http]` · contadores `err.http=1`, `free.fail=1` ✓ |
| **E2E Hermes real** (`hermes chat -q -m lumen-auto --provider custom:llmsrv -Q`) | **EXIT=0 · respuesta «E2E ok»** · sesión `20260920_184546_4938a8` |

Routing verificado en log: `[llmsrv] chat → nex-agi/nex-n2.5-pro:free · 1 intento(s)` — primer
modelo de la cadena, sin fallos, stats a `^ROUTER` + uso a `^LLMUSE` (cliente `anon`; el CLI de
Hermes no manda `X-LLM-Client` aún).

## Cómo se arranca (PC)

```bash
bash ~/AppData/Local/hermes/scripts/_llmsrv_start.sh   # carga OPENROUTER_API_KEY del .env
# → [llmsrv] http://127.0.0.1:8140 · nodo «…» · free-only · cap 4
```

Provider de Hermes (config.yaml, esquema MODERNO `providers:`):
```yaml
providers:
  llmsrv:
    base_url: http://127.0.0.1:8140/v1
    api_key: <LUMEN_LLM_TOKEN>
```
Uso: `hermes chat -q "…" -m lumen-auto --provider custom:llmsrv -Q`

⚠️ **Pitfall anotado**: `custom_providers:` (legacy) debe ser **LISTA**; el esquema moderno es
`providers:` (dict keyed). Poner un dict en `custom_providers` → «Unknown provider 'custom:X'»
(doctor lo marca como ERROR). Migrado a `providers.llmsrv` ✓.

## Pendiente (siguiente paso, cuando Gonzalo diga)

1. **Deploy a nodos**: nodo-a (ya tiene `OPENROUTER_API_KEY` y LMDB) → A. + watchdog `/health`.
2. **F1.5**: passthrough `tools`/`tool_calls` (uso agéntico pleno de Hermes), SSE real,
   `/health?ready=1`.
3. **Panel**: `/v1/stats` ya emite el contrato por nodo (tarjeta por nodo cuando haya 2-3).

## Deploy a nodo-a — ✅ (20-sep-2026, misma fecha)

- Binario armv7 `2ac0fb95…` desplegado; servidor vivo: **`http://10.0.0.14:8140`**
  (LAN, free-only, pidfile `logs/llmsrv.pid`). Launcher `nodo-a/llmsrv_launch.sh` + token
  `nodo-a/llmsrv.key` (chmod 600).
- **Autoconfiguración de keys** (fix del deploy): `--serve` lee `^CONFIG("llm_key_<proveedor>")`
  si el env está vacío — MISMO patrón que `llm_fork` (host.rs:2210). En nodo-a:
  `llm_key_openrouter` + `llm_key_deepseek` en su PDB (¡la clave estába EN LA PDB, no en el env!).
- Verificado LAN desde el PC: health 30 ms · 401 sin token · chat **«nodo-a ok» en 3,3 s** ·
  stats vivas (`free.ok` compartido con %MR; `filas` subiendo con el runner — **LMDB
  multi-proceso en producción**: serve + runner escriben a la vez).
- **E2E Hermes real contra nodo-a**: `hermes chat -m lumen-auto --provider custom:nodo-a -Q`
  → `EXIT=0` · «nodo-a ok». Provider en config.yaml (`providers.nodo-a`,
  `api_key: ${LUMEN_LLM_TOKEN_nodo-a}` desde `.env`/`secrets.env`).
- **Watchdog**: `watchdog_infra.py` → servicio `llmsrv_nodo-a` (health :8140 + relanzado SSH).
- Pendiente: nodo **A** (SQLite — ojo retries «database is locked»).

## F1.5 — Passthrough de `tools`/`tool_calls` — ✅ (21-sep-2026)

Código: `llm_call_sync_json` (lumen-protocol, protocolo OpenAI ÍNTEGRO) + serve.rs v2. Verificado
en nodo-a:

| Test | Resultado |
|---|---|
| Chat plano (regresión) | 200 · sin cambios |
| Tools (`get_time`) | **`finish_reason: tool_calls`** · función pedida ✓ |
| Multi-turno (tool result) | «Son las 09:30 UTC.» — ciclo cerrado ✓ |
| SSE | relay fiel (incluye `reasoning` extra del upstream) |
| **E2E Hermes agéntico** | `hermes chat` → tool `pwd` ejecutada vía free → salida real `/c/Users/gonzalo` · EXIT=0 |

- Los mensajes viajan **tal cual** (multi-turno, assistant con `tool_calls`, rol `tool`); los
  ajustes estándar (`tools`, `tool_choice`, `temperature`, `top_p`, `max_tokens`, `stop`) se
  reenvían. Respuesta relayada íntegra: `message` + `finish_reason` + `usage`.
- **Deadline-aware**: presupuesto total de cadena 150 s por petición (`DEADLINE_MS`); intento
  extra se contabiliza como `err.deadline`.
- Vacío = `content` vacío **y** sin `tool_calls` → siguiente modelo (los free no se tragan).
- Binario nodo-a: `e0eed7ec…` (pid nuevo, keys `^CONFIG` autoconfig).
