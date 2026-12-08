# 06 · Perfiles de tarea en los aliases del hub (`lumen-*`) — diseño v1

**v1 · 24-sep-2026 · estado: 🟡 pendiente de validación de Gonzalo (§8)**
**Base:** `01-diseno.md` (servidor LLM) · `05-diseno-evalfree.md` (`%LDISC`/`%LEVAL`/`%LAPL`) ·
código real `src/serve.rs` + `routines/%LAPL.m` y los commits del 24-sep.

---

## 0. El problema, en una frase

Hoy el hub sólo tiene **un eje de orden**: calidad agregada (`score·(1−wcog) + cognición·wcog`).
Sirve para "¿quién es el mejor en general?", pero **no para "¿quién es el mejor para ESTA tarea?"**:
un modelo de código top y uno de prosa top caen en el mismo ranking, y el usuario de Hermes no
tiene forma de pedir "algo rápido" o "algo que piense" sin bajar a un id concreto.

**Medido en el nodo A (24-sep):**

| Modelo | leval (calidad·velocidad) | cognición | combinado | latencia real |
|---|---:|---:|---:|---:|
| `stealth/space-bunny-alpha` | 9.6 | 10.0 | **9.68** | 4 855 ms |
| `cohere/north-mini-code` | 9.6 | 9.29 | **9.54** | 3 125 ms |
| `nex-agi/nex-n2.5-mini` | 9.5 | *sin medida* | 9.50 | **1 791 ms** |
| `nex-agi/nex-n2.5-pro` | 8.4 | 10.0 | 8.72 | **27 362 ms** |

Lectura directa de la tabla: **el modelo más "listo" es casi 15× más lento que el más rápido**, y el
score combinado los mezcla en un solo número. Ese es exactamente el hueco que este diseño cubre.

---

## 1. Qué NO es este diseño

- ❌ **No es un juez LLM.** Los perfiles se derivan de medidas **deterministas que ya existen**
  (`^LEVAL` batería B1–B6 y latencias, `^LCOG` batería T1–T6). Cero gasto, cero confabulación.
- ❌ **No sustituye `lumen-auto`.** `lumen-auto` sigue siendo el alias por defecto y su orden actual
  no cambia (`wcog` sigue mandando como esté configurado). Los perfiles son **rutas adicionales**.
- ❌ **No es enrutado por perfil en el `%MR` del nodo.** `%MR` (rutina M del nodo, usada por
  `%RAG`/`%NA`) sigue con la cadena tal cual. Esto es **sólo la capa hub OpenAI-compatible**, que es
  la que consume Hermes.
- ❌ **No toca la gobernanza de `^LEVAL`/`^LAPL`** (un escritor lógico por clave). Los perfiles
  **leen** lo que esas rutinas ya escriben.

## 2. Estado real verificado (24-sep-2026) — lo que ya está y lo que falta

| Pieza | Estado | Evidencia |
|---|---|---|
| Score ordena la cadena | ✅ funciona (tras fix del 24-sep) | commit `d5aca14` — *«el orden por score NUNCA funcionó»*, `Q` en dot-F cortaba los buckets |
| Cognición con peso explícito en el orden | ✅ | commit `5d1c9a2` — `sc_orden = score·(1−wcog) + cognición·wcog`, `^LAPL("wcog")=0.2` |
| Cap de cadena configurable | ✅ | `^LAPL("cap")`, puesto a **8** en nodo-a (antes 7 a fuego) |
| Puntuación en el `id` de `/v1/models` | ✅ | commit `13b87fe` — `modelo [9.71]`, consumido por Hermes/TG |
| `lumen-auto` = cadena completa en orden | ✅ | `src/serve.rs` → `read_chain()` lee `^LLMFREE(1..N)` |
| `lumen-free` = idéntico en efecto (free-only) | ✅ | `src/serve.rs` — `es_alias` para ambos |
| `lumen-fast` | ⛔ **502** — «desactivado hasta F2» | `src/serve.rs` — el alias paid no existe |
| Backpressure / deadline / rate-limit | ✅ | `MAX_INFLIGHT=4` (429+Retry-After) · `DEADLINE_MS=150 s` · bucket 18/min en `%LEVAL` |
| **Perfiles por tarea** | ❌ **no existen** | — |
| **`%LAPL` aplica el veredicto** | ✅ **ARREGLADO Y VERIFICADO (24-sep)** | ver §3 — el bug quedó resuelto por `2530d9c`; re-verificado hoy |

