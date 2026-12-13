# Diagnóstico operativo

Guía por **síntoma**. Cada entrada dice qué comprobar primero, cuál es la causa
habitual y cómo se arregla. Las cifras están medidas en nodos reales; sirven para
saber si lo que ves es normal o no.

> **Regla de la casa**: antes de concluir, mide. Cuando una medición da un
> resultado escandaloso, lo primero que se revisa es el instrumento.

---

## El nodo va lento o deja de responder

**Comprueba, en este orden:**

```bash
# 1. ¿está vivo y cuánto lleva?
curl -s http://127.0.0.1:8140/health

# 2. ¿qué hace el proceso?
$DEVICE("sys:top")          # CPU, RSS, hilos, fds
# o desde el sistema:  top -p <pid>

# 3. ¿cuánto lee del disco?
cat /proc/<pid>/io          # read_bytes creciendo rápido = algo recorre la base
```

**Causa habitual 1: un trabajo periódico recorre la base entera.**
Un `--cron` que enumeraba las claves de la base cada 30 s leyó **327 GB en cinco
días** en un nodo con 256 MB de RAM. Tras cambiarlo para que recorriera solo los
hijos que necesita (`$ORDER`), la lectura cayó a **0 KB cada 30 s** y la carga del
sistema pasó de **8,29 a 0,86**.

*Comprobación*: mira los intervalos en `^CRON` y qué hace cada trabajo. Un trabajo
que recorre un global grande con frecuencia es siempre sospechoso.

**Causa habitual 2: la base no cabe en la memoria disponible.**
Con 242 MB de RAM, una base de 76 MB y una caché de 93 MB, el nodo entra en *page
churn*: consultas que tardaban **8 ms** pasaron a **45 s**.
*Comprobación*: compara RSS, tamaño de la base y caché. Si la suma se acerca a la
RAM, ese es el problema antes que el modelo.

---

## El disco se llena sin motivo aparente

**Comprueba** el directorio temporal y las carpetas del usuario:

```bash
du -sh /tmp/* 2>/dev/null | sort -h | tail -10
```

Las bases de prueba de LMDB reservan **1 GB de mapa cada una** y no se borran
solas. Veinticuatro de ellas ocupaban **24 GB** en un equipo de desarrollo.
*Arreglo*: borrar las de pruebas antiguas y evitar que los tests dejen la carpeta
en el temporal del sistema.

---

## No se puede recompilar o sustituir el binario

**En Windows, `os error 5` al compilar no es falta de disco**: es el `.exe`
**en ejecución**, que no se puede sobrescribir.

```
error: failed to remove `...\lumen-mvm.exe`
Caused by: Acceso denegado. (os error 5)
```

*Arreglo*: parar el proceso (o la tarea programada), o apartar el binario antes de
compilar. En un servidor, parar la tarea **antes** de copiar.

**«Resource temporarily unavailable» al compilar** es agotamiento de procesos, no
de memoria: demasiados procesos hijos vivos (contenedores, compilaciones previas,
nodos). *Arreglo*: cerrar lo que no se use antes de culpar al compilador.

---

## LMDB: el mapa tiene un tope

En **32 bits** el mapa de LMDB no puede pasar de ~**1400 MB**. Si la base crece más,
no se puede abrir en ese nodo.
*Comprobación*: tamaño del fichero de datos frente a `LUMEN_LMDB_MAPSIZE_MB`.
*Arreglo*: compactar, podar, o mover esa base a un nodo de 64 bits.

Para compactar hay que recordar que **LMDB no devuelve páginas al sistema**: se
compacta copiando a una base nueva. Cuando el corpus se puede reconstruir, volver
a cargarlo es la compactación más limpia.

---

## Hay procesos duplicados o huérfanos

**Comprueba** quién arranca el proceso y con qué padre:

```bash
ps -o pid,ppid,etime,cmd -p <pid>     # ppid=1 → lo lanzó un supervisor
```

Dos o tres procesos del mismo nodo compitiendo por la misma base es habitual
cuando hay un supervisor externo (tarea programada, servicio, cron del sistema)
que relanza lo que se cae. *Arreglo*: localizar el supervisor y quedarse con una
sola vía de arranque; un nodo, un proceso.

---

## El gateway contesta pero inventa

Este es el fallo más silencioso: **el nodo responde con seguridad y sin citar**.

**Comprueba**:

```bash
curl -s http://127.0.0.1:8140/v1/stats     # ¿qué modelo y qué rutas?
lumen-mvm -p nodo.db -e 'W $DEVICE("rag:stats"),!'      # ¿hay corpus?
```

