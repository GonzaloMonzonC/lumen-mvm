# Operación

## Arrancar

```bash
lumen-mvm -p nodo.db -r routines --serve --bind 127.0.0.1 --port 8142
```

| Flag | Qué hace |
|---|---|
| `-p <ruta>` | la base (SQLite o LMDB según la extensión) |
| `-r <dir>` | directorio de rutinas `.m` |
| `--serve` | modo servidor (sin él, ejecuta `-e` y termina) |
| `--bind <host>` / `--port <n>` | dónde escucha |
| `--ro` | abre la base en **solo lectura**: lee todo, no persiste nada |
| `--solo-rutas` | **nodo de DATOS** (sin gateway): bloquea `/v1/*`, `/mcp`, `/foro`, `/relay`, `/panel`, `/flota` (404) y **permite escuchar en LAN sin token** (ADR-002 se mantiene para el gateway: un nodo de datos no lo es) |
| `--recargar-rutinas` | vuelca las rutinas `.m` del `-r` a `^RUTINAS` (sin esto, un `.m` editado no se re-lee: el mvm reutiliza la copia de la PDB) |
| `-e "<código M>"` | ejecuta y sale (one-shot) |
| `--chat` | consola conversacional |

Sin `--bind` no local **y** sin token, el proceso **no arranca**. Es deliberado.
Con `--solo-rutas` (nodo de datos) no hace falta token aunque escuche en LAN.

## Un nodo de datos (sin LLM)

`--solo-rutas` convierte el nodo en un **servidor de rutas**: cualquier vertical
(`/api/inmo/*`, …) sirviendo datos sin el gateway LLM ni sus rutas. Es lo que
corre en el asus en el 8202 (`inmo.lmdb`, túnel → `inmo-nodos.cadences.app`).

### CORS

El serve responde `Access-Control-Allow-*` a los orígenes de su lista
(`CORS_ORIGENES`) y atiende el preflight `OPTIONS` (204). Un origen fuera de la
lista no recibe `Allow-Origin`.

### Un host por petición (gemelo)

Cada petición atiende con un **host gemelo**: `MemoryHost::gemelo()` clona el
store (comparte el `Env`, re-abre el handle — barato, sin reabrir LMDB) y tiene
sus propios valores. Lo que hay en `^HTTP(<id>, …)` es de esa petición (el
**id de petición** entra en `^HTTP(<id>,…)` y en `$J`; antes el id se fijaba al
arrancar). Las rutinas se invocan `D ^RUTINA(id)`.

Sin `--bind` no local **y** sin token, el proceso **no arranca**. Es deliberado.

## Comprobar que está vivo

```bash
curl -s http://127.0.0.1:8142/health
```

Si responde, el nodo está sirviendo. Si el proceso existe pero `/health` no
responde, mira el log: el arranque imprime cada paso (base, rutinas, rutas, token).

`/health` incluye `"nodo"`, `"version"`, `"uptime_s"`, `"modo"`, `"rutas"`,
`"rag_scope"`, `"clave_pub"`, `"public_url"` y **`"ext"`**: la lista de librerías
nativas cargadas (`$DEVICE("ext:info")`, `{}` si ninguna). El `/panel` tiene su
tarjeta «Librerias nativas (ext)» con lo mismo. Para que `ext:*` exista hace falta
el feature `dll` de `lumen-m-light` (activado en el `Cargo.toml` de lumen-mvm).

## Leer una base sin poder tocarla

```bash
lumen-mvm -p nodo.db --ro -e 'W $DEVICE("pdb:censo"),!'
```

`--ro` es lo que permite dos cosas: auditar la base de otro nodo y **probar código
generado sin instalarlo**. Las escrituras se quedan en memoria y no llegan al
fichero; además evita el bloqueo entre el proceso padre y el hijo.

## Comprobar el corpus

```bash
lumen-mvm -p nodo.db -e 'W $DEVICE("rag:stats"),!'      # docs=N;chars=M
lumen-mvm -p nodo.db -e 'S R=$DEVICE("rag:query","…",4,"",0) W R,!'
```

El sexto argumento (`0`) baja el umbral: sirve para ver **qué hay**, no para
responder. Con el umbral del nodo, un resultado vacío es una respuesta legítima.

## Desplegar

**Windows** — tarea programada que arranca el binario. Para sustituirlo hay que
parar la tarea antes: el `.exe` en ejecución no se puede sobrescribir (`os error 5`).

**ARMv7 (NAS)** — compilación cruzada con `musl-cross` en Docker y copia por SSH.
El binario resultante es estático; no necesita librerías en destino. La receta
exacta, con el coste medido (10 m 32 s) y la verificación del ELF, está en
[`../caso-nas-ds216se.md`](../caso-nas-ds216se.md) §6.

Tres cosas que se aprenden a golpes en esa máquina:

- **No hay sftp**: `scp` muere con `subsystem request failed on channel 0`. Se
  envía con `cat binario | ssh host 'cat > destino'` y se comparan los `sha256`.
- **El binario migra la base al arrancar** (`migra_subindices`): reescribe los
  subíndices que son números canónicos. Antes de sustituirlo, **copia la PDB** y
  prueba el binario nuevo contra la copia en otro puerto.
- **No hay autostart**: `crontab` está vacío y el proceso no lleva claves en el
  entorno. Si la máquina reinicia, el nodo no vuelve solo; hay que lanzar
  `llmsrv_launch.sh` a mano.

**Cualquier sitio** — un contenedor con el binario y la base basta. El nodo no
necesita Python, ni servicio de base de datos, ni dependencias del sistema.

## Cuando algo va mal

| Síntoma | Qué mirar |
|---|---|
| El nodo responde de memoria, sin citas | `rag_scope` y el umbral; comprueba `rag:stats` |
| `prompt_tokens` muy bajo | el corpus no se está inyectando |
| `database is locked` | dos escritores en la misma SQLite; el sandbox debe usar `--ro` |
| Un cambio en una rutina no se aplica | `^RUTINAS` de la PDB gana al directorio `-r`: `K ^RUTINAS` |
| Lentitud creciente en un nodo pequeño | memoria: mira RSS y el tamaño de la base antes que el modelo |
| `no autorizado` entre nodos | el par no está en `^FLOTA` o su clave no coincide |

## Lo que el sistema registra

- **Arranque**: base, rutinas cargadas, capacidades anunciadas, claves activas.
- **Peticiones**: uso por modelo y por clave en `^LLMUSE` / `^LLMQUOTA`.
- **Errores del router**: separados por red y por modelo (`router.stats`).

No hay log de peticiones con contenido: el texto que pasa por el gateway no se
guarda. Si necesitas auditoría de conversaciones, se hace con una rutina que
escriba en su propio espacio, no por defecto.
