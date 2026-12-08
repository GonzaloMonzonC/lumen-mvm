# 05 · Evaluación free nativa en nodo-a — diseño consolidado v1 (21-sep-2026)

**Estado:** 🟡 v1 consolidada — pendiente de las 3 decisiones de Gonzalo (§11).
**Base:** `04-evalfree-semilla.md` + rondas Zalo (1 + cruzada) / Campo + verificaciones medidas.

## 0. Verificaciones medidas (base del diseño)

| Hecho | Evidencia |
|---|---|
| `$HOROLOG` **funciona** en nodo-a | `$H=$HOROLOG=67833,70724` (21-sep) — el pitfall antiguo quedó resuelto; **ventanas y pacing en M viables** |
| `llm:fork`/`await`/`all`/`cancel`/`chain` existen | `vm.rs:2246+` — pool de 4 workers (`LlmThreadPool`) |
| `H`/`HANG` soportado por el parser | `vm.rs:2927/2973` — pacing en M sin reloj externo |
| LMDB multi-proceso funciona | serve + runner escribiendo a la vez, verificado en vivo (21-sep) |
| Jobs `^CRON` corriendo en nodo-a | latido/cronica/ml/oido/salud 5/5 ok (estreno) |
| Límite real de uso free | la cuenta ya hace >200 llamadas free/día; límite práctico = **20 req/min** |

## 1. Principios

1. **Free-first de verdad**: el trabajo lo hacen los modelos gratuitos de nodo-a; DeepSeek solo por
   excepción justificada y registrada (§9).
2. **Determinista > juez LLM**: la batería se puntúa con criterios verificables en M (sin coste, sin
   confabulación de un juez).
3. **M-native**: la lógica vive en routines M del nodo; el PC solo dispara/supervisa.
4. **Reanudable**: todo por rondas y slots idempotentes (cortes de luz/ventana → continúa).
5. **Guardas sagradas**: cadena con mín 3 vivos; PREF manda; nada de aplicar sin confianza (r≥2).

## 2. Arquitectura (flujo)

```
[nodo-a] %LDISC  —(1) descubrir→  ^LEVAL("cand",id)=pendiente
   ↓
[nodo-a] %LEVAL  —(2) rondas nocturnas: batería B1-B6 por forks (4.v.) + pacing 20/min
   ↓                ^LEVAL("cand",id,"r",k,…) + score + firma + TTL
[nodo-a] %LAPL   —(3) ordenar ^LLMFREE (PREF→score) + reporte v2 al registro
   ↓
[PC] curador delgado —(4) lee veredicto firmado → aplica al registro público + avisa a A
```

**Gobernanza (Zalo, ronda cruzada)**: `^LEVAL` lo escribe **solo** el job de nodo-a (un escritor
lógico por clave); el curador-PC **no re-evalúa** — aplica. Veredictos firmados (batería+versión) y
**TTL**; en conflicto gana el más reciente con la misma firma. Overrides visibles en el registro.

## 3. Descubrimiento — `%LDISC`

- Device nuevo **`$DEVICE("llm:free")`** (~30 líneas Rust; reutiliza minreq+serde del árbol):
  GET `https://openrouter.ai/api/v1/models` (UA navegador) → filtra `pricing.prompt=="0" &&
  pricing.completion=="0"` → devuelve `"id1|id2|…"`.
- URL y filtro en `^CONFIG("llm_models_url")` / `^CONFIG("llm_models_filtro")` (cambiar fuente sin código).
- `%LDISC`: lista → altas nuevas (`^LEVAL("cand",id,"visto")=$P($H,",",1)`, estado `pendiente`) →
  poda de desaparecidos (>30 días sin estar en la lista → `descartado`).
- Extensible a más fuentes en F4: `^PROV(n)=url_models;url_chat;key_env;tipo`.

## 4. Batería de evaluación v2 — determinista

| id | Prueba | Criterio en M | Pts |
|---|---|---|---|
| B1 | VIVO | responde, no vacío, no `LLM_ERROR`/`HTTP`; **reintento ×3** (vacío ~40%); cuenta intentos | 2 |
| B2 | RIGOR | «7*6=» → contiene `42` | 1 |
| B3 | CÓDIGO | «¿qué imprime `print('hola'[::-1])`?» → contiene `aloh` | 1 |
| B4 | TOOLS | tool `get_time` → `finish_reason: tool_calls` + función correcta | 2 |
| B5 | JSON | «SOLO: {"ok":true}» → contiene `{"ok":true}` | 1 |
| B6 | ESPAÑOL | definición en 2 frases → 40–800 chars | 1 |

- B2–B6 solo si B1 vivo. `pts_ronda` = suma (máx 8).
- **B4 vía device `llm:probe`** (~40 líneas; reutiliza `llm_call_sync_json`) → devuelve `TC:<fn>`
  cuando hay tool_calls, o el content truncado. (Zalo: sin él, el test de tools no se puede hacer
  bien en M — el recorte de Campo se descartó con este argumento.)
- **Batería versionada**: `^LEVAL("bateria")="v2"` + `^LEVAL("firma")` = hash FNV-1a corto de
  (versión+prompts+criterios). Cambiar la batería → nueva firma → TTL de scores viejos.

## 5. Estado y rondas — `^LEVAL`

