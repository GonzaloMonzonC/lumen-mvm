# 04 · Evaluación free nativa en nodo-a — semilla de diseño (21-sep-2026)

**Autor:** Hermes · **Estado:** 🟡 semilla → consulta a voces → consolidar en `05-diseno-evalfree.md`

## Objetivo

Que **nodo-a** (su MVM, sus modelos gratuitos) sea quien:
1. **DESCUBRA** los modelos free (OpenRouter hoy; más fuentes después).
2. Los **EVALÚE a fondo** con batería propia, en **rondas reanudables** (M).
3. Los **pruebe, puntúe y ordene** con criterio, reportando al registro.
4. **Sin gasto**: los propios free hacen el trabajo; **DeepSeek solo si algo lo justifica** (gate + presupuesto + motivo registrado).

El curador-PC (Python) pasa a **aplicador delgado** del veredicto del nodo; Hermes solo supervisa.

## Estado actual (piezas reales)

| Pieza | Qué hace hoy | Limitación |
|---|---|---|
| `_llmfree_curate.py` (PC, 07:00) | Descubre (`/api/v1/models`, pricing 0/0, nuevos primero), prueba P1-P3 (0-4 pts), fija cadena en registro+nodos | Una llamada SSH por modelo (proceso one-shot **por prueba**), secuencial, batería ligera, depende del PC |
| `%ME` (nodos, c/12h) | Liveness de la cadena + aplica orden curado + opina al registro | Solo liveness |
| Registro central | Fuente pública de la cadena; solo el curador fija (guarda ≥3) | — |
| **MVM nodo-a** | `http:get/post` (JSON estructurado), `llm:call` sync, **`llm:fork`/`await`/`all`/`cancel`/`chain`** (pool 4 workers), `^CRON` operativo, LMDB multi-proceso | Sin routines de evaluación todavía |

## Diseño propuesto (a debatir)

### A. Descubrimiento
- **URL**: `https://openrouter.ai/api/v1/models` (pública) + UA de navegador.
  Filtro free: `pricing.prompt=="0" && pricing.completion=="0"`. Orden: `created` desc.
- **Cómo**: device Rust nuevo **`$DEVICE("llm:free")`** → `"id1|id2|…"` (serde ya está en el
  árbol; evita parsear 2 MB de JSON en M). URL/filtro configurables en `^CONFIG`.
  Alternativa M puro (frágil ante campos reordenados) — se documenta y se descarta.
- Extensible: `^PROV(n, url_models, url_chat, key_env)` para futuras fuentes (F4).

### B. Batería de evaluación v2 — **determinista, sin juez LLM** (→ sin coste)

| id | Prueba | Criterio determinista | Pts |
|---|---|---|---|
| B1 | VIVO | responde; ni vacío ni `LLM_ERROR`/`HTTP` (reintento ×3 anti-vacío ~40%) | 2 |
| B2 | RIGOR | «7*6=…» → contiene `42` | 1 |
| B3 | CÓDIGO | «¿qué imprime `print('hola'[::-1])`?» → contiene `aloh` | 1 |
| B4 | TOOLS | prompt con tool `get_time` → `finish_reason: tool_calls` + función correcta | 2 |
| B5 | JSON | «SOLO: {"ok":true}» → contiene `{"ok":true}` | 1 |
| B6 | ESPAÑOL | definición en 2 frases → 40–800 chars | 1 |

Score 0–8 + latencia p50 + % reintentos. Batería versionada en `^LEVAL("bateria")`.
- B4 necesita detección de `tool_calls` en el MVM → device pequeño **`llm:probe`**
  (reutiliza `llm_call_sync_json`; devuelve `TC:nombre|…` o el content).

### C. Rondas y estado (`^LEVAL`)
- **R=3 rondas** en noches distintas por candidato nuevo (media móvil anti-varianza);
  rondas 2-3 cortas (B1+B2+B4) si el score inicial es bajo → ahorro de llamadas.
- Esquema: `^LEVAL("cand",id,"estado")=pendiente|r1|r2|r3|puntuado|descartado` ·
  `^LEVAL("cand",id,"r",k,"pts"|"ms"|"intentos")` · `^LEVAL("score",id)` ·
  `^LEVAL("ronda")` · `^LEVAL("bateria")="v2"`.
- **Reanudable**: corte a mitad → continúa en la siguiente ventana (slots idempotentes).
- Programación: `^CRON("eval")` ventana nocturna (03:00–06:00) + disparo manual.

### D. Paralelismo y ritmo
- `llm:fork` ×4 (pool) + `llm:all` → 4 en vuelo; batches espaciados por el **límite
  OpenRouter de 20 req/min** (medido como real: la cuenta ya hace >200 free/día).
- Pacing: si MVM soporta `H` (hang, pendiente de verificar) → `H 12` entre batches
  (4 calls/12 s = 20/min). Si no → token-bucket en el pool Rust (`^CONFIG("llm_pace_ms")`).