---

## 3. ✅ F0 CERRADO — `%LAPL` aplica (verificado 24-sep-2026)

**Veredicto: el bloqueante ya NO existe.** Lo he re-verificado contra el nodo, no me he fiado del
commit. Estado y pruebas:

| Prueba | Resultado real |
|---|---|
| Estado de la cadena | `n=8` · `cap=8` · `wcog=0.2` · `APL n=8 fecha=67837 firma=441ed752` |
| `D ^%LAPL("dry")` | `lapl: sin cambios (8 vivos · 5 pins)` — sin `unknown routine` |
| `D ^%LAPL` (sin cambio) | `lapl: sin cambios (8 vivos · 5 pins)` |
| **`D ^%LAPL` con cambio forzado** (`^LAPL("cap")=9`) | **`lapl: cadena aplicada (9 · pins 5)`** + **`lapl: reporte v2 enviado`** |
| Cadena persistida tras el apply | `n=9` — entra `dots-studio/dots-3-note-preview:free` |
| Estado restaurado | `cap=8` → `cadena aplicada (8 · pins 5)` → `n=8` ✓ |

Por qué esas pruebas importan: el apply **sin cambios** toma un atajo (`I ch=cur Q`) y **no ejercita
la rama de escritura** — por eso parecía sano aunque el bug siguiera latente. La prueba que vale es
**forzar un cambio** para entrar en `APLICA`: ahora **escribe los 9, llega hasta el
`$DEVICE("http:post")` y reporta**, que es exactamente donde moría con `! unknown routine 0X0P+0PL`.

**Historia del fallo (para que no se repita):**

1. El orden por score **nunca había funcionado**: `I <no puntuado> Q` dentro de un dot-F **termina el
   bucle** en M-Light (el `Q` es *break*, no *continue*). El recorrido de `^LEVAL("score")` se cortaba
   en el primer modelo no puntuado → buckets casi vacíos → `%LAPL` sólo «rellenaba» desde la cadena
   actual → **un candidato nuevo no podía entrar por score JAMÁS**. Arreglado con el patrón de flag
   (`b=-1 ⇒ no entra`) y buckets más finos (`score*100`).
2. Al ir a aplicar, moría con `! unknown routine 0X0P+0PL` **después** de `K ^LLMFREE` → la cadena
   quedaba **vacía**. Causa: el bloque `TS`/`TC` (transacción) hacía que las escrituras de la cadena
   **no persistieran** aunque la rutina imprimiera «cadena aplicada». **Quitado el `TS`/`TC`** (la PDB
   del nodo es de un solo escritor: no protegía nada) → las mismas escrituras persisten.
3. ⚠️ **Hecho medido y peligroso, sigue vigente:** cuando la rutina aborta, **las escrituras del
   proceso se pierden** (así desaparecieron también los pins) → **respaldar antes y restaurar
   SIEMPRE en un proceso aparte**. En esta verificación se respetó: respaldo del veredicto antes de
   tocar, y el nodo A no se tocó.

**Regla que queda anotada:** verificar `%LAPL` **forzando un cambio** de cadena, nunca sólo con el
camino «sin cambios».

---

## 3ter. ✅ Batería v3 por tema — HECHA (24-sep-2026)

**El problema que resuelve:** la puntuación por tema **ya existía** (`F0.5`), pero la batería que
la alimenta mide en **bloque** y con pesos que no corresponden al uso real. En v2 `B4` (tools) vale
**2 puntos** y `B3` (código) sólo **1** — al revés de lo que importa cuando el consumidor es
**Hermes, que es agéntico**.

### Pesos v3 (suma 100): `code 35 · tools 25 · prosa 20 · math 10 · json 10`

**CODE+TOOLS = 60%** del peso. Es el uso real.

### Pruebas nuevas (no las cortas de v2)

