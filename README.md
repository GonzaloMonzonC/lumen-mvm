# LUMEN MVM — un nodo cognitivo que cabe en 1,3 MB de RAM

Un motor **M-Light** (MUMPS moderno) en Rust con PDB propia, servidor LLM
OpenAI-compatible y servidor MCP, que corre **sin Python** en hardware viejo.

Medido en una **Synology DS216se** (ARMv7, 256 MB de RAM, kernel 3.2): pico de
memoria real **1,3–5,1 MB** según el tamaño de la base.

```
$ lumen-mvm -p pdb.db -r rutinas --serve --port 8140 --bind 0.0.0.0
[llmsrv] http://0.0.0.0:8140 · nodo «lumen» · free+ds · cap 4
```

Un nodo es **un binario** que sirve LLM, guarda memoria y habla MCP con otros
nodos. Nada más. Sin contenedores, sin Python, sin orquestador.

---

## Qué trae

| | |
|---|---|
| **Motor M-Light** | MUMPS moderno en Rust: `$O`, `$D`, `$G`, arrays multidimensionales, `$H`, `$DEVICE` |
| **PDB propia** | SQLite o LMDB. Reemplaza a la PDB histórica con 100× menos memoria |
| **Gateway LLM** | `POST /v1/chat/completions` compatible con OpenAI. Cadena de modelos con caída automática |
| **Servidor MCP** | `POST /mcp` — `node_info`, `pdb_get/set/data/order`, `llm_chat`, `mcp_check`, `mcp_run` |
| **RAG local** | BM25 sobre `^RAG`. Cada nodo indexa **su** corpus; recupera y cita |
| **Flota** | Descubrimiento LAN firmado (ed25519), confianza vía `^FLOTA`, ejecución remota con orden firmada |
| **Consola** | `--chat` (conversación), `--cron` (tareas), REPL con historial y flechas |

## Por qué existe

Los asistentes con memoria suelen pedir un servidor, una base vectorial y Python.
Aquí el nodo **es** el asistente: guarda lo que sabe, lo recupera con RAG, y puede
pedir ayuda a otro nodo de la misma red sin intermediarios.

El caso de estudio —[`docs/caso-nas-ds216se.md`](docs/caso-nas-ds216se.md)— cuenta
el recorrido real: los dos bugs de plataforma encontrados (SIGILL por hard-float,
vDSO de reloj roto en kernel 3.2), el TLS medido en ARMv7 soft-float, y las
mediciones en destino.

## Compilar

Requiere Rust estable. Las dependencias del protocolo vienen por git, así que el
primer `cargo build` clona `lumen-protocol` automáticamente:

```bash
git clone https://github.com/GonzaloMonzonC/lumen-mvm
cd lumen-mvm
cargo build --release
```

Para ARMv7 (el caso que se midió), con la imagen de cross-compile:

```bash
docker run --rm -v "$PWD:/src" -w /src \
  messense/rust-musl-cross:armv7-musleabi \
  cargo build --release --target armv7-unknown-linux-musleabi
```

> ARMv7 **soft-float** (`musleabi`, no `musleabihf`): el PJ4B de la DS216se no
> ejecuta el codegen hard-float. Es el primer bug del caso de estudio.

## Arrancar un nodo

```bash
# consola M
./lumen-mvm -p pdb.db -r routines

# servidor LLM + MCP · SOLO en local (sin token, no sale de loopback)
./lumen-mvm -p pdb.db -r routines --serve --port 8140 --bind 127.0.0.1
```

Para que el nodo sirva a la red local hace falta **un token**: el binario **se niega
a arrancar** en `0.0.0.0` sin autenticación (ADR-002 — un modo «dev» que acepta la
red no es un modo dev, es una puerta abierta).

```m
S ^CONFIG("llm_tokens")="hermes:<token>"     ; usuario:token, coma para varios
```

```bash
# ahora sí, alcanzable desde la LAN y autenticado
./lumen-mvm -p pdb.db -r routines --serve --port 8140 --bind 0.0.0.0
```

La configuración del nodo vive en su propia PDB, no en ficheros:

```m
S ^CONFIG("nombre_nodo")="nodo-a"
S ^CONFIG("llm_key_deepseek")="sk-..."
S ^LLMFREE(1)="modelo-gratis-1"      ; cadena de modelos libres
```

| Clave | Para qué |
|---|---|
| `^CONFIG("nombre_nodo")` | identidad del nodo: `/health` **y** el anuncio de descubrimiento |
| `^CONFIG("nodo_id")` | opcional, solo si quieres que el nombre de red difiera |
| `^CONFIG("llm_tokens")` | tokens de acceso al gateway (`usuario:token`) |
| `^CONFIG("llm_key_deepseek")` | clave DeepSeek (patrón `llm_key_<provider>`) |
| `^CONFIG("tom_worker_url")` | fuente secundaria (Workers AI) |
| `^CONFIG("rag_scope")` | alcance del corpus RAG (`*` = todo, `-` = desactivado) |

El modo del nodo (`free-only`, `free+ds`, `free+ds+tom`) **se calcula del estado**:
no es un literal que se pueda declarar y mentir.

## Red de nodos

Cada nodo anuncia por UDP (firmado) y se registra en `^NODOS`. La confianza se
decide en `^FLOTA` — **nunca automáticamente**: un nodo que aparece en la red no
entra en la flota hasta que alguien escribe su clave.

```m
S ^FLOTA("nodo-b","clave")="<clave_publica_hex>"
```

Con eso, un nodo puede pedir a otro que ejecute una rutina:

```m
S r=$DEVICE("mcp:run","nodo-b","MCPINFO")
```

La orden va firmada (ed25519), con ventana temporal de 300 s y `seq` anti-replay,
y el receptor solo acepta rutinas con prefijo `MCP` de claves registradas.

Detalle completo: [`docs/servidor-llm/10-flota-descubrimiento-mcp.md`](docs/servidor-llm/10-flota-descubrimiento-mcp.md).

## Estado

- Probado en producción sobre Synology DS216se (ARMv7) y x86-64.
- Flota de 4 nodos certificada con 25 pruebas: independencia, identidad, RAG
  propio, indexación y MCP entre pares.
- El gateway **no** delega herramientas del cliente; expone su propio MCP.

## Licencia

Doble licencia, a tu elección: **MIT** o **Apache-2.0**.
Ver [`LICENSE`](LICENSE), [`LICENSE-MIT`](LICENSE-MIT) y [`LICENSE-APACHE`](LICENSE-APACHE).
