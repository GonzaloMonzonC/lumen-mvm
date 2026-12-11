# Guía del REPL — comandos, sintaxis y limitaciones

> Referencia del intérprete y de la consola. **Validado en ARMv7 y x64**
> (Synology DS216se y equipo de desarrollo, sep-dic 2026). Las limitaciones que
> aparecen aquí son las que se han comprobado ejecutando el binario, no las que
> se suponen.

## Comandos del REPL

| Comando | Qué hace |
|---|---|
| `:help` · `?` · `:?` | esta ayuda |
| `:q` `:quit` `:exit` | salir |
| `:mem` | pico RSS del proceso (VmHWM) |
| `:info` | filas/namespaces/rutinas cargados |
| `:routines` | rutinas cargadas (dir de `-r`) |
| `:vars` | variables locales actuales (persisten entre líneas) |
| `:save NOM` | guarda `^EDIT(NOM)` en `routines/<NOM>.m` y recarga (editor `%E`) — **también desde la consola web**: `/m :save NOM` |
| `<código M>` | se compila y ejecuta contra el host persistente |

Salida M → **stdout**; banner/prompt/diagnóstico → **stderr** (pipeable).

**Consola conversacional (web)**: los meta-comandos (`:save`, `:vars`, `:mem`, `:routines`…) funcionan igual que en el REPL — `/m :save NOM` o `:save NOM` directo (fix 16-sep-2026; antes `/m :save` caía al evaluador M → «undefined variable»).

**Persistencia** (semántica de proceso MUMPS):
- **Locales**: persisten entre líneas del REPL (el CLI arrastra `vars` y el estado
  de `$R` entre VMs; cada línea es un programa nuevo por debajo).
- **Globals**: persisten en la PDB SQLite — y entre **procesos y máquinas**
  (`S ^SYS("X")="v"` en un proceso se lee en el siguiente ✔).
- `K` dentro de una línea aplica ya en la siguiente; `:vars` los lista.

## Utilidades %G (estilo MSM) — rutinas M puras

| Utilidad | Qué hace | Invocación |
|---|---|---|
| `%G` | menú de utilidades | `D ^%G` |
| `%SS` | estado del sistema (nodo, versión, PDB, rutinas, pico RSS, `$H`) | `D ^%SS` |
| `%GD` | directorio de globals (namespaces + filas + rutinas) | `D ^%GD` |
| `%GL` | listado de un global (subárbol recursivo) | `D ^%GL("KANBAN")` · `D ^%GL("SYS",LIMITE)` |
| `%GS` | volcar un global como sentencias M (export/replay) | `D ^%GS("KANBAN")` |
| `%E` | editor de líneas (`^EDIT`) con guardado en caliente | `D ^%E("NAS")` → `:save NAS` |
| `%DS` | sync DDP con el hub (estado/pull/push) | `D ^%DS` · `D ^%DS("NS")` · `D ^%DS("NS","U")` |
| `%DM` | refs DDP: montar/listar/desmontar nss | `D ^%DM("KANBAN")` · `D ^%DM("KANBAN",0)` |
| `%AG` | agentes: nodo + ecosistema (roster; `D ^%AG("R")` refresca del hub) | `D ^%AG` · `D ^%AG("R")` |
| `%NA` | crear agente nativo (identidad vía `%MR` gratis) / ficha | `D ^%NA("slug","brief")` · `D ^%NA("slug")` |
| `%AV` | voz prestada: hablar con un agente de otra MVM vía hub DDP | `D ^%AV("slug","mensaje")` |

- Son **M puro** y leen `^SYSINFO` (lo siembra el host al arrancar y antes de
  cada comando, solo en memoria) → **portables tal cual a la MVM Light y a la
  MVM grande** (allí lo sembrará su host). `%GS` genera sentencias listas para
  pegar en otra MVM.
- Editor `%E` **disponible**: modo líneas sobre `^EDIT` + `:save` (ver abajo);
  `%VI` pantalla completa sigue en fase posterior (F3).
- `%DS`/`%DM`: sync y refs DDP (ver sección DDP abajo).
- Nota M-Light: las sub-llamadas internas usan `D SUB^RUTINA` (las llamadas a
  etiquetas locales `D SUB` a secas no resuelven dentro de rutinas).

### Editor %E (líneas) — flujo

1. `D ^%E("NAS")` copia la fuente a `^EDIT("NAS",n)` y la muestra numerada.
2. Edita con SET/K sobre `^EDIT` — **usa n NUMÉRICO** (`S ^EDIT("NAS",2)="..."`;
   `"2"` con comillas es OTRA clave: M-Light no canonicaliza string↔número).
3. `:save NAS` → escribe `routines/NAS.m` (preserva la caja del fichero) y
   recarga en caliente; `%GD` refleja el nuevo nº de líneas al instante.