| Tema | Pruebas | Qué mide de verdad |
|---|---|---|
| **CODE** | 5 × 7 pts | bug real que corregir · predecir salida **sin ejecutar** · escribir una función · **MUMPS** (el lenguaje del ecosistema) · debug inverso («¿qué falta?») |
| **TOOLS** | 1 × 7 + **1 × 18** | una herramienta (como v2) + **ELECCIÓN ENTRE DOS** — en v2 sólo había una herramienta, así que *elegir*, que es lo que hace un agente, **no se medía en absoluto** |
| **PROSA** | 2 × 10 | **250 caracteres mínimo** (en v2 bastaban **41** para sacar el punto) + idioma español |
| **MATH** | 1 × 10 | multi-paso (era `7*6` directo) |
| **JSON** | 1 × 10 | formato exacto |

### 📊 El dato que lo justifica (medido en el nodo, `tom/QWEN`)

| | v2 (bloque) | **v3 (por tema)** |
|---|---|---|
| code | `q=7.5` (mezclado) | **4.0** |
| tools | *invisible* | **0.0** |
| prosa | *invisible* | **5.0** |
| math | *invisible* | **10.0** |
| json | *invisible* | **10.0** |
| **global** | **7.6** | **4.4** |

El mismo modelo pasa de *«7.6, aceptable»* a *«4.4, no sirve para agentes»* — y **se ve por qué**:
sabe math y json (10/10) y falla code (4/10), tools (0/10) y la mitad de prosa. Con el bloque, esa
información **era invisible**.

### Ficheros y uso

- `routines/%LV3.m` — ejecutor: `D ^%LV3("m",MODELO)` ronda completa · `"p"` imprime prompts (dev,
  sin llamar) · `"s"` selftest de scorers (**sin** llamadas al modelo, gratis).
- `routines/%B3SEED.m` — semilla de las pruebas, **idempotente** (se puede re-aplicar).
- Escribe: `^LCOG("v3",MODELO,<tema>)` (0..10), `^LCOG("v3",MODELO,"global")` (media ponderada),
  `^LCOG("v3",MODELO,"t")` (fecha).

### ⚠️ Pitfalls medidos (anotados también en el código)

1. **La rutina DEBE empezar por `%`.** `/LV3(A,B)` → `! undefined variable: /LV3(A,B)`.
2. **Subir el `.m` con `\r\n` cuando el transporte ya añade CR** produce `\r\r\n` → el parser lee un
   `\r` colgando y **rompe el parseo de las comillas**: las claves se crean pero **con VALOR VACÍO**.
   Medido: 41 claves creadas, vacías todas menos las numéricas. Subir en `\n` limpio o vía `cat`.
3. **SFTP no funciona en este NAS** → usar `cat` (pitfall ya conocido del ecosistema).
4. **`llm:probe` no acepta el proveedor `tom/`** → devuelve `400`, así que `T1`/`T2` salen 0 en
   modelos `tom/`. **Limitación conocida, anotada y NO tapada** — hay que arreglarla antes de
   puntuar la flota `tom/` con el tema `tools`.

### Pendiente

Correr la v3 **sobre la flota** en la ronda nocturna. Los 20 modelos ya puntuados **no tienen los
parciales v2** (no se guardaron, no se pueden reconstruir), así que la v3 los mide independiente y
en esa pasada **toda la flota** queda con los 5 temas.

---

## 3bis. Contexto del fallo original (histórico)

Se conserva el análisis porque el **modo de fallo** es reutilizable.

1. El orden por score **nunca había funcionado**: `I <no puntuado> Q` dentro de un dot-F **termina el
   bucle** en M-Light (el `Q` es *break*, no *continue*). El recorrido de `^LEVAL("score")` se cortaba
   en el primer modelo no puntuado (alfabéticamente, p.ej. `dots-studio` en estado `r1`) → buckets
   casi vacíos → `%LAPL` sólo «rellenaba» desde la cadena actual → **un candidato nuevo no podía
   entrar por score JAMÁS**. Arreglado con el patrón de flag (`b=-1 ⇒ no entra`) y buckets más finos
   (`score*100` en vez de `*4`, que agrupaba a cohere/nex-mini/stealth en el mismo bucket y el empate
   lo decidía el **alfabeto**).
