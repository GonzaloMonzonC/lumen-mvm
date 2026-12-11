# Caso de estudio — Nodo mínimo MVM en Synology DS216se (NAS02)

**Fecha:** 12–13 sep 2026 · **Estado:** ✅ **DESPLEGADO Y MEDIDO en la NAS**
**Componente:** **lumen-mvm** (este repo; el binario se llamó `mvm-nas` antes de la fusión) · **Hardware:** Synology DS216se — Marvell PJ4B
(ARMv7, 800 MHz, 1 núcleo), 256 MB RAM, DSM 7.1.1-42962, **kernel 3.2.101**, solo LAN.

---

## 1. El punto de partida (por qué parecía imposible)

Medición del 12-sep-2026 del MVM completo (modo `direct`, PDB de producción, 205.222 filas):

| Métrica | Valor |
|---|---|
| Pico RSS del MVM | **416,7 MB** |
| RAM total de la DS216se | 256 MB |
| RAM libre real con DSM | ~13 MB (available ~88 MB) |

→ «No cabe. No es que vaya justo: no entra ni contando el 100 % de la RAM.»
Conclusión correcta — pero medida con un banco de pruebas que **incluía el intérprete
Python**: de los 22,5 MB de pico con PDB *vacía*, ~17 MB eran el propio Python.

## 2. La hipótesis

El coste en crudo del MVM era mucho menor que el medido. Sin Python (CLI nativo Rust
sobre la API directa del crate) y con features mínimas (`sqlite` sí;
`minreq`/`rustls`/`ring`/`libloading` no), un **nodo mínimo** podía caber de sobra.

## 3. Método

- CLI `lumen-mvm` (entonces `mvm-nas`): REPL/one-shot sobre `Compiler` / `MemoryHost` / `Vm` (API Rust directa,
  sin FFI/ctypes/Python). Salida M → stdout; diagnóstico → stderr.
- PDB mínima: 15 filas (SYS/POLI/AGENTES/KANBAN) + 3 rutinas M (`SALUDO^NAS`, `HB^NAS`,
  `RESUMEN^NAS`; el heartbeat persiste en SQLite).
- Medición instrumentada en el propio binario (`--mem`): `VmHWM` en Linux,
  `PeakWorkingSet` en Windows — el proceso **se mide a sí mismo**.
- Cross-compile: **Docker** con `messense/rust-musl-cross:armv7-musleabi` (rustc +
  musl-cross, gcc 12.4.0 soft-float). La vía `cargo zigbuild` se probó y **no es
  utilizable** en la máquina de desarrollo: zig no está instalado y el
  `cargo zigbuild` falla con `Failed to find zig`. Target final:
  **`armv7-unknown-linux-musleabi`** (soft-float, static).

## 4. Resultados

### 4.1 Medición local (x86_64, referencia)

| PDB | Filas | Fichero | Pico RSS |
|---|---|---|---|
| `mini-pdb.db` | 15 | 12 KB | 5,6 MB |
| `mini-pdb-2k.db` | 2.015 | 164 KB | 6,8 MB |
| `mini-pdb-10k.db` | 10.015 | 776 KB | 12,2 MB |

### 4.2 🎯 Medición en destino (DS216se) — REAL, 13-sep-2026

| PDB | Filas | **Pico VmHWM** | Notas |
|---|---|---|---|
| `mini-pdb.db` | 15 | **1,3 MB** | con rutinas cargadas: 1,4 MB |
| `mini-pdb-2k.db` | 2.015 | **2,1 MB** | |
| `mini-pdb-10k.db` | 10.015 | **5,1 MB** | muestra `$O` (1.000 filas): 5,7 MB |

