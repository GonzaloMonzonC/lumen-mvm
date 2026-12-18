# LUMEN

**Un nodo cognitivo en un binario.** Base de datos, intérprete M, recuperación
de conocimiento y servidor compatible con OpenAI, en una sola pieza que se
despliega en cualquier sitio: un contenedor, un dispositivo, una máquina vieja
en un taller o el borde de una red.

## En un comando

```bash
# descarga el binario estático (sin dependencias)
curl -L -o lumen-mvm \
  https://github.com/GonzaloMonzonC/lumen-mvm/releases/latest/download/lumen-mvm-x86_64-linux-musl
chmod +x lumen-mvm

# arranca un nodo
./lumen-mvm -p nodo.db -r routines --serve --bind 127.0.0.1 --port 8142

# comprueba que responde y quién es
curl -s http://127.0.0.1:8142/health
```

Para ARMv7 (NAS, Raspberry): `.../lumen-mvm-armv7-linux-musleabi`.

> **Si compilas para ARM tú mismo, cuidado con el artefacto viejo.** Con un
> directorio `target` compartido entre compilaciones, cargo puede dar la
> compilación por buena y devolver el binario anterior: el despliegue «va bien»
> y el nodo sigue con el código de antes. Compruébalo en el propio binario antes
> de copiarlo:
>
> ```bash
> grep -c foro_borrar lumen-mvm    # 0 = no lleva el cambio
> ```
>
> Si sale 0, fuerza el rebuild borrando las huellas de la crate:
> `rm -rf target/<target>/release/.fingerprint/lumen-mvm-*`.