4. Para empezar de cero: `K ^EDIT("NAS")` y repite `%E`.

### JIT (M→Rust) — desactivado en el nodo

El core trae un JIT experimental que transpila rutinas "calientes" y las compila
con `cargo` en un workspace externo. En la NAS no hay toolchain → `lumen-mvm` lo
desactiva por defecto (`MVM_NO_JIT=1`); `--jit` lo reactiva solo para pruebas.
Con JIT activo sin workspace: avisa una vez, no reintenta y sigue interpretando.

### DDP (F2) — sync con el hub

`$DEVICE("ddp:health")` · `$DEVICE("ddp:pull","NS",[limit],[depth])` (trae y
APLICA en local, devuelve nº aplicado) · `$DEVICE("ddp:push","NS")` (sube el
subárbol local). Firma HMAC legacy `ts+datos+clave` (GET firma path+query, POST
firma el body — byte exacto). Config: `S ^CONFIG("ddp_peer")=...` +
`S ^CONFIG("ddp_hmac_key")=...`. Utilidad: `D ^%DS` (estado) · `D ^%DS("NS")`
(pull) · `D ^%DS("NS","U")` (push). Validado NAS↔hub 14-sep-2026.

### Refs DDP (F2c) — montajes sin materializar

`S ^CONFIG("mount","KANBAN")="KANBAN"` → `$G`/`$O`/`$D` del ns se traen del hub
**bajo demanda** (chunk = hijos del padre; caché LRU acotada en RAM, nunca se
vuelca a la PDB local). `D ^%DM` lista montajes · `D ^%DM("NS")` monta ·
`D ^%DM("NS",0)` desmonta. `$DEVICE("ddp:cache")` = stats; `...,"clear"` limpia.
Writes siguen locales (bandeja → `%DS("NS","U")`). El server entrega
`has_value`/`has_children` reales → **`$D` exacto** sin segunda llamada.

### HTTP directo (F2b)

`$DEVICE("http:get", url)` con minreq+rustls: HTTPS a internet OK en ARMv7
soft-float (medido). **SSRF guard**: LAN bloqueada salvo
`S ^CONFIG("http_allow")="10.0.0.10"` (allowlist de hosts). Para abrir webs:
`https://r.jina.ai/<url>` (Jina reader → texto limpio; **pasar
`{""User-Agent"":""curl/8.5.0""}`** — con el UA de navegador por defecto del
core, Cloudflare le responde un challenge 403).

### LLM (F2b) — el nodo llama al modelo directamente

`$DEVICE("llm:call", prompt, [system], [provider], [model])` → texto. Pool
asíncrono del core (`llm:fork`/`llm:await`/`llm:chain`); el REPL/one-shot
cede rebanadas mientras espera. **Keys**: env del proceso
(`DEEPSEEK_API_KEY`, `OPENROUTER_API_KEY`, `LINGYI_API_KEY`,
`ANTHROPIC_AUTH_TOKEN`) o **`^CONFIG("llm_key_<proveedor>")`** (el env gana) —
en la NAS está `llm_key_deepseek` en su PDB. Verificado en destino:
«NAS-OK» en 703 ms (deepseek-v4-flash). **Nota**: si el router (Livebox) tiene
un hipo de DNS (episodios conocidos), `llm:call`/`http:get` fallan con
`EAI_AGAIN` transitorio — reintentar; el resolver del nodo se recupera solo.

### Router gratis (%MR) + consola conversacional LUMEN (--chat)

**`%MR`** (patrón ecos/simulador): `D ^%MR("prompt") [,"system"]` intenta la
lista **gratis** `^LLMFREE(1..N)` (OpenRouter `:free`, $0) y **solo si todas
fallan** pasa a **DeepSeek** (excepcional). Resultado en `^ROUTER("ultima")` +
stats en `^ROUTER("stats")`; `^QUIET("mr")=1` lo silencia.

**`--chat`**: consola conversacional — hablas en lenguaje natural y responde
**LUMEN** (persona de los libros + contexto vivo del nodo), ruteando por `%MR`:
`lumen-mvm -p mini-pdb.db -r routines --chat` · `/m <cmd>` M directo · `/salir`.
Orden gratis probado (14-sep): nemotron-3-super-120b → ultra-550b →
nex-n2.5-pro → lightning → gemma. `minimax-m3:free` ya no existe (confirmado).

### Latido programado (F4)

`%HB` (latido→hub) · `%SY` (sync TNODO+CRÓNICA) · `%WD` (pico RSS+filas→
`^SALUD`) — tareas DSM ids 4/5/6 (cada 15 min / hora) vía `f4/run.sh`.

### Agentes (F5) — roster, creación y voz prestada