- RAM libre antes/después de toda la batería: 13 → 17 MB (sin impacto; available ~88 MB).
- Criterio de éxito (<25 MB): ✅ **cumplido con margen ×5–20**.
- `RESUMEN^NAS`: 2,5 ms · `HB^NAS`: ~0,5 s/run (escritura SQLite en soft-float) ·
  heartbeat persistente **por máquina y entre máquinas** (HB#1 local → #2, #3 en NAS).
- En ARMv7 32-bit el pico es ~⅓ del de x86_64 (menos punteros + soft-float).

## 5. 🐛 Bugs de plataforma cazados (y sus fixes)

### 5.1 SIGILL en la primera operación f64 (hard-float)

`armv7-unknown-linux-musleabihf` (hard-float) **muere con SIGILL** en la primera operación
de coma flotante en este PJ4B — pese a que `/proc/cpuinfo` declara `vfp vfpv3 vfpv3d16`.
Repro mínimo: `src/bin/float_min.rs` (imprime por pasos; el hard muere en v2, el soft llega a v12).

**Fix:** compilar para **`armv7-unknown-linux-musleabi`** (soft-float). Sin VFP no hay
SIGILL posible; el coste es rendimiento en M numérico (aceptable para un nodo demo).

### 5.2 `std::time` panickea (vDSO de reloj roto en kernel 3.2)

El kernel 3.2.101 de DSM tiene el **vDSO de reloj roto** (devuelve `EINVAL`); musl confía
en el vDSO sin fallback → `clock_gettime` falla → `SystemTime::now()` panickea
(y con él, todo arranque del VM: `default_rng_state()` usa el reloj).

Diagnóstico: `src/bin/time_probe.rs` (syscall 263 = OK; syscall 403 = ENOSYS; musl = EINVAL).

**Fix:** `src/time_shim.rs` — sustituye el símbolo `clock_gettime` en el binario final y
usa **directamente el syscall clásico 263** (sin vDSO). Layout **time32** de musl b32/arm
(`{tv_sec: i32, tv_nsec: i32}`, 8 bytes — NO `{i64,i64}`: el llamante lee `tv_nsec` en
offset 4). Verificado con `src/bin/time_probe_b2.rs` (deltas exactos de 500 ms).

### 5.3 Notas de rendimiento (soft-float)

- `$O` en modo directo: **~15,5 ms/fila** en la NAS (1.000 filas = 15,5 s).
  → datasets de demo pequeños; la *carga* inicial es instantánea incluso con 10k filas.
- Carga de 10.015 filas: pico 5,1 MB, arranque < 1 s.

### 5.4 Validación interactiva y fixes del CLI (14-sep-2026)

Batería de **21 casos en destino** (`nas_battery.py` → `tests/battery_report.txt`),
todos en verde. Dos bugs reales corregidos por el camino:

- **SEGFAULT con paréntesis desbalanceados** (`W ((((`): desbordamiento de pila por
  recursión sobre la MISMA cadena en `eval_atom` → guarda de profundidad en
  `eval_expr` (`MAX_EXPR_DEPTH=256`) + error limpio «paréntesis desbalanceados».
  En Windows se veía como «has overflowed its stack»; en la NAS era SIGSEGV (rc=139).
- **Los locales no persistían entre líneas del REPL** (`S A=5` → `W A` = undefined):
  ahora el CLI arrastra `vars` y el estado de `$R` entre VMs (semántica de proceso
  MUMPS), y `:vars` los lista.

Mejoras de consola: alias `-mem` y `?`, `:vars`, ignorar secuencias ANSI de las
flechas, sufijo `· N slices` en one-shot, `R/READ` con precarga de stdin en modo
one-shot. Guía completa + limitaciones conocidas:
[`guia-repl-y-limitaciones.md`](guia-repl-y-limitaciones.md).

### 5.5 F1 — Consola `%G` (estilo MSM) y fixes de core del MVM (14-sep-2026)

Implementadas como **rutinas M puras** (recarga en caliente; portables a
Light/grande) sobre la convención `^SYSINFO` — el host la siembra **solo en
memoria** (cero escrituras SQLite) antes de cada comando:
`%G` (menú) · `%SS` (estado) · `%GD` (directorio de globals) · `%GL` (subárbol
recursivo con límite) · `%GS` (dump como sentencias M, listo para replay en
otra MVM). Validadas en destino — **batería v3, 27/27 verde**.

Por el camino, 4 bugs del **core** (`implementations/rust/lumen-m-light/src/vm.rs`, repo lumen-protocol) cazados con sondas:

1. `D ^RUTINA(args)` no bindeaba argumentos al primer label (solo funcionaba
   `D LABEL^RUTINA(args)`) → ahora mapeo posicional contra el primer label.
2. Las llamadas a etiquetas LOCALES dentro de rutinas (`D SUB`, `D SUB(args)`)
   resolvían contra el programa EXTERIOR → «unknown label»; ahora el programa
   anidado se activa como contexto durante su ejecución.
3. `parse_global` con grupos sucesivos `^G(a)(b)` (lo que produce la
   indirección de valor `@R(k)` sobre una ref con subs) rompía los subíndices
   (se usaba un único `rfind`) → parser de grupos de paréntesis.
4. **Los formales no se restauraban tras la llamada** → la recursión se pisaba
   sus propios parámetros (N=2→0→0). Ahora save/restore en los 3 caminos de
   llamada (nivel de proceso MUMPS correcto).

Estos fixes benefician a **todos los MVM** (Light/grande/edge), no solo al nodo.

Ampliación (14-sep): editor **`%E`** de líneas (`^EDIT` + `:save` con recarga en
caliente y preservación de caja del fichero) y **JIT contenido** — desactivado
por defecto en el nodo (`MVM_NO_JIT=1`), con guarda de workspace y sin reintentos
tras fallo (`compilation.rs`). Batería v4: **28/28**.

### 5.6 F2 — DDP vía HMAC: nodo ↔ hub (14-sep-2026)

`$DEVICE("ddp:health"/"ddp:pull"/"ddp:push")` implementado en el host del core
(`host.rs` + nuevo `ddp_client.rs`): HTTP/1.1 plano por `TcpStream` (**sin
minreq** — evita rustls/ring en ARM soft-float) + HMAC-SHA256 legacy
`ts+datos+clave` (GET firma path+query; POST firma el body exacto). Config en
caliente: `^CONFIG("ddp_peer")` + `^CONFIG("ddp_hmac_key")`; utilidad `%DS`
(estado/pull/push). **Validado NAS↔hub** (10.0.0.10:8081, vm_api): health ✓ ·
pull TESTF2 ✓ (aplicado local) · push ✓ (hub aplicó) · roundtrip ✓.

### 5.7 F2b/F2c — HTTP/TLS directo + refs DDP + hub SQL-directo (14-sep-2026)

- **HTTP/TLS en el nodo**: build con minreq+rustls para ARMv7 soft-float —
  compila, enlaza y ejecuta (medido en NAS: HTTPS a internet OK, RSS 1,4→2,4 MB,
  cero SIGILL). La LAN queda bajo allowlist `^CONFIG("http_allow")` (el guard
  SSRF del core ya respeta `LUMEN_HTTP_ALLOW`; el nodo lo cablea en caliente).
- **Refs DDP (montajes)**: `^CONFIG("mount",NS)=NS_remoto` → `$G/$O/$D` del ns se
  sirven del hub bajo demanda (chunks de hijos, caché LRU acotada), sin volcar
  nada a la PDB local. `%DM` + `$DEVICE("ddp:cache")`. `$D` exacto (10/11) con
  `has_value`/`has_children` reales del server.
- **Hub vm_api SQL-directo** (causa raíz de lentitud, medida): cada request
  ejecutaba M → el MVM cargaba la PDB entera (211.567 filas/254 MB) en RAM
  (~1,5 s/request); los pulls hacían `_m_get`/`_m_has` por nodo (85 s KANBAN
  raíz). Fix: `_collect/_push/_cordone/_allocate` → SQL directo con
  encode/decode_subkey; `ThreadingHTTPServer` + `_WRITE_LOCK` (contador atómico);
  launcher con stdout a fichero (deadlock de pipe). Medido: health
  **1.500→26 ms**, raíz **85 s→64 ms**, chunks 38-54 ms.
- **Verificado end-to-end (x86↔hub)**: `$G("niche_4","name")` = «Consola MVM»
  (42 ms), `$O` lista niches, `$D` 10/1 exactos, escritura local persiste,
  push/allocate OK. Commit local lumen-protocol `7e8ea3b`.

### 5.8 Suite de tests en M + hallazgo DNS y retry (14-sep-2026)

- **Suite narrativa** (`tests/`: rutinas `T01NODO…TCRONICA` + runner + evidencia):
  8 casos que usan TODAS las piezas del nodo desde M — `^SYSINFO`, PDB, refs DDP,
  `ddp:push`/`%DS`, `http:get` (LAN + Jina), `llm:call` y escala (2.000 filas +
  recorrido remoto). Ejecutada en destino: **8/8 · pico RSS 1,6–3,2 MB** (256 MB
  de RAM). Respuestas reales generadas por el nodo en `T06`/`TCRONICA`.
- **Hallazgo DNS**: la resolución de musl en la NAS falla ESPORÁDICAMENTE
  (~1 de cada N lookups, «Try again»/`EAI_AGAIN`, siempre ~101 ms) mientras
  `nslookup`/python3 (glibc) resuelven bien. Diagnóstico con sondas propias
  (`dnsprobe/`, 12 rondas main+thread): ni threads ni shim — fallo aislado y el
  MISMO lookup 20 ms después OK (rate-limit/pérdida del primer salto UDP DNS).
- **Fix**: `minreq_send_retry` en el core (host.rs) — reconstruye la request y
  reintenta hasta 3 veces con backoff SOLO errores de lookup/conexión (aplicado
  a `http_full_request`, `do_llm_call` y `smith_llm_call`). Con el retry, la
  suite quedó 8/8 estable (T06 cayó antes justo en un hipo).
- **Multi-`-r`**: el CLI acepta `-r dir1 -r dir2` (rutinas + tests).

### 5.9 F4 — El nodo late solo: tareas programadas DSM (14-sep-2026)

- **3 tareas registradas** en el planificador de DSM
  (`/usr/syno/etc/synoschedule.d/root/{4,5,6}.task` — el dir es del grupo
  `administrators` → el usuario del nodo gestiona los ficheros SIN sudo;
  `synoschedtask --sync` sí requiere sudo):
  - **LUMEN heartbeat** (id=4) — cada **15 min** → `f4/run.sh hb` → `%HB`
    (sella `^TNODO("corazon")` + push al hub).
  - **LUMEN sync** (id=5) — cada **hora** → `f4/run.sh sy` → `%SY`
    (push `^TNODO` + `^CRONICA` al hub).
  - **LUMEN watchdog** (id=6) — cada **hora** → `f4/run.sh wd` → `%WD`
    (pico RSS + filas → `^SALUD`; alerta si pico > 64 MB).
- **Verificación E2E** (`synoschedtask --run id=N check_time=0 check_status=0`):
  - heartbeat → `latido 67827,5451 -> hub` · push `{"success": true, "count": 3}`
  - sync → TNODO (3) + **CRÓNICA (10 nodos)** → «sync hecho»
  - watchdog → `salud: pico 1.3 MB · 77 filas` (pico real `--mem`: 1.7 MB)
  - **roundtrip del hub**: `origen: NAS02 (DS216se)` + latido ✓
- **Cómo funciona el scheduler de DSM 7.1**: la CLI `synoschedtask` no tiene
  `--add`; las tareas viven como ficheros `N.task` (clave=valor; el comando va
  en `cmd=` **base64**) en `synoschedule.d/root/`; `--sync` recarga el demonio.
- **Pitfall**: scripts `.sh` copiados desde Windows llegan con CRLF →
  `/bin/sh^M: bad interpreter`; `sed -i 's/\r$//'` obligatorio en el deploy.
- Evidencia cruda: `f4/evidencia/{hb,sy,wd}.log` · artefactos: `routines/%HB.m`
  `%SY.m` `%WD.m` · `f4/run.sh` · `nas_f4_tasks.py` · `nas_f4_sudo.py`.

### 5.10 LUMEN conversacional (--chat) + router gratis ($0) (14-sep-2026)

- **`--chat`**: consola en lenguaje natural → responde **LUMEN** (persona de
  los libros + contexto vivo: nodo/versión/PDB/filas/pico/hub). `/m <cmd>` M
  directo · `/ayuda` · `/salir`. La consulta se rutea por **`%MR`**.
- **`%MR` (patrón ecos/simulador)**: prueba modelos **OpenRouter `:free`** en
  orden (`^LLMFREE(1..N)`): nemotron-3-super-120b → ultra-550b → nex-n2.5-pro →
  lightning → gemma; **solo si TODOS fallan** → DeepSeek (excepcional). Stats
  en `^ROUTER("stats")`; silencioso con `^QUIET("mr")=1`. `minimax-m3:free` ya
  no existe (verificado); se usan los gratis que van bien.
- **Verificado en la NAS**: «Soy LUMEN, el nodo que reside en la NAS Synology
  DS216se…» (46 s en frío / 2,3 s) y «el estado del nodo se consulta con %SS»;
  router: free_ok=2 · fail=0 (nemotron-3-super-120b, **$0**).
- **Quircs M-Light cazados** (para futuras rutinas): `$L(str,",")` devuelve
  longitud, no piezas; `$P` fuera de rango **repite** la última pieza (no
  devuelve `""`); `D` sin argumentos seguido de código en la misma línea rompe
  el parser; **3+ args en el label de entrada no bindean** (máx 2); un
  `^QUIET` residual de un proceso abortado silencia los siguientes.

### 5.11 F5 — Agentes: roster, creación nativa y voz prestada (14-sep-2026)

El nodo entra al **registro de agentes del ecosistema** (`^AGENTES("routing")`):

- **Rutinas M nuevas** (puras, portables): `%AG` (roster nodo + ecosistema;
  `D ^%AG("R")` → `ddp:pull` y refresca), `%NA` (crear agente nativo — identidad
  vía `%MR` gratis — + `^PERSONALITY` + routing `"nodo"`; ficha con `D ^%NA(slug)`),
  `%AV` (voz prestada: `$DEVICE("ddp:agent")` → `POST /ddp/agent/chat` del hub
  con HMAC; resuelve workers y modos de Poli; tiempo de espera 120 s).
- **Core** (`lumen-m-light`): acción `ddp:agent` en `host.rs` + timeout de lectura
  configurable en `ddp_client.rs`.
- **Chat** (`main.rs`): modos `/ag`, `/ag <slug>`, `/nuevo slug: brief`,
  `/voz slug: msg`; el system prompt pasa a ser la identidad del agente activo
  (`^PERSONALITY(slug,"identity")`). **`--chat <slug>`** (o `--chat=slug`)
  **arranca ya en modo agente** — verificado en la NAS: `(vigia) »` responde en
  su voz, `/ag` lista los 24 agentes, `/ag lumen` vuelve (evidencia
  `f5/evidencia-chat-agente.txt`).
- **F5c — agencia del chat**: rediseño de prompts = persona + **CONDUCTA**
  (nunca recetas M; ofrecerse; anti-invención) + **contexto vivo RAG-lite**
  (nodo/filas/pico, hub+último latido, agentes, `^SALUD`, `^CRONICA`, stats del
  router, lista REAL de rutinas y devices) + protocolo **`§HACER`**: el modelo
  propone un comando, el chat pide confirmación («sí») y **LO EJECUTA** (las
  expresiones sueltas tipo `$DEVICE(…)` se envuelven en `W …,!`), devolviendo el
  resultado al modelo para que lo cuente en su voz. Verificado local: fetch real
  de `https://example.com` (200) iniciado por el propio chat. Lección: al
  inyectar texto en strings M, doblar comillas y **no dejar comillas huérfanas**
  (una `"` suelta en la plantilla cerraba el string y el `;` comentaba el resto).

**3 bugs reales del core cazados con el E2E** (19/19 tras los fixes):

1. **Strip de marcadores DO por SUBCADENA** (vía `D ^RUTINA(args)`): quitaba
   `" D S"`/`" D F"`/… de líneas como `D SUB^X` → los labels que empiezan por
   `S/I/F/D/K/Q/N/W/Z` se comían la `D` (`undefined variable: SUB^…`). Fix:
   exigir **palabra completa**. Solo afectaba a la vía inline.
2. **`exec_for` pisaba `state.ip` al ceder** (device/LLM dentro de un FOR): el
   `run_slice` hacía `ip -= 1` sobre el ip pisado → **underflow** cuando la
   llamada estaba en el índice 0 de un programa one-shot (muerte a los ~100 ms
   con «completed · 2 slices»). Fix: no pisar `state.ip` cuando `inline_depth > 0`.
3. **Resume de frames inline anidados**: con `D ^NA` → `D ^MR` (dos frames con
   `first_line=1`) el resume cogía el frame **más profundo** (`position`). Fix:
   `rposition` (el último) — cada nivel consume su frame.

**Hub** (`vm_api.py`): `_agent_registry_get` hacía lookup exacto por subkey
canónica, pero el MVM escribe con terminador `\xff` extra → «no registrado».
Fix: **fallback tolerante** (escaneo del rango `routing` + comparación por
subkey decodificada). Hub reiniciado con el fix el 14-sep.

**Verificado en la NAS** (evidencia en `f5/`): roster con **23 agentes** del
ecosistema (+ `vigia` local = 24) · `vigia` creado en la propia NAS (identidad
994 chars, $0, 9,5 s) · **voz prestada NAS→porto**: *«Recibido, Porto operativo.
Mensaje íntegro vía DDP desde el nodo NAS DS216se — sin ruido ni truncamiento en
el payload.»* (~28 s; primera prueba 68 s con análisis de datos reales del
ecosistema). Batería completa tras el deploy: **22/22** (+1 negativo esperado).
E2E local aislado (hub test :8199 + eco): **19/19**.

### 5.12 F6 — TUI, %SS top y defaults (14-sep-2026)

- **Defaults** (`apply_defaults`): sin `-p`/`-r` el binario carga `mini-pdb.db` +
  `routines/` (cwd o junto al binario). Los tests pasan rutas explícitas (sin cambio).
- **`sys:top`** (core, `host.rs`): `$DEVICE("sys:top")` → `pid/uptime_s/rss_kb/hwm_kb/
  threads/fds/cpu_ticks/cpu_pct/load1-5-15/mem_total_kb/mem_avail_kb` leídos de
  `/proc` (Linux); en otros S.O. solo `pid`.
- **`%SS` v2**: SYSTEM STATUS estilo MSM con proceso, sistema, PDB, jobs (%WD/%SY/%HB),
  DDP, router y agentes. **Quirk cazado**: `$P` de M-Light devuelve el string ENTERO
  cuando el delimitador no existe (no «») → guarda `I $P(T,K_"=",1)=T Q "n/d"`
  (mismo patrón que `$$EXT^%AG`).
- **`/top [n]`**: `D ^%SS` en bucle (2 s), limpia pantalla en tty (ANSI).
- **TUI**: `paint()`/`spinner_start()`/`answer()` — naranja 256 (`38;5;173`), dim,
  spinner «✻ ✳ ✶» en hilo con verbos, acciones `⏺ hacer(...)`, resultados `⎿` (8
  líneas máx), bala `⏺` en respuestas. Todo plano si `!isatty` (pipes intactos).

### 5.13 F7 — RAG local TF-IDF (14-sep-2026)

- **Core** (`host.rs`): `$DEVICE("rag:query","pregunta",[ns],[k])` — lee
  `^RAG("doc",id,"texto")` de `self.values`, tokeniza (lowercase + alnum +
  stopwords ES + ≥3 chars), calcula df/idf y puntúa Σ tf_norm·idf² por doc;
  devuelve líneas `— [id] (s=…) texto`. `rag:stats` → `docs=N;chars=M`.
  Sin red y sin dependencias — válido para ARMv7 musl + 256 MB.
- **`%RAG`**: `D RAGIDX^%RAG("CRONICA")` (indexa `^CRONICA(ts,"texto")` →
  `^RAG("doc","CRONICA:ts",…)`), `D ^%RAG("pregunta")` (contexto → `%MR` con
  *«responde breve, cita [id], no copies»*), `D ^%RAG("stats")`. En el chat:
  `/rag`, `/ragidx`; el contexto vivo incluye el estado del corpus.
- **Verificado NAS**: 5 docs reales de la crónica (1714 chars) → respuesta
  sintetizada con citas («entre 56 y 71 filas… latido del hub por DDP…
  llm:call») vía free; y por el chat `/rag` (21 s free). Corpus = ns `^RAG`
  → sincronizable por DDP.
- Nota: los modelos free a veces parafrasean de más o copian el contexto; el
  prompt pide brevedad (1-3 frases) y cita.

**F7b — libros indexados (14-sep-2026)**: `build_books_rag.py` extrae el texto de
`libros-cadenceslab/dist/libro/<libro>/<cap>/index.html` (`<article id="readerContent">`),
trocea 3.200 chars (solape 200) → `corpus_rag.m` (**12 libros, 189 caps, 570 docs,
1,48 MB**). Import en la NAS ~130 s (21× el PC — ARM softfloat) y **push al hub**
(`D ^%DS("RAG","U")` → `{"success": true, "count": 1000}`). Retrieval con el corpus
completo: 192 ms (PC) · **820 ms (NAS)**. Preguntas verificadas: *«Smith… router
destinado a enlazar con otra PDB… [V10-LA-MAQUINA:c13:p2]»* · *«La octava capa…
insinuada por el modelo de Marina… [V10-LA-MAQUINA:c18:p1]»*. ⚠️ Lección paramiko:
los procesos largos en la NAS mueren al desconectar. Se lanzan con `setsid nohup`,
la entrada desde `/dev/null` y en segundo plano; el avance se sigue por polling en
la misma sesión (reanudar es idempotente).

### 5.14 F8 — Device SSH: el nodo tiene manos (16-sep-2026)

Idea de Gonzalo (15-sep): «quiero las MVM tengan un Device telnet o ssh». PoC
SSH implementado y verificado E2E por la mañana del 16-sep:

- **Core** (`lumen-m-light`): módulo nuevo `ssh.rs` + arm `"ssh"` en
  `MemoryHost::device_call` (feature gate `ssh`, opt-in; no entra en WASM).
  `$DEVICE("ssh:exec","user@host","comando",[timeout_s])` spawnea el cliente
  `ssh` del sistema (`BatchMode=yes`, `ConnectTimeout=8`, `accept-new`,
  `ServerAlive…`), drena stdout/stderr con cap de 4 KB, timeout duro
  (15 s def / 120 máx) con kill; salida combinada + `[ssh rc=N]` si ≠0.
  Allowlist `^CONFIG("ssh_allow")` (separada por comas, `user@host`);
  `localhost` siempre permitido. 4 tests unitarios (`--features ssh` → 4/4).
- **Rutina** `%SH`: `D ^%SH` (ayuda + allowlist), `D TOP^%SH` (demo), y
  `D ^%SH("user@host","comando")` (exec libre).
- **E2E verificado**:
  - PC→NAS desde el MVM x86: `DESDE-MVM en NAS02 como admin` (975 ms).
  - **NAS (ARM, binario desplegado)**: `D TOP^%SH` → uptime real vía ssh
    localhost (723 ms); `D ^%SH("localhost","uname -a; echo demo-ok")` →
    `Linux NAS02 3.2.101 armv7l GNU/Linux synology_armada370_216se`.
    El residente `--cron` fue relanzado por el keeper con el binario nuevo.
- **Piezas**: clave ed25519 propia de `admin` generada EN la NAS (añadida
  a su `~/.ssh/authorized_keys`; HOME=`/var/services/homes/admin`) y clave
  del PC subida por paramiko.
- ⚠️ **SFTP del DSM deshabilitado** → subidas por `cat-over-ssh` (sesión
  paramiko: `exec_command("cat > fichero")` + `sendall`); swap del binario en
  uso con el truco `mv -f`.
- Fase 2: telnet (legacy LAN) · promoción de `ssh` a feature default si
  convence · más hosts en `^CONFIG("ssh_allow")`.

## 6. Reproducción

```bash
# 1. Sembrar las PDBs (wrapper Python del ecosistema)
python seed_mini.py
python seed_mini.py --db mini-pdb-2k.db  --extra-rows 2000
python seed_mini.py --db mini-pdb-10k.db --extra-rows 10000

# 2. Build local
cargo build --release

# 3. Cross para la NAS (SOFT-FLOAT obligatorio)
#    Por Docker: la vía `cargo zigbuild` NO está disponible en la máquina de
#    desarrollo (zig no instalado) y se abandonó tras comprobarlo. La imagen
#    messense/rust-musl-cross trae rustc + musl-cross con gcc soft-float.
#    Target dir FUERA del repo para no ensuciarlo.
MSYS_NO_PATHCONV=1 docker run --rm \
  -v "$PWD":/home/rust/src \
  -v C:/Users/gonzalo/ct-build-armv7:/home/rust/target \
  -e CARGO_TARGET_DIR=/home/rust/target \
  -w /home/rust/src \
  messense/rust-musl-cross:armv7-musleabi \
  cargo build --release --target armv7-unknown-linux-musleabi
# coste medido: 10 m 32 s (2026-12-11, L13)

# 4. Verificar el ELF antes de enviarlo: EM_ARM, flags 0x5000200 (soft-float),
#    estático, 32 bits. Un hard-float muere con SIGILL en la primera operación.
python C:/Users/gonzalo/elfcheck.py \
  C:/Users/gonzalo/ct-build-armv7/armv7-unknown-linux-musleabi/release/lumen-mvm

# 5. Despliegue (SSH). La NAS NO tiene subsistema sftp: `scp` falla con
#    "subsystem request failed on channel 0". Se envía por tubería y se
#    comprueba el hash en destino.
cat lumen-mvm | ssh nasdedavid@192.168.1.14 'cat > /volume1/backup/neferu/lumen-mvm.new'
ssh nasdedavid@192.168.1.14 'chmod +x /volume1/backup/neferu/lumen-mvm.new && sha256sum /volume1/backup/neferu/lumen-mvm.new'
```

## 7. Trazabilidad

- Decisión: thinking server (nodo mínimo sujeto a medición → **medido y aceptado**).
- Kanban: `task_133` (nicho «Consola MVM») · `task_141` (F2c + hub SQL-directo).
- Skill: `mvm-rust-dev` §«CLI mínimo» + `references/cli-minimo-nas.md`.
- Repo: `github.com/GonzaloMonzonC/lumen-mvm` (privado). El histórico
  `github.com/GonzaloMonzonC/mvm-nas` quedó **archivado en solo lectura** el
  2026-12-11: no mandar ahí a nadie, era el mismo servidor con otro nombre.

## 8. Próximos pasos (opcionales)

- [ ] Heartbeat programado en la NAS (DSM Task Scheduler) como demo continua.
- [ ] Commit upstream de los parches locales de `lumen-m-light` (stubs `minreq` + guarda anti-desbordamiento en `eval_expr`).
- [ ] Ejecutar `nas_battery.py` tras cada cambio del binario (v6: 36 casos; v5 verde 14-sep-2026).
- [x] HTTP/LLM en el nodo: **hecho** (minreq+TLS, F2b — keys del LLM por env del proceso).