2. Verificado hasta construir la cadena: `PRE-OK nc=8 pins=5` → sale la cadena de 8 (5 pins +
   ling-fin + stealth + cohere), **el stealth sí entra**.
3. 🔴 **Al aplicar: muerte.** Descartado con pruebas: `TS`/`TC` son inocuos · el bucle de escritura
   funciona aislado · `FIRMA` corrió bien · la copia cortada (líneas 1–73) corre perfecta.
   **El fallo está en la cola** — el bloque `I ch=cur D  W` o `APLICA`, hasta el `$DEVICE("http:post")`.
4. **Daño contenido:** la cadena se restauró al estado previo (n=7), pins re-sembrados
   (`PINS-N=5`), **el nodo A no se tocó** → `lumen-auto` nunca dejó de servir.
5. ⚠️ **Hecho medido y peligroso:** cuando la rutina aborta, **las escrituras del proceso se
   pierden** (así desaparecieron también los pins) → **restaurar SIEMPRE en un proceso aparte**.

**Hipótesis principal a probar primero:** el literal `0X0P+0PL`. `0X0P+0` es notación
hexadecimal-float que **puede venir de un número formateado dentro de la interpolación de la firma**
(el `fnv8` o el cálculo de score) mezclado con un nombre de rutina — es decir, un **nombre de rutina
construido dinámicamente** que M-Light intenta resolver. Patrón conocido del ecosistema: en M-Light
**los nombres de rutina con guion bajo se truncan** (`LLM_ROUTER` → `LLM`), y una llamada
`D NOMBRE` con el nombre mal formado da exactamente `unknown routine`.

**Orden de trabajo que propongo:** (1) reproducir el fallo en `/v1/exec` con un `_diaglapl.m` que
corte justo antes de la cola y otro que imprima la firma calculada; (2) localizar el punto exacto;
(3) fix + `PROBE` de que la cadena de 8 queda aplicada y `lumen-auto` la sirve. **Sin este fix, los
perfiles no tienen fuente fiable de orden** (leerían un `^LLMFREE` que el propio `%LAPL` deja vacío).

---

## 4. Diseño propuesto — dos ejes en vez de uno

### 4.1 Los perfiles (4 rutas derivadas de medidas existentes)

| Alias | Orden derivado de | Para qué |
|---|---|---|
| `lumen-auto` | `score·(1−wcog) + cognición·wcog` — **como hoy, sin cambios** | defecto; equilibrio |
| `lumen-fast` | orden por **`latencia p50` asc** (de `^LEVAL("cand",m,"latl")`) | chat interactivo, cron de alta frecuencia, oído |
| `lumen-code` | orden por **`B3 (CÓDIGO) + B4 (TOOLS)`**, desempate por score | Hermes agéntico, `tool_calls`, generación de código |
| `lumen-deep` | orden por **cognición** (`^LCOG("res",ver,m,"sc")`), desempate por score | razonamiento, decisiones complejas |

**Reglas de construcción (idénticas a las que ya usa `%LAPL`, para no inventar semántica nueva):**

1. **Pins `PREF` primero** en todos los perfiles (política humana; ya funciona así).
2. Sólo entran candidatos con **`estado="puntuado"`** y **`score > 0`**.
3. **Falta de medida ⇒ no penaliza**: si un modelo no tiene `latl`/`B3+B4`/cognición, se le asigna el
   valor neutro (misma decisión que tomó `5d1c9a2` con la cognición: *«la falta de dato no
   penaliza: casi la mitad de los candidatos no está en la suite»*).
4. **Guarda sagrada: mínimo 3 vivos.** Si un perfil no reúne 3, **cae a `lumen-auto`** (no se sirve
   una ruta corta) y se registra el motivo.
5. **Cap** = `^LAPL("cap")` (8 en nodo-a). Cada perfil tiene su propio orden, el mismo cap.
6. **Nada de aplicar sin confianza**: `r≥2` (ya vigente en el diseño de `%LEVAL`).

### 4.2 Implementación en el hub (`src/serve.rs`) — cambio pequeño y contenido