`D ^%AG` lista los agentes **del nodo** (`^AGENTES("routing",slug)` = `"local"`/`"nodo"`)
y los del **ecosistema** (valor JSON `{"tipo":…,"url"/"mode":…}`); `D ^%AG("R")` hace
`ddp:pull` de `^AGENTES` desde el hub y refresca. `D ^%NA("slug","brief")` crea un
agente nativo (identidad vía `%MR` gratis) y lo registra como `"nodo"`; la ficha es
`D ^%NA("slug")`. `D ^%AV("slug","msg")` habla con un agente de otra MVM vía
`$DEVICE("ddp:agent")` (→ `POST /ddp/agent/chat` del hub; resuelve workers y modos
de Poli; timeout 120 s). Chat: `/ag` · `/ag <slug>` (modo agente) · `/ag lumen`
(volver) · `/nuevo slug: brief` · `/voz slug: msg`. **`--chat <slug>`** (o
`--chat=slug`) arranca el chat **ya en modo agente** (p.ej. `--chat vigia`); el
modo persiste en `^SESSION("chat","mode")` entre sesiones.

### Agencia del chat (F5c) — el nodo actúa, no dicta

El chat (LUMEN o agente) lleva **CONDUCTA**: nunca te da recetas de M («ejecuta
D ^%X…») — si el dato está en su **contexto vivo** (estado, filas, pico, hub y
último latido, agentes, `^SALUD`, `^CRONICA`, stats del router, lista REAL de
rutinas y devices cargados) lo responde directo; y si no, **se ofrece**: escribe
`§HACER: <comando M>` y al responder **«sí»** el nodo LO EJECUTA (con confirmación)
y te cuenta el resultado en su voz. **Anti-invención**: solo existe lo listado en
su contexto — nada de rutinas fantasma. Respuestas breves, en español, sin markdown.

### %SS top + /top vivo + defaults (F6)

`D ^%SS` = **SYSTEM STATUS estilo MSM**: proceso (pid, uptime, RSS, pico, CPU%,
threads, fds — vía `$DEVICE("sys:top")`, que lee `/proc` en Linux), sistema (RAM
libres, load), PDB, **jobs programados** (%WD/%SY/%HB con sus últimos valores),
DDP, router LLM y agentes. En el chat, **`/top [n]`** repite la vista cada 2 s
(limpia pantalla si hay tty; `Ctrl-C` para salir). **Defaults**: sin `-p`/`-r` el
binario ya carga `mini-pdb.db` y `routines/` (cwd o junto al binario).

### RAG local — %RAG (F7)

Recuperación **BM25** (k1=1,2 · b=0,75) sobre `^RAG("doc",id,"texto")`: `D RAGIDX^%RAG("CRONICA")`
indexa la crónica; `D ^%RAG("pregunta")` recupera el top-k y responde con `%MR`
(gratis) **citando [id]**; `D ^%RAG("stats")` da docs/chars. En el chat: `/rag
<pregunta>` · `/ragidx`. Sin dependencias (nada de ONNX): tokeniza, pondera con BM25 y devuelve
los trozos con su `id` para poder citarlos. Los identificadores cortos con dígito
(`F4`, `Q1`) y los acentos se tratan aparte, para que una pregunta sobre `$DATA`
encuentre la ficha de `$DATA` y no una genérica. El corpus es `^RAG` y **se sincroniza por DDP** (`D ^%DS("RAG","U")`).

**Quircs M-Light para rutinas nuevas (14-sep):** `Q` dentro de un bloque de puntos
**corta el bucle FOR entero** (no es "continue" de iteración) → para saltar
iteraciones, usa una etiqueta auxiliar (`I cond D LABEL^RUT`) o condiciones
independientes por línea; `I cond D  Q` + bloque de puntos (la D vacía) rompe y
se ejecuta siempre; dos `I` en la misma línea rompen; `S x=… D …` en la misma
línea rompe. `D ^RUTINA(args)` con labels que empiezan por `S/I/F/D/K/Q/N/W/Z`
ya no se rompe (fix de core 14-sep, pero evítalos por si corres un binario viejo).

## Sintaxis IF/ELSE soportada

✅ **Bloques con puntos** (multilínea; en `-e` con salto de línea o fichero `.m`):
```
I cond D
.comandos...
E  D
.comandos...
```
✅ **Llaves** (una línea):
```
I cond {cmds} E {cmds}
```
❌ ELSE "inline clásico" (`I 0 W "a" E  W "b"`): la parte tras el cuerpo se
ignora — usar una de las dos formas de arriba.

## R/READ

- **One-shot** (`-e` / fichero): si stdin NO es terminal, sus líneas se precargan
  como entrada → `echo HOLA | lumen-mvm -e 'R X W "["_X_"]",!'` → `[HOLA]` ✔