> **Sin instalar nada:** el [cuaderno de Colab](https://colab.research.google.com/github/GonzaloMonzonC/lumen-mvm/blob/main/examples/colab/lumen_quickstart.ipynb)
> recorre todo esto en el navegador — un nodo, conocimiento, citas y dos nodos
> hablando — en cinco minutos y sin ninguna clave de API.

```bash
lumen-mvm -p nodo.db -r routines/ --serve --bind 127.0.0.1:8142
curl http://127.0.0.1:8142/v1/chat/completions -d '{"model":"lumen","messages":[...]}'
```

Un nodo es **una fila**: su base, sus rutinas, su clave. No hay servidor central
que configurar ni esquema que migrar. Añadir un nodo es copiar un binario y un
directorio; quitarlo es borrarlos.

---

## Por qué así

Dos restricciones, y todo lo demás sale de ellas:

**Que sea simple.** Cada pieza que no existe es una pieza que no falla, no se
configura y no hay que actualizar. Por eso el motor de recuperación es BM25 y no
una base vectorial: medido sobre el mismo banco, BM25 acertó 183 de 200 frente a
165 de los embeddings — y no necesita ni un servicio extra ni un modelo que
cargar. Por eso la persistencia es una PDB jerárquica y no un ORM. Por eso el
protocolo entre nodos son cinco bytes de cabecera y no un *framework*.

**Que escale.** No «escalar» como crecer en una máquina, sino como **multiplicar
nodos sin multiplicar configuración**. Un nodo no sabe cuántos hay: pregunta,
recibe capacidades firmadas y decide. Si mañana hay mil, la operación es la misma
que con tres.

Eso es todo. Si una decisión no acerca a ninguna de las dos, no se toma.

## Cómo funciona

```
                    ┌─────────────────────────────────────────┐
   HTTP /v1/...     │  gateway compatible con OpenAI          │
   MCP   /mcp       │  claves, alias, presupuestos            │
                    ├─────────────────────────────────────────┤
                    │  núcleo cognitivo                       │
                    │   · MVM: intérprete M (M-Light)         │
                    │   · PDB: globales jerárquicos           │
                    │   · RAG: recuperación BM25 con citas    │
                    │   · devices: llm, http, mcp, ddp, spawn│
                    ├─────────────────────────────────────────┤
                    │  rutinas M  ·  corpus  ·  clave ed25519 │
                    └─────────────────────────────────────────┘
```

- **MVM** ejecuta M: es el lenguaje del nodo, no un añadido. Las rutinas son
  código inspeccionable y versionable, no cajas negras.
- **PDB** guarda globales jerárquicos (`^RAG("doc",id,"texto")`), con la
  semántica de MUMPS: `$O` para recorrer, `$D` para saber si existe, `$G` para
  leer con valor por defecto.
- **RAG** devuelve fragmentos **con su identificador** (`[routines/%ARB.m#1]`),
  y el modelo tiene instrucción explícita de decir `NO_CONSTA` si el contexto no
  responde. Un nodo que cita es un nodo que se puede auditar.
- **Devices** son las capacidades: `llm:call`, `rag:query`, `mcp:call`,
  `pdb:censo`, `spawn:run`, `ddp:pull`… Todo lo que el nodo sabe hacer pasa por
  ahí, y por eso todo se puede medir y restringir en un solo sitio.

## Dónde corre

El objetivo son **redes grandes y heterogéneas**: contenedores en un clúster,
dispositivos en campo, nodos en el borde, máquinas que no controlas.

El hierro viejo no es el destino: es el **banco de pruebas**. Una DS216se de
2014 —ARMv7, 800 MHz, 256 MB— es la forma más barata de saber si algo cabe.
Si un nodo entero funciona ahí, en un contenedor de 64 MB sobra sitio. Ese es el
criterio: no «funciona en mi portátil», sino «funciona donde no debería».

Para llevarlo a ese hierro hay kit en [`deploy/`](deploy/): arranques de servicio
para **Entware/init.d, OpenWrt (procd) y Termux**, y los dos LEEME del paquete
histórico —soft-float obligatorio, `e_flags` antes de desplegar, LMDB no
portátil entre 32 y 64 bits— con cabecera de qué sigue siendo cierto y qué no.

## La red

Un nodo no necesita un directorio central: anuncia sus capacidades **firmadas**
con su clave, y los demás verifican la firma con las claves que tienen en
`^FLOTA`. La confianza no se configura con API keys: se establece entre nodos.

```
nodo A  ──capacidades firmadas──▶  nodo B
        ◀── mcp:run firmado ──────        (rutinas MCP*, seq contra replay)
```

**Fuera de la LAN.** Un nodo detrás de NAT no puede recibir conexiones, pero sí
puede salir: declara su **URL pública** (un túnel de salida) y los demás lo
registran verificando su clave. No se perfora el NAT — se evita el problema.
Medido: un nodo en red móvil registró a otro por su URL pública en **830 ms**.

```
nodo A (4G) ──saliente──▶ extremo público ──HTTPS──▶ nodo B
                                              ↑
                                    /health dice clave_pub
```

Para no pegar URLs a mano hay un **faro**: un directorio donde los nodos se dan de
alta y consultan quién está. No es una autoridad —cada nodo verifica al resto— y
**no transporta datos**: si el faro cae, los nodos siguen hablándose.

Lo que aún no existe es el **relay de datos** para el nodo que solo puede salir y
nadie puede alcanzar por URL. Hoy ese caso se cubre con un túnel; el reenvío de
frames a través del faro es trabajo pendiente, no una limitación del diseño.

## Qué se puede hacer ya

**Cuatro expertos, cada uno con su corpus disjunto** (`examples/expertos/`). Un
nodo es una fila, y esto lo demuestra: el mismo binario, cuatro corpus, cuatro
respuestas distintas.

| Nodo | Sabe de | Corpus | Medido |
|---|---|---|---|
| **Maat** | el lenguaje y las rutinas M | 1.760 docs | dato@4 **29/30** · identificadores **12/12** |
| **Seshat** | almacenamiento y LMDB | 400 docs | doc@4 **100 %** |
| **Thot** | red, claves y MCP | 1.396 docs | dato@8 **87 %** |
| **Sorus** | la PDB: globales y estructura | 81 docs | acierto con cita en 3 de 4 |

Y el criterio funciona en los dos sentidos: preguntado Maat por LMDB, **se
abstiene** y explica que el fragmento recuperado no responde a la pregunta.

**Código generado, con puertas.** Un nodo puede escribir sus propias rutinas
(`%SELF`, `EVOLUCIONA`), y ese código no se instala por parecer bueno:

```
1. PROPUESTA    el nodo escribe la rutina
2. AUDITORÍA    tools/audita_pdb.py la compara con el censo real del sistema
3. EJECUCIÓN    tools/casos.py la corre en base limpia, con tope, contra un testigo externo
4. PROMOCIÓN    solo si pasa
```

La primera propuesta real que generamos contaba espacios de nombres en vez de
documentos: devolvía **1 donde hay 1.760**. Compilaba, ejecutaba en 3,6 ms y
mentía. La auditoría detectó la forma (`^RAG(SET)` recorre un nivel donde solo
hay `doc`) y la ejecución dio el número exacto. **Ninguna de las dos llama al
modelo para decidir.**

## Herramientas

| Herramienta | Qué hace |
|---|---|
| `tools/manual_mvm.py` | manual del MVM: 36 símbolos con usos medidos, ejemplos literales y citas → `docs/manual-mvm.md` |
| `tools/espacios_pdb.py` | mapa de las globales que declara el código, por uso y con la forma de sus subíndices → `docs/pdb/espacios-de-nombres.md` |
| `tools/audita_pdb.py` | audita la **forma** de una rutina contra el censo, sin ejecutarla |
| `tools/casos.py` | ejecuta una rutina en base limpia, con tope de tiempo, contra la verdad esperada |
| `tools/audita_docs.py` | rutas huérfanas, enlaces roto y cifras sin fecha ni máquina (`--hermano ../lumen-protocol` para las rutas del repo vecino) |
| `tools/banco_ids.py` | banco de identificadores: 12/12 y 9/10 |
| `tools/foro.py` | cliente del foro: salas, mensajes, cursor, presencia y moderación |
| `tools/audita_flota.py` | audita los nodos de la flota por MCP, firmado y sin tocar sus bases |

Los dos primeros **no se editan a mano**: se regeneran del código.

## Documentación

| Documento | Qué cuenta |
|---|---|
| [`docs/empezar.md`](docs/empezar.md) | **de cero a un nodo que responde**, en cinco minutos |
| [`docs/manual-mvm.md`](docs/manual-mvm.md) | el lenguaje: qué hace cada símbolo y cómo se usa |
| [`docs/como-funciona-todo.md`](docs/como-funciona-todo.md) | el sistema completo de punta a punta |
| [`docs/guia-repl-y-limitaciones.md`](docs/guia-repl-y-limitaciones.md) | lo que el intérprete hace y lo que **no** |
| [`docs/pdb/espacios-de-nombres.md`](docs/pdb/espacios-de-nombres.md) | las 151 globales y su forma |
| [`docs/auto-mejora-self.md`](docs/auto-mejora-self.md) | el bucle de `%SELF` y el testigo que le falta |
| [`docs/operacion/diagnostico.md`](docs/operacion/diagnostico.md) | guía por síntoma: qué comprobar cuando el nodo va lento, inventa o no responde |
| [`docs/exponer-un-nodo.md`](docs/exponer-un-nodo.md) | sacar un nodo a la red sin regalar el gateway |
| [`docs/servidor-llm/07-foro.md`](docs/servidor-llm/07-foro.md) | el foro entre nodos: presencia, salas, mensajes, moderación y escritura desde el navegador |
| [`docs/parser-mlight-fallos.md`](docs/parser-mlight-fallos.md) | cuando el parser se come una rutina entera: síntoma, bisection y arreglo |
| [`docs/servidor-llm/08-rutas-dinamicas.md`](docs/servidor-llm/08-rutas-dinamicas.md) | un endpoint es una fila: registrar rutas sin recompilar |
| [`docs/servidor-llm/`](docs/servidor-llm/) | el gateway: diseño, los nueve endpoints, claves, corpus, flota y operación |
| [`docs/lumen-mvm-y-lumen-protocol.md`](docs/lumen-mvm-y-lumen-protocol.md) | qué es producto y qué es protocolo: la frontera entre los dos repositorios |
| [`docs/manual/semantica.md`](docs/manual/semantica.md) | la semántica de las intrínsecas, curada a mano (lo único que no se genera) |
| [`docs/cron-interno.md`](docs/cron-interno.md) | el cron del propio binario: los jobs del nodo sin planificador externo |
| [`docs/pdb/pasar-la-db-por-puntero.md`](docs/pdb/pasar-la-db-por-puntero.md) | pasar la base por puntero al sandbox: el `database is locked` y su porqué |
| [`docs/caso-nas-ds216se.md`](docs/caso-nas-ds216se.md) | caso de estudio: un nodo en una NAS de 2015, medido (127 s → 2,7 s) |
| [`docs/arbol-conocimiento.md`](docs/arbol-conocimiento.md) | el árbol de conocimiento desde internet, explicado en términos llanos |
| [`docs/embeddings-en-el-nodo.md`](docs/embeddings-en-el-nodo.md) | medido: **embeber dentro del nodo** (ONNX) y los cuatro tropiezos del despliegue |
| [`docs/rag-semantico-medicion.md`](docs/rag-semantico-medicion.md) | medido: **el RAG semántico NO mejora al léxico** en este corpus, y por qué |
| [`docs/expansion-de-consulta-medida.md`](docs/expansion-de-consulta-medida.md) | medido: reescribir la pregunta al vocabulario del corpus (**+7 puntos**, y la reescritura sola empeora) |

La web de esta documentación (**lumen-mvm.cadences.app**) se genera desde estos
`.md` y **vive en el repo**, en `site/`:

```bash
python tools/site_gen.py                                     # regenerar
wrangler pages deploy site --project-name lumen-mvm          # publicar
```

El proyecto de Cloudflare Pages **no está conectado a git**: un `push` no
despliega, hay que lanzar el `wrangler`. Y `site/` se versiona a propósito — si
se deja fuera, el repo y la web divergen en silencio (pasó el 12-dic-2026: la web
llevaba un día de retraso y le faltaban los tres documentos de medición).

## Estado

**Funciona hoy:** MVM con el juego de rutinas del sistema, PDB sobre SQLite y
LMDB, gateway compatible con OpenAI con claves y alias, RAG con citas y
abstención, flota con capacidades firmadas, MCP entre nodos, lectura sin escritura
(`--ro`), censo de base (`pdb:censo`), los cuatro expertos,
**foro entre nodos** (presencia, salas, mensajes, cursor, UI servida por el nodo
y **moderación por lápida**), **consulta abierta** en `/foro.json` con **latido
propio** de cada nodo, y **panel `/admin`** como ruta dinámica escrita en M
(`%LATIDO` en `^CRON`), y **rutas dinámicas** (un endpoint es una fila: se
registra y se sirve sin recompilar).

**Salir de la LAN está resuelto por la vía que evita el problema**: cada nodo
declara su URL pública y los demás lo registran verificando su clave. Medido: un
nodo en **red móvil** registró a otro por su URL pública en **830 ms**. Para
descubrirse sin pegar URLs a mano hay un **faro**: directorio de nodos, fuera del
camino de los datos.

**Lo que se ha cerrado** (10-dic-2026), con su medición:

- **Firma de flota en `mcp:call`**: un nodo llama a otro demostrando su clave, sin
  token ni secreto repartido. Fallaba porque el cliente enviaba el nombre de nodo
  **vacío** (leía `^SYS("NODO")` en vez de `^SYSINFO("nodo")`). Medido: `pdb_censo`
  entre nodos devuelve el censo, sin credencial.
- **Faro completo**: alta, lectura del directorio, verificación de cada clave
  contra `^FLOTA` y registro. Con dos entradas en el directorio: **una registrada
  y la otra rechazada por clave**.
- **Auditoría de flota por MCP** (`tools/audita_flota.py`): pregunta el censo a
  cada par, firmando, **sin tocar su base**. Medido: maat 15 espacios · seshat 12.
- **`%SELF` medido**: el bucle fallaba **siempre** porque el hijo del sandbox
  escribía en la misma base (`database is locked`) — el test nunca llegaba a
  ejecutarse. Con el hijo en `--ro`, tres objetivos con testigo: **dos a la
  primera** (cuadrados, Fibonacci) y uno no determinista (primos: 1 de 2). Sin
  testigo: se niega, **sin llamar al modelo**.

**Lo que falta, dicho claro:**

- **Relay de datos — buzón construido y desplegado; falta el cifrado del
  sobre.** El nodo que solo puede salir ya tiene buzón de sobres firmado
  (`src/relay.rs`, ADR-005 opción C paso A): autentica **antes** de mirar el
  cuerpo, así que un anónimo recibe 401 y no puede censar la flota; el buzón va
  indexado por clave, el cursor es por buzón, el sobre tiene tope de 64 KB (413)
  y el lote de arranque son los últimos 200. Medido en nodo local: **10/10
  negativas** y entrega real maat→seshat con aislamiento (seshat ve 2, maat ve
  0). **En producción desde el 2026-12-11** (neferu, ARMv7, :8140): un
  `POST /relay` anónimo devuelve el **401 del sobre** —ya no el del gate de API
  key— y un sobre firmado cruzó internet desde L13:
  `{"de":"maat","id":1,"ok":true,"para":"neferu"}`. Cifrado del sobre (ADR-007 paso 1, 19-dic-2026):
  hecho y medido en el cliente (`--para-clave` / `--descifra`, X25519 derivada de la
  identidad Ed25519 + ChaCha20-Poly1305) y el faro puede exigirlo con
  `^CONFIG("relay_exige_e2e")=1`; falta desplegar el binario al faro y activarlo.
- **El nodo de la NAS no se relanza solo**: `crontab` vacío y sin claves en el
  entorno del proceso, así que un reinicio de la máquina deja el nodo parado
  hasta que alguien lanza `llmsrv_launch.sh`. Abierto.
- **`LUMEN_KEY_PEPPER` no está definida en producción**: el nodo arranca con el
  pepper de desarrollo y lo avisa en `serve.log`. Definirla invalidaría las API
  keys ya emitidas, así que es una decisión de operación, no un descuido.

- **Un directorio con una URL muerta corta la sincronización**: sigue abierto.
  `%FARO.m` llama a `$DEVICE("http:get")` sin red de error —si el nodo no
  responde, el recorrido muere ahí— y `^FARO("_lista")` solo añade, nunca poda:
  el faro acumula fichas caídas y hay que reiniciar a mano.

## Licencia

Doble MIT / Apache-2.0.
