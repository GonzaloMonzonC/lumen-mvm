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

## Expertos: cuatro nodos que saben lo suyo

Un nodo es una fila: corpus, clave y criterio. Cuatro ejemplos medidos, cada uno
con su corpus **disjunto**, en [`examples/expertos/`](examples/expertos/):

| Nodo | Sabe de | Corpus | Medido |
|---|---|---|---|
| **Maat** | el lenguaje M: rutinas, intérprete, dónde rompe | 89 rutinas `%*` + 14 tests + guía | dato@4 **28/30** |
| **Seshat** | almacenamiento: LMDB, compactación, semillas | 15 ficheros · 400 trozos | dato@4 **29/30** · doc@4 100 % |
| **Thot** | red: descubrimiento, MCP, claves, exponer un nodo | 15 ficheros · 602 trozos | dato@8 **87 %** |
| **Sorus** | la PDB: espacios de nombres, estructura, patrones | 4 documentos · 81 trozos | — |

La regla que vale más que cualquier demo: **si el dato no está en el corpus, el
nodo se calla y dice por qué** — cuántos trozos descartó y con qué puntuación:

```
RAG: sin resultados · n=0;bajo_umbral=27;max_bajo=0.33;umbral=0.50;docs=1760
```

Y los nodos colaboran con **ejecución remota firmada** (ed25519 + `^FLOTA` +
`seq` contra replay): Thot pide a Seshat evidencia de su corpus y la cita.

## Herramientas que no son de fiar sin medir

| Herramienta | Qué hace |
|---|---|
| `tools/manual_mvm.py` | manual del MVM desde el fuente: usos contados, líneas literales, citas de los docs. Sin LLM |
| `tools/espacios_pdb.py` | mapa de los 151 globales: usos, ficheros y forma de sus subíndices |
| `tools/banco_ids.py` | 22 preguntas que nombran un símbolo (`%AG`, `$O`, `llm:call`) con su documento esperado |
| `tools/casos.py` | ejecuta una rutina en PDB limpia, con tope de tiempo, y compara contra la verdad |
| `tools/audita_pdb.py` | audita la **forma** del código propuesto contra el censo real (`pdb:censo`), sin ejecutarlo |

### Código generado: cuatro puertas antes de promoverlo

`EVOLUCIONA` ya **propone** rutinas con el LLM del nodo y no las ejecuta. Para
llegar a promoverlas hacen falta cuatro puertas, y tres ya están:

1. **Propuesta** — el nodo escribe y declara qué globales toca.
2. **Auditoría de forma** — `tools/audita_pdb.py` compara los `^GLOBAL(subs)` del
   código con la estructura real del sistema. Caza lo que un LLM hace sin querer:
   inventar un espacio de nombres, o recorrer el nivel equivocado. Determinista,
   sin ejecutar nada.
3. **Ejecución aislada** — `tools/casos.py`: PDB nueva (la única frontera real:
   no hay *namespaces* que impidan un `K ^CONFIG`), tope de tiempo fuera del
   intérprete, y comparación con casos escritos a mano.
4. **Promoción y firma** — solo si pasa los casos y no degrada los bancos.

Medido con la primera propuesta real:

| Rutina | Auditoría de forma | Ejecución |
|---|---|---|
| la que generó Maat (`NODECNT_MALO`) | **aviso**: `^RAG(SET)` recorre el nivel 1 con una variable, pero ahí solo hay `doc` | devuelve **1**, esperado 3 → **falla** |
| la correcta | sin hallazgos | 3 → **pasa** |
| bucle infinito | — | **tiempo agotado (3 s)**, proceso matado |

El testigo **nunca lo escribe quien propone el código**: si el mismo LLM declara
la rutina y el resultado esperado, puede escribir algo que devuelve 1 y un testigo
que espera 1.

## Documentación

| Documento | Qué cuenta |
|---|---|
| [`docs/manual-mvm.md`](docs/manual-mvm.md) | **manual del MVM**: cada intrínseca y cada device con sus usos medidos, ejemplos literales y citas. Generado del código |
| [`docs/pdb/espacios-de-nombres.md`](docs/pdb/espacios-de-nombres.md) | mapa de las 151 globales: usos, ficheros y forma de sus subíndices. Generado del código |
| [`docs/como-funciona-todo.md`](docs/como-funciona-todo.md) | el sistema completo de punta a punta |
| [`docs/auto-mejora-self.md`](docs/auto-mejora-self.md) | el bucle de `%SELF` que **ya existe**, y el testigo que le falta |
| [`docs/guia-repl-y-limitaciones.md`](docs/guia-repl-y-limitaciones.md) | lo que el intérprete hace y lo que **no** hace |
| [`docs/cron-interno.md`](docs/cron-interno.md) | el ciclo de trabajos dentro del nodo |
| [`docs/exponer-un-nodo.md`](docs/exponer-un-nodo.md) | sacar un nodo a la red sin regalar el gateway |
| [`docs/operacion/incidentes-medidos.md`](docs/operacion/incidentes-medidos.md) | diez fallos reales con su medición: la lista de comprobación cuando algo va lento |
| [`docs/servidor-llm/`](docs/servidor-llm/) | el gateway compatible con OpenAI: diseño, alias, claves, flota y MCP |
| [`examples/expertos/`](examples/expertos/) | los cuatro expertos: corpus disjuntos, los tres actos y las puertas del código generado |

Los dos primeros **no se editan a mano**: se regeneran con `tools/manual_mvm.py`
y `tools/espacios_pdb.py`.

## Estado

- Probado en producción sobre Synology DS216se (ARMv7) y x86-64.
- Flota de 4 nodos certificada con 25 pruebas: independencia, identidad, RAG
  propio, indexación y MCP entre pares.
- El gateway **no** delega herramientas del cliente; expone su propio MCP.

## Licencia

Doble licencia, a tu elección: **MIT** o **Apache-2.0**.
Ver [`LICENSE`](LICENSE), [`LICENSE-MIT`](LICENSE-MIT) y [`LICENSE-APACHE`](LICENSE-APACHE).