- **REPL interactivo**: `R` lee de un buffer interno (vacío sin precarga) →
  devuelve `""`. Para leer de verdad, usa one-shot con pipe.

## Robustez de consola (fixes 14-sep-2026)

- `W ((((` (paréntesis desbalanceado) → **error limpio** («paréntesis
  desbalanceados…»). Antes: **SIGSEGV** por desbordamiento de pila (recursión
  sobre la misma cadena en `eval_atom`; guarda `MAX_EXPR_DEPTH` en `eval_expr`).
- Flechas/ESC (secuencias ANSI): **se ignoran limpiamente** (antes: «undefined
  variable: `\u{1b}`»).
- `-mem` es alias de `--mem`; `?` es alias de `:help`.
- En one-shot se muestra `· N slices` cuando el gas fuerza varias rebanadas.

### La consola no tiene editor de línea (una limitación, tres síntomas)

| Síntoma | Causa |
|---|---|
| Las flechas sacan `^[[D` / `^[[C` | no hay editor de línea: se lee con `read_line` plano, sin modo crudo |
| La línea que escribes se corrompe | la salida del nodo (spinner, `modelo: … ms`) aterriza **en medio** de tu línea y nadie la repinta |
| Shift+PgUp/PgDn no pagina | la consola pierde su memoria al entrar el framebuffer |

Los tres son el mismo problema: la consola no tiene historial propio ni control de
línea. **Mientras no se resuelva, el REPL sirve para ejecutar, no para editar**:
para trabajo cómodo, usa la consola web (`/m`) o un fichero `.m` con `-e`.

## Limitaciones conocidas (por diseño o pendientes)

| Área | Comportamiento | Workaround |
|---|---|---|
| `ZW`/`ZWRITE`, `ZL`/`ZLOAD`, `ZP` | no implementados (se parsean como etiqueta; no listan nada) | `:info`, `:routines`, `:vars` |
| Referencias *naked* `^(subs)` | no soportadas (error «invalid namespace­») | usar nombre completo `^NS(subs)` |
| `_` en nombres | el guion bajo es **concatenación M**: `^NO_X` se lee `^NO`·`X` | nombres sin `_`; subscripts entre comillas |
| Global raíz inexistente (lectura directa) | devuelve `""` sin error (lenidad M-Light) | usar `$D` (0/1/10/11) |
| División por cero | devuelve `0`, sin error | documentado en scripts |
| `+"12abc"` | `0` (conversión estricta; M clásico daría 12) | — |
| `$J` | siempre `0` | — |
| `$DEVICE` HTTP | habilitado (minreq+TLS); LAN solo con `^CONFIG("http_allow")`; loopback bloqueado por defecto | `http:get` · `llm:call` |
| Comandos de consola MSM/DSM (`NS`, `SS`, `GD`, `GL`, `%GL`…) | no existen en M-Light | `:info`/`:routines` |
| `R` en REPL | devuelve `""` (ver arriba) | one-shot con pipe |
| `Q` en bloque dot de un `F` | **mata el `F` entero** (no salta la iteración) | guardas positivas (`I cond D` + doble-dot); único `Q` válido: el de la línea `F` (`Q:k=""`) |
| Cargar rutinas: **`^RUTINAS` de la PDB gana al directorio `-r`** | si la rutina ya está importada en la base, el fichero `.m` del directorio **no se relee** | `K ^RUTINAS` y volver a arrancar (se reimporta del disco) |
| `K` `N` `S` `I` `Q` como **variables** | chocan con las órdenes KILL, NEW, SET, IF, QUIT: a veces funcionan y a veces fallan en silencio | nombres como `ND`, `CL`, `HD`, `TX` |
| Textos de corpus de más de **~520 caracteres** | no se cargan en `^RAG` y el fallo es silencioso | trocear por debajo de ese tope (el indexador ya lo hace) |
| `I a I b D` (condicional encadenado + bloque) | **corregido 2026-09-18 en el core**: la cadena se normaliza a AND con short-circuit (`I a, b D`) — antes: bloque incondicional, o «undefined variable» con literales | ninguna con el binario al día (binarios antiguos: flag local `S go=0` … `I go=1 D`) |

## Batería de validación

```bash
# la batería de validación vive en el repo privado de operación;
# lo que se mide aquí está descrito en cada sección
```

Cubre: sesión core completa (regresión), locales/`:vars`, `W ((((`, `?`, ANSI,
`R` con pipe, `H`, slices por gas, ELSE llaves/bloques, persistencia
cross-proceso, file-mode, errores de CLI (rc 1/2), `--mem`/`-mem`, `--help`,
DDP (health/pull/push), refs (`%DM`: `$G`/`$O`/`$D`/caché), HTTP LAN, HTTPS/Jina,
LLM directo y SSRF. 