Hoy el hub hace:

```rust
let es_alias = model.is_empty() || model == "lumen-auto" || model == "lumen-free";
if !es_alias && chain.iter().any(|m| m == &model) { order.push(model.clone()); }
for m in &chain { if !order.contains(m) { order.push(m.clone()); } }
```

Propuesta: **`lumen-fast` / `lumen-code` / `lumen-deep` son alias que leen una cadena distinta**,
escrita por `%LAPL` en su propio espacio de claves. No se recalcula nada en el hub — se lee lo que la
rutina M ya decidió (una sola fuente de verdad, mismo principio que `^ROUTER` compartido):

```
^LLMFREE(1..N)                 ← cadena por score      (la de hoy, la que sirve lumen-auto)
^LLMFREE("fast",1..N)          ← orden por latencia
^LLMFREE("code",1..N)          ← orden por B3+B4
^LLMFREE("deep",1..N)          ← orden por cognición
```

- `read_chain(host)` pasa a `read_chain(host, perfil)` — el nombre del perfil es el subíndice; sin
  perfil = comportamiento actual exacto (una línea para volver atrás).
- **Polling de sub-perfil (propuesta de decisión §8.2):** si la cadena pedida existe, se usa; si está
  vacía, **fallback transparente a la cadena general** + se anota en `x_mvm` y stats. Así un nodo sin
  perfiles sembrados sigue sirviendo sin romper nada.
- `/v1/models` lista los tres aliases nuevos como `owned_by:"mvm"`, igual que hoy hace con
  `lumen-auto`/`lumen-free`.

### 4.3 `lumen-fast` — reaprovechar el alias muerto

`lumen-fast` **ya existe y devuelve 502** («paid desactivado — free-only hasta F2»). Ojo, **la
semántica que propongo es distinta** de la que se diseñó en `01-diseno.md`:

- 01-diseno: `lumen-fast` = **DeepSeek directo** (ruta paid, sujeta a presupuesto).
- Propuesta: `lumen-fast` = **orden free por latencia**.

**Decisión para ti (§8.1):** o se **redefine** `lumen-fast` como "el más rápido de la cadena free"
(mi recomendación: es lo que un usuario espera de ese nombre, y encaja con *free-only hasta F2*), o
se **respeta la semántica original** y el perfil rápido se llama `lumen-rapido`. No puedo decidirlo
yo porque cambia el contrato que ya está documentado.

---

## 5. Detección de intención — ❌ FUERA DE ALCANCE (deliberado)

Una versión ambiciosa sería que `lumen-auto` detecte la tarea («esto es código») y elija perfil solo.
**La descarto en esta fase** por tres razones medidas:

1. Un clasificador de intención **cuesta una llamada LLM por turno** (o un juez barato) → contra el
   principio de gasto ≈ 0 € y contra el determinismo de `05-diseno-evalfree.md`.
2. Las heurísticas por texto (buscar `def`, `function`, `¿por qué?`) son **frágiles y confabulan
   fácil** — el propio ecosistema ya tiene el pitfall anotado («agentes confabulan: verificar»).
3. Hermes **ya puede elegir perfiles explícitamente** (el selector de modelo de TG muestra los
   aliases). Que el humano decida es más honesto y más barato que un adivinador.

Si más adelante se quiere, el camino sano es **F3**: el perfil se deriva de la **naturaleza de la
petición** (¿lleva `tools`? → `lumen-code`) — un dato **objetivo del payload**, no una inferencia de
texto. Eso sí es determinista y gratis. Se deja anotado como evolución, no como parte de este diseño.

## 6. Observabilidad (lo que alimenta el panel)

Igual que hoy, sin infraestructura nueva — sólo claves nuevas:

```
^ROUTER("stats",<perfil>,"ok"|"fail")     ← contadores por perfil
^ROUTER("ultima","perfil")                ← qué perfil sirvió la última petición
^LLMUSE(<fecha>,<cliente>,<modelo>)       ← ya existe; añade el perfil como subíndice opcional
```