Dos causas, y conviene descartarlas en este orden:

1. **El corpus no llega al modelo.** El síntoma medible es `prompt_tokens`: sin
   inyección son ~21; con el corpus, ~351. Si ves 21, el contexto está vacío.
2. **El alcance del corpus está mal configurado.** `rag_scope` filtra por prefijo
   de id: `*` significa *todo*, pero si se trata como prefijo literal no encuentra
   nada. El nodo sigue contestando — de memoria.

*Comprobación fina*: baja el umbral a 0 en una consulta directa
(`$DEVICE("rag:query","…",4,"",0)`) y mira si hay resultados que el umbral estaba
descartando.

---

## Un nodo está expuesto sin autenticación

**Comprueba** que el binario no acepta publicarse sin credenciales:

```bash
lumen-mvm -p nodo.db --serve --bind 0.0.0.0 --port 8142
# [llmsrv] RECHAZADO: --bind 0.0.0.0:8142 sin token.
```

Si arranca, es un binario antiguo: actualízalo. La comprobación está en el
arranque: sin token, el proceso no levanta fuera de loopback.

**Y al revés**: el device HTTP bloquea direcciones privadas y loopback (anti-SSRF).
Un nodo no puede ser usado como puente hacia tu red interna. Si necesitas permitir
un host concreto, se hace con una lista explícita (`^CONFIG("http_allow")`), no
desactivando la comprobación.

---

## Entre nodos: dos caminos que no son iguales

| Camino | Qué exige |
|---|---|
| `mcp:call` | credencial: clave LUMEN o firma de flota |
| `mcp:run` | **firma de flota obligatoria**, rutina con prefijo `MCP`, y `seq` contra replay |

Si una llamada entre nodos devuelve `no autorizado`, el problema no es la red: el
par no está en `^FLOTA`, su clave no coincide, o la herramienta exige firma y se
está llamando sin ella. Ver [`../servidor-llm/05-flota-mcp.md`](../servidor-llm/05-flota-mcp.md).

---

## El corpus y su índice: `%DOCTOR`

Antes de tocar nada del RAG, el veredicto. `%DOCTOR` **no arregla: mide y dice**.
Deja el resultado en `^DOCTOR` (lo lee el panel), una línea histórica en `^SALUD`
y devuelve el texto por pantalla:

```
OK - corpus 31971 docs | docmap 31971 | n_index 31971 | deriva 0 | state ready | built 1797115467
```

Comprueba cuatro invariantes y las informa **todas**: un doctor que se calla el
segundo fallo obliga a ejecutarlo dos veces.

| invariante | qué significa si falla |
|---|---|
| `state = ready` | sin índice el RAG va por scan: 1,5 s por consulta en vez de 5 ms |
| `deriva = 0` | `n_index` no cuadra con el docmap real |
| `docmap = corpus` | hay trozos sin entrada en el mapa, o al revés |
| `built_unix > 0` | no hay meta: el índice nunca se publicó |

```bash
# en el nodo, con su base y su directorio de rutinas
lumen-mvm -p pdb.lmdb -r rutinas -e 'D ^%DOCTOR'
```

Dos tropiezos que cuestan horas:

- **`D ^%DOCTOR` ejecuta la rutina en modo inline**, y en ese camino el motor no
  resuelve una función local sin cualificar: hay que escribir
  `$$V^%DOCTOR(...)`. El síntoma es `unknown label V in ` con el nombre de
  rutina vacío.
- **La copia de `^RUTINAS` manda sobre el fichero `.m`.** Si se editó la rutina,
  hay que reimportarla con `--recargar-rutinas` (relee disco y hace upsert,
  `[N rutina(s) de FICHERO volcadas]`); si no, se depura código que no se ejecuta.

Qué mide cada campo y cómo se construye el índice: `docs/servidor-llm/04-memoria-rag.md`.

## Lista de comprobación: «el nodo no responde»

1. `curl /health` — ¿responde? Si no, el proceso no está sirviendo: mira el log de
   arranque.
2. `ps` — ¿cuántos procesos hay? ¿cuál es el padre?
3. `sys:top` / `top` — ¿CPU, memoria, fds?
4. `/proc/<pid>/io` — ¿está leyendo del disco sin parar?
5. Tamaño de la base frente a la RAM disponible.
6. `^CRON` — ¿qué trabajos corren y cada cuánto?
7. Solo entonces: ¿el modelo, la red, el proveedor?
