# Operación de nodos LUMEN — incidentes medidos

Registro de fallos **reales**, con la medición que los demuestra y el arreglo que
los cerró. No es teoría de sistemas: es lo que le pasó a estos nodos y cómo se
detectó. Sirve como corpus para un experto de operación y como lista de
comprobación cuando algo «va lento» o «no responde».

Regla de la casa: **una cifra sin fecha, máquina y unidad no entra aquí.**

---

## 1. Un cron leyó 327 GB en cinco días

**Síntoma**: la NAS con 242 MB de RAM se saturaba; load average 8,29; IO wait
6,07; el nodo tardaba en responder.

**Causa**: `run_cron` hacía, cada 30 s, un recorrido completo de la LMDB de 76 MB
—tres veces por tick— para sembrar `^CRON`, enumerar trabajos y podar `^NODOS`.
No era el trabajo de los jobs: era el barrido.

**Medición**: un proceso huérfano con 5 días de vida llevaba **327 GB leídos**
(`/proc/<pid>/io`). Tras el arreglo: **0 KB cada 30 s**, load 8,29 → **0,86**,
IO wait 6,07 → **0,68**.

**Arreglo**: enumerar hijos con `$ORDER` en vez de recorrer todo (`hijos()`), y
podar `^NODOS` solo cuando toca.

**Cómo se diagnostica**: `cat /proc/<pid>/io` y comparar `read_bytes` entre dos
lecturas separadas 30 s. Si crece decenas de MB, es un barrido, no un job.

---

## 2. Veinticuatro directorios de 1 GB en Temp

**Síntoma**: disco al 93 % en el equipo de desarrollo, sin archivos grandes
visibles.

**Causa**: 24 directorios `lumen_lmdb_test_*` de **1 GB cada uno** en `%TEMP%`,
de 43 horas antes. Los tests de LMDB crean un mapa de 1 GB y **no lo borran**:
es un defecto de higiene de los tests, no del runtime.

**Medición**: 24 GB solo de esos directorios; otros 7,5 GB de cachés; total
recuperado **28 GB** (95 % → 88 %).

**Lección**: antes de culpar a `node_modules` o a wrangler (40 MB en realidad),
mirar el tamaño de los artefactos de test. Un mapa LMDB reserva su tamaño
máximo aunque esté casi vacío.

---

## 3. `os error 5` al compilar en Windows no es disco lleno

**Síntoma**: `cargo build` falla con «Acceso denegado (os error 5)» al enlazar.

**Causa**: el `.exe` de destino está **en uso** por un nodo que sigue corriendo.
Windows no permite sobrescribir un ejecutable abierto.

**Arreglo**:

```bash
mv lumen-mvm.exe lumen-mvm.exe.locked   # apartar mientras corre
cargo build --release --bin lumen-mvm
```

**No confundir con** `LNK1318` (ese sí es disco lleno). Y `rm -rf` no sirve en
Windows para directorios: `rmdir /s /q`.

---

## 4. `Resource temporarily unavailable` al compilar

**Síntoma**: `bash: fork: retry: Resource temporarily unavailable`; los comandos
mueren a mitad.

**Causa**: demasiados procesos vivos a la vez (contenedores de compilación ARM,
`cargo`, `rustc`, nodos sirviendo) en un equipo con poca memoria libre.

**Arreglo**: matar los residuales antes de compilar.

```bash
for img in lumen-mvm.exe cargo.exe rustc.exe; do taskkill /F /IM $img; done
```

**Señal de que no es el código**: la compilación no falla por un error de Rust,
falla por un `fork` que no obtiene recursos.

---

## 5. LMDB en 32 bits: el mapa tiene tope

En ARMv7 el espacio de direcciones limita el mapa de LMDB a **~1.400 MB** (el
propio motor lo dice al fallar: «¿mapa menor que el fichero? mapsize=N MB · en 32
bits el tope es 1400»). Una base mayor que eso **no se puede abrir** en un nodo
de 32 bits, por mucha RAM que tenga.