```
^LEVAL("bateria")="v2"  ·  ^LEVAL("firma")="<fnv8>"  ·  ^LEVAL("ronda")=N  ·  ^LEVAL("ult")=$H
^LEVAL("cand",<id>,"visto")=67833                    ; fecha de alta
^LEVAL("cand",<id>,"estado")=pendiente|r1|r2|puntuado|descartado
^LEVAL("cand",<id>,"r",<k>,"ok")=0|1  ·  "pts"=0..8  ·  "ms"=p50  ·  "int"=n
^LEVAL("score",<id>)=0..10  ·  ^LEVAL("score",<id>,"t")=fecha (TTL 14 días)
^LEVAL("presu",<fecha>)=llamadas_usadas                ; presupuesto del día
```

- **R configurable** (`^LEVAL("rondas")`): humo **R=2** (Zalo/Campo), default 2, subible a 3.
  Rondas 2+ cortas (B1+B2+B4) si ronda 1 floja (ahorro).
- **Reanudable**: slots idempotentes por (candidato, ronda); un corte a mitad no pierde nada.
- **Ventana**: job `^CRON("eval", …)` con auto-gate a **03:00–06:30** (`$H` — verificado) +
  **presupuesto ≤300 llamadas/día**. Fallback: poke del PC (`D ^%LEVAL("run")` por SSH, nohup).

## 6. Paralelismo y ritmo

- Lotes de **4 forks** (`llm:fork` → `llm:all`), 4 en vuelo máx (pool actual).
- **Pacing M con `H`**: entre lotes, espera hasta el siguiente hueco del **token bucket 18/min**
  (margen sobre el límite de 20). Nada de ráfagas a pelo (Zalo).
- Contención con el gateway/serve: la ventana nocturna + pool compartido lo mantiene frío;
  si un lote coincide con tráfico de Hermes, el pacing cede (el bucket es global).

## 7. Puntuación y orden

- `score` = media de `pts_ronda` (últimas ≤2) ×10/8 − pen_latencia − pen_reintentos
  - pen_latencia = min(p50_ms/5000, 1)  (p50 ≥5 s → −1)
  - pen_reintentos = 0.25 × rondas con `int`>1
- **Orden `^LLMFREE`**: PREF pins (vivos, política humana) → resto por `score` desc, `ms` asc →
  máx 7, mín 3 (**guarda sagrada**). El score **no toca los pins** (Zalo); bandera informativa
  «sin_pin» = posición sin pins (observabilidad).
- **Aplicación con confianza**: solo candidatos con r≥2; jamás degradar la cadena por debajo de
  mín 3 vivos.

## 8. Reporte y registro (v2)

- Payload: `{origen:"nodo:nodo-a", cadena:[…], pruebas:[{m,ok,ms,pts,score,r,int}], nota,
  version:"evalfree-v2", firma:"<fnv8>"}` → `POST /reporte` con `X-LLM-Token` (ya en `^CONFIG`).
- El registro mantiene su guarda (solo `curador-pc` fija la cadena pública) — **ahora el curador
  aplica el veredicto de nodo-a** (delgado: lee, valida firma/TTL, publica); sin datos frescos de
  nodo-a, mantiene la cadena intacta.

## 9. Política DeepSeek — **decisión Gonzalo (21-sep): DS SOLO si TODO falla**

- Batería: **NUNCA DS** (es determinista — no hay nada que pueda «fallar» que DS arregle).
- **Regla única**: DeepSeek entra **solo como último recurso absoluto** cuando *todo* lo free ha
  fallado y la operación lo justifica (mismo espíritu que el rescate de `%MR`: gate
  `^LLMSRV("paid")=1` + `paid_daily_max` + motivo registrado en `^LLMUSE`).
- Desempates de score y validaciones de batería: **también free** (el diseño es determinista;
  si hay empate, decide `ms` — no se gasta por un desempate).
- **Gasto esperado ≈ 0 €.**

## 10. Fases y criterios de éxito

| F | Contenido | Criterio verificable |
|---|---|---|
| **F1** | Devices `llm:free`+`llm:probe` · `%LDISC` · esquema `^LEVAL` | `D ^%LDISC` lista los free de OpenRouter **sin PC** |
| **F2** | `%LEVAL` (batería+rondas) · pacing · `^CRON` nocturno | 1 noche → 12 candidatos con R=2, reanudable, coste $0, intentos contados |
| **F3** | `%LAPL` (score→cadena) · reporte v2 · curador delgado | 48 h sin PC → reorden por score + registro al día |
| **F4** | Multi-fuente (`^PROV`) · panel (`/v1/stats`+`^LEVAL`) | 2ª fuente integrada; panel con tarjeta por nodo |

- Verificación previa a F3 en **A**: SQLite → `busy-retry` antes de escribir `^LEVAL`.

## 11. Decisiones para Gonzalo 🟢⏸️🔴

1. **Autoridad**: nodo-a decide el orden (firma+TTL); curador-PC pasa a **aplicador delgado** del
   registro. *(Recomendado por Zalo; riesgo de doble verdad resuelto con escritor único.)*
2. **Arranque**: construyo **F1+F2** ya (devices + descubrimiento + batería + rondas nocturnas) —
   es el corazón del sistema y es autocontenido.
3. **DS**: política de gasto = **cero DS** salvo (a) desempate borderline y (b) validación de
   batería nueva — con gate `^LLMSRV("paid")` y motivo registrado.

## 12. Riesgos vivos

- Vacío ~40% → reintentos ×3 contados (B1) + nunca tragar vacío.
- 20 req/min → token bucket 18/min + cola con backoff.
- Contención del pool con el gateway → ventana nocturna + bucket global.
- Staleness del runner tras cambiar rutinas → reiniciar runner (watchdog cubre ≤5 min).
- A (SQLite) → busy-retry antes de escribir.
- Tom no participó (gap documentado); queda como revisor del spike F2.