- Presupuesto/ventana: **≤300 llamadas/noche** (config) — sobra para 12 candidatos × batería × 3 rondas.

### E. Puntuación, orden y guardas
- `score` compuesto (pesos en consulta): corrección B1–B6 + bonus tools − penalización
  latencia (p50) − penalización reintentos.
- Orden `^LLMFREE`: **PREF pins** (probados a fuego, si vivos) → resto por `score` desc, `ms` asc
  → máx 7, mín 3 (**guarda sagrada**).
- Aplicación: el nodo aplica su propio orden solo con confianza (r≥2) — **decisión abierta**.
- Reporte: payload v2 `{origen, cadena, pruebas:[{m,ok,ms,pts,score,r}], nota, version:"evalfree-v2"}`
  (compatible con el endpoint actual).

### F. Política DeepSeek (gasto solo justificado)
- Batería: **NUNCA** DS (es determinista).
- DS permitido solo: (a) desempate juez top-2 ante empate real (≤1/semana);
  (b) informe mensual narrado (1/mes); (c) research web si el free falla ×2.
- Gate: `^LLMSRV("paid")=1` + `paid_daily_max` + motivo registrado en `^LLMUSE`.
  **Gasto esperado: ~0 €.**
- Camino intermedio ya disponible: los crons de Hermes que hoy usan DS (p.ej. research)
  pueden pasar a `custom:nodo-a` (free) con fallback DS.

### G. Fases
| F | Contenido | Criterio de éxito |
|---|---|---|
| F1 | Devices (`llm:free`, `llm:probe`) + `%LLMDISC` + esquemas `^LEVAL` | nodo-a lista los free de OpenRouter **por sí solo** (M, sin PC) |
| F2 | Batería v2 + rondas + pacing + `^CRON` nocturno | 1 ronda nocturna completa (12 candidatos), reanudable, $0 |
| F3 | Score→orden + reporte v2 + curador-PC demoted | Cadena actualizada 48 h sin intervención del PC |
| F4 | Multi-fuente (`^PROV`) + panel (`/v1/stats` + `^LEVAL`) | 2ª fuente integrada |

### H. Riesgos / pitfalls heredados
- Vacío ~40% del free → reintentos contados (B1). Nunca tragarse un vacío.
- 20 req/min → pacing obligatorio (nada de ráfagas).
- `$HOROLOG=0` en nodos (si sigue) → pacing por `H` o en Rust, nunca por reloj M.
- Single-writer: LMDB aguanta multi-proceso; en **A (SQLite)** añadir busy-retry antes de escribir.
- Staleness del runner tras cambiar rutinas → reiniciar runner.
- Envíos largos al nodo → fichero + verificación en destino.

## Voces (ronda 21-sep-2026)

### Zalo 🧙 (ronda 1, 12,3 s)
1. **Doble autoridad**: riesgo real (dos verdades sobre el mismo pool). Fix: **escritor único** —
   `^LEVAL` lo escribe solo nodo-a; curador-PC baja a **aplicador delgado** (lee y aplica, no
   re-evalúa). **Veredicto firmado con hash de batería+versión**; en conflicto gana el más reciente
   con mismo hash. Log de overrides visible.
2. **Agujeros**: LMDB serializar escrituras; `$HOROLOG=0` → timestamp del orquestador, no del nodo;
   staleness → **TTL de veredicto + versión del modelo en la clave**; 20 req/min → **token bucket
   + cola con backoff** («nada de fork libre a pelo»).
3. **DeepSeek**: solo desempate borderline y validación de una batería NUEVA. Sin bordes → cero DS.
4. **PREF manda**: el score reordena solo lo no pinneado; el pin es política humana. Opcional: flag
   «qué habría ganado sin pin».

### Campo 📋 (ronda 1, 7,0 s)
- MVP = evaluador con lo existente (4 vías, determinista, DS excepcional); recortar los devices
  Rust nuevos y bajar a R=2; curador-PC/reporte v2 a fases siguientes.

### Tom ⚡ — ⚠️ GAP (falló: respondió su boilerplate de presentación)
- Se documenta el hueco y se cubre la viabilidad con lo MEDIDO (LMDB multi-proceso funcionando en
  vivo, pool de 4 workers ya en uso, `H` soportado por el parser, jobs `^CRON` corriendo). Tom
  queda como revisor del spike.

### Zalo 🧙 (ronda cruzada, 8,7 s) — resolución del choque con Campo
1. **Mantén los devices**: «Recortarlos rompe el MVP: sin `llm:probe` no hay test de tools en M, y
   parsear 2 MB de JSON en M puro es justo el motivo de tener `llm:free` como device. **R=2 sí para
   el humo, pero deja R configurable** para las rondas nocturnas.»
2. **LMDB ajustado**: con multi-proceso probado en vivo, **no serializar a mano** — el riesgo no es
   corrupción sino contención/staleness. Regla final: **un escritor lógico por clave `^LEVAL`**,
   guarda hash+versión idempotente, **backoff al reabrir handle viejo**.