`/v1/stats` gana un bloque `"perfiles": {"fast": {...}, "code": {...}, "deep": {...}}` con
ok/fail/última y la fecha de la cadena de cada perfil. El panel pinta una fila por perfil por nodo.

## 7. Fases y criterios verificables

| F | Contenido | Criterio de éxito (verificable, no opinable) |
|---|---|---|
| **F0 (bloqueante)** | Fix de `%LAPL` que aplica | ✅ **CERRADO 24-sep** — cadena de 9 aplicada y reportada; cap restaurado a 8; re-verificado forzando cambio |
| **F0.5** | Desglose POR TEMA de la batería v2.1 | ✅ **HECHO 24-sep** — `^LEVAL("tema",m,<tema>)`; aditivo, no toca el score |
| **F0.6** | Batería **v3** por tema (pesos al uso real) | ✅ **HECHA 24-sep** — `%LV3` + `%B3SEED`; falta correrla sobre la flota |
| **F1** | `%LAPL` escribe los 3 sub-perfiles | `^LLMFREE("fast"/"code"/"deep",1..N)` con ≥3 vivos cada uno, derivados de `^LEVAL`/`^LCOG` |
| **F2** | `read_chain(host, perfil)` + aliases en `/v1/models` | `curl -m lumen-code` sirve; un perfil vacío **cae a la cadena general** sin 502 |
| **F3** | Stats por perfil + panel | `/v1/stats` con bloque `perfiles`; panel con fila por perfil |
| **F4 (opcional)** | Perfil derivado del payload (`tools` → code) | Determinista, sin coste; sustituye a la detección de intención de §5 |

**Verificación E2E obligatoria en F2** (patrón ya usado en el spike F1):
`hermes chat -q "…" -m lumen-code --provider custom:llmsrv -Q` → EXIT=0 + el log del hub dice qué
modelo ganó, y gana un modelo con `B3+B4` alto (p.ej. `cohere/north-mini-code`).

## 8. Decisiones para Gonzalo 🟢⏸️🔴

1. **`lumen-fast`**: ¿se **redefine** como "el más rápido de la cadena free" (recomendado) o se
   respeta la semántica original de `01-diseno.md` (DeepSeek directo) y el perfil se llama
   `lumen-rapido`?
2. **Fallback de perfil vacío**: ¿fallback transparente a la cadena general + aviso en `x_mvm`
   (recomendado), o **502 honesto** como hace `lumen-free` hoy?
3. **Nombres**: ¿`lumen-fast` / `lumen-code` / `lumen-deep` (recomendado, en inglés como el resto del
   API) o en español (`lumen-rapido` / `lumen-codigo` / `lumen-profundo`)?
4. **Arranque**: F0 ✅ ya cerrado y verificado. ¿Sigo con **F1** (perfiles como sub-cadenas) **+ la
   ampliación temática de la batería**, o esperas a revisar este doc primero? — mi recomendación: la
   batería temática **antes** que los perfiles, porque los perfiles se derivan de ella.

## 9. Riesgos vivos

- 🔴 **El bug de `%LAPL` deja la cadena vacía y las escrituras se pierden al abortar** → *toda*
  manipulación de `^LLMFREE` va **con respaldo previo + restauración en proceso aparte**. No tocar el
  nodo A (el del hub `:8140`) durante las pruebas.
- **Perfiles que degeneran**: si la batería no discrimina (p.ej. todos con B3+B4 iguales), `lumen-code`
  sería idéntico a `lumen-auto` — **no es un fallo**, pero hay que **medirlo y decirlo** en el panel en
  vez de fingir que hay diversidad.
- **Overfitting al score**: los perfiles heredan los sesgos de la batería (B2–B6 son pruebas cortas).
  Un modelo malo en pruebas cortas y bueno en código real quedaría fuera. Mitigación: los **pins
  `PREF`** siguen siendo la válvula humana para corregirlo.
- **Cap y pins**: con cap 8 y 5 pins sólo hay 3 huecos libres por perfil → **los perfiles pueden
  acabar casi idénticos si los pins dominan**. Medir `nc` por perfil antes de prometer diversidad.
- **Coste**: 0 € adicional — los perfiles **no hacen llamadas nuevas**, sólo reordenan lo ya medido.