---

## 6. Procesos huérfanos con `ppid=1` y crons duplicados

**Síntoma**: tres procesos `--cron` a la vez, todos con `ppid=1`, solo uno
lanzado por nosotros.

**Causa**: un lanzador externo (Programador de tareas de DSM) los relanzaba. Su
base, `/usr/syno/etc/esynoscheduler/esynoscheduler.db`, es **solo-root**: no se
puede leer como `nasdedavid`.

**Lección**: cuando un proceso reaparece, no es magia ni un bug del binario: hay
un supervisor. Y si no se puede leer como usuario, hay que mirarlo en la interfaz
del sistema.

---

## 7. `--serve` sin token escuchando en `0.0.0.0`

**Síntoma**: `/v1/models` respondía **200 a cualquiera de la LAN**, sin token. El
log decía «(solo dev)» pero no lo aplicaba.

**Arreglo**: el binario **se niega a arrancar** si no hay autenticación y el bind
no es loopback. La comprobación mira las dos fuentes reales: `LUMEN_LLM_TOKEN` y
`^CONFIG("llm_tokens")` — si solo mirase la variable de entorno, los nodos que
autentican por PDB no arrancarían.

**Verificación**: con token **200**, sin token **401**.

---

## 8. El gateway respondía sin el corpus y nadie lo notó

**Síntoma**: el modelo contestaba con conocimiento general («ARB = Adaptive
Replacement Cache») preguntas que el corpus sí cubría.

**Causa**: `^CONFIG("rag_scope")="*"` se pasaba al device como **filtro**, y el
filtro es una lista de **prefijos de id**: buscaba ids que empiezan por `*` y no
encontraba ninguno. Contexto vacío, en silencio.

**Medición**: `prompt_tokens` **21** (solo la pregunta) frente a **351** con el
arreglo, y respuestas con cita real (`[DOC:ROADMAP-CONSOLA-DDP:p4]`).

**Lección**: para saber si el RAG está inyectando, mirar `prompt_tokens`; un
número pequeño es la prueba de que el modelo está solo.

---

## 9. Base grande, RAM pequeña: *page churn*

NAS con **242 MB de RAM**, base de **76 MB**, caché de LMDB de **93 MB**. El
sistema entra en *page churn* y las respuestas pasan de **8 ms a 45 s**.

**Lección**: el motor ocupa poco (1,3 MB de RSS), pero **el nodo crece con su
base**. «Pocos megabytes» es cierto para el binario, no para el nodo con datos.

---

## 10. Ejecución remota: dos devices y una firma

- `mcp:call` **no firma**; `mcp:run` **sí** (ed25519 con `LUMEN_CLAVE`).
- `^FLOTA` se lee **al arrancar**: sembrarla no basta, hay que reiniciar.
- El mensaje firmado es `MCP-RUN/v1\n<clave>\n<rutina>\n<ts>\n<seq>`, con ventana
  de ±300 s y `seq` creciente contra replay.
- Solo se ejecutan rutinas con prefijo `MCP`: la ejecución remota está limitada
  por lista blanca.

**Y un límite del lenguaje**: `%RAG` **cede el turno** en la llamada al LLM, así
que una rutina remota devuelve `[Yielded]` antes de tener la respuesta. Por eso
el par devuelve **evidencia** (trozos con `[id]`), no una respuesta generada.

---

## Lista de comprobación cuando un nodo «no responde»

1. `/health` y `/v1/models`: ¿responde y en cuánto? (>1 s ya es síntoma)
2. `/proc/<pid>/io` dos veces separadas 30 s: ¿está leyendo disco sin parar?
3. `ps` con `ppid`: ¿hay duplicados o huérfanos?
4. `df -h` y tamaño de `%TEMP%` / `/tmp`: ¿artefactos de test?
5. `prompt_tokens` en una consulta con memoria: ¿el RAG está inyectando?
6. Log del nodo: ¿errores de auth, de clave, de PDB?
