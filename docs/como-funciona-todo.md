# Cómo funciona todo esto

**Una guía para técnicos que no conocen el sistema**

28 de septiembre de 2026

---

> **A quién va dirigido.** A alguien que programa, que entiende lo que es un LLM y
> que sabe lo que es una API — pero que **no conoce este sistema**. Si ya lo
> conoces y solo quieres arrancar, ve a [`empezar.md`](empezar.md).
>
> Aquí no se supone nada. Y cuando algo es raro, se explica **por qué** es así.

---

## 1. La idea, en un minuto

Imagina que en vez de desplegar agentes en la nube, **los metes en ordenadores que
la gente tiene tirados**: un portátil de 2010, una NAS de 2011, el PC del salón.

Eso es este sistema. Y lo hace con tres decisiones que lo separan de lo habitual:

1. **El agente vive DENTRO de la máquina, no en un servicio.** El «sistema
   operativo» **es** el agente. No hay aplicación que instalar.
2. **Un aparato flojo se apoya en otro.** Si una máquina no puede pagar un
   LLM —o simplemente no tiene la clave—, **le pide la respuesta a otro nodo de la
   red** — sin llevar ninguna
   credencial encima.
3. **El código que ejecutan los agentes es un lenguaje viejo y raro**, y eso es a
   propósito (te cuento por qué en §4).

### Lo que hace falta para arrancar un nodo

- **Y si ya tienes un sistema operativo, no necesitas nada de eso**: hay un 
  de Windows, un , y binarios estáticos para Linux, ARM, ARM64, i686 y MIPS.
- **La vía del USB** (para una máquina sin sistema): un USB de 2 € o un CD, y un
  ordenador con 2 GB de RAM.
- **En ningún caso**: instalador, disco, o cuenta en ningún sitio.

---

## 2. Las tres capas (y por qué son tres)

El fallo más común al explicar esto es mezclar tres cosas que están separadas a
propósito:

```
     ┌─────────────────────────────────────────────────┐
     │  EL PROTOCOLO           lumen-protocol          │
     │  cómo hablan los agentes entre sí               │
     │  MIT · público · multi-lenguaje                 │
     └───────────────────────┬─────────────────────────┘
                             │  es una librería
                             ▼
     ┌─────────────────────────────────────────────────┐
     │  EL MOTOR               M-Light · MVM · PDB     │
     │  un intérprete de M (Rust) + su máquina + su BD │
     └───────────────────────┬─────────────────────────┘
                             │  se compila dentro
                             ▼
     ┌─────────────────────────────────────────────────┐
     │  EL METAL           lumen-mvm / LUMEN OS        │
     │  la ISO · el init · los drivers · los agentes   │
     │  privado · hardware real                        │
     └─────────────────────────────────────────────────┘
```

**El protocolo** define *cómo hablan* los agentes. Es público y MIT.
**El motor** es la implementación de ese lenguaje: un intérprete de M con su
máquina virtual y su base de datos.
**El metal** es lo que corre en tu aparato: el arranque, los drivers, la red, los
agentes concretos y los secretos del ecosistema.

> **¿Por qué separado?** Porque el metal tiene secretos (claves, tokens, la red
> de casa) y el protocolo **no puede tenerlos** si quiere ser un estándar que
> cualquiera audite. Es la misma separación que la de POSIX y un kernel concreto:
> uno se lee y se critica, el otro se ejecuta en tu máquina.

**Y en el metal hay dos repos más** que conviene tener claros: el **nodo** (el
binario que ejecuta) y **el que sirve a los demás** (la puerta, §5).

---

## 3. Un nodo por dentro

Cuando arrancas el USB, pasa esto en **unos 18 segundos**:

```
1. El kernel de Linux arranca (BIOS o UEFI, da igual)
2. Se monta un sistema de ficheros EN MEMORIA (RAM)  ← no hay disco
3. El "init" —el primer proceso— no es un init normal:
   EL INIT *ES* EL NODO
4. Detecta el hardware (red, pantalla, discos) y lo DICE en pantalla
5. Arranca el nodo: la consola, y la puerta si está configurada
```

### Las piezas por dentro

| Pieza | Qué es | En una frase |
|---|---|---|
| **M-Light** | el intérprete de M | ejecuta el código de los agentes |
| **MVM** | la máquina virtual | el motor que lo hace correr con control |
| **PDB** | la base de datos | memoria jerárquica, herencia de MUMPS |
| **Las rutinas `%…`** | 84 programas en M | el «sistema operativo» cognitivo |
| **Los *devices*** | 19 acciones nativas | lo que el M puede hacer (§6) |

**Todo esto cabe en ~15 MB de RAM.** Medido, no estimado.

### Y un detalle que sorprende: la memoria no se guarda

La PDB vive **en RAM**. Al apagar, se pierde. **Es a propósito**: el aparato puede
no tener disco. Y la solución no es añadir uno, es **prestar la memoria** de otro
nodo (§7).

---

## 4. Por qué M, un lenguaje de 1966

Aquí está la decisión más rara del sistema, y tiene motivos concretos.

**M** (MUMPS) es un lenguaje de los años 60 que sigue funcionando donde casi todo
lo demás murió: hospitales, bancos, sistemas que llevan décadas sin parar. Es
**feo de leer** y **extraordinariamente fiable**.

**Por qué se usa aquí:**

| Motivo | Qué aporta |
|---|---|
| **Un solo binario** | el intérprete y los datos caben juntos, sin dependencias |
| **Nativo para jerarquías** | la memoria de un agente es un árbol, y M ya lo era |
| **Datos y código en el mismo sitio** | el agente puede **escribirse a sí mismo** |
| **Determinismo** | se puede acotar la ejecución: con gas, con semilla, y **reanudable** |
| **Ya está probado** | lleva 60 años aguantando cosas peores que un portátil de 2010 |

> **Y el apellido «M-Light» es honesto**: no es M entero. Es un M moderno con las
> partes peligrosas acotadas y ejecución controlada. **Un M que cabe en 256 MB y no
> se puede desbocar.**

**Todo lo que hace un agente se escribe así:**

```m
; crear un agente y hacerle una pregunta al LLM
D ^%NA("vigia","Un agente que vigila el nodo y avisa si algo va mal")
W $G(^PERSONALITY("vigia")),!
```

---

## 5. La red: cómo los nodos se ayudan

### El problema

Un nodo necesita un LLM para hablar. **Un LLM cuesta dinero y necesita una clave.**
Si metes la clave dentro de la imagen que grabas en el USB, **se filtra**: cualquiera
que coja el USB la tiene.

### La solución: uno paga y reparte permisos

```
   ┌──────────────────────────────────────────┐
   │   EL NODO-PUERTA                         │
   │   (aquí vive la clave, y no sale)        │
   │                                          │
   │   clave del proveedor  ← secreta         │
   │   tokens del círculo   ← repartibles     │
   └────────────────▲─────────────────────────┘
                    │  "aquí tienes mi token"
                    │  (revocable; NUNCA la clave)
   ┌────────────────┴─────────────────────────┐
   │   CUALQUIER NODO DE LA LAN               │
   │   (no lleva ninguna credencial real)     │
   └──────────────────────────────────────────┘
```

**Es un router de LLM con control de acceso.** El nodo-puerta guarda la clave
—y **solo él la usa**— y reparte **tokens con nombre**: `juan:tok-abc`. Si alguien
abusa, **se le corta su token** sin tocar al resto.

**Configurar un nodo cliente son dos líneas:**

```m
S ^CONFIG("llm_url_openrouter")="http://10.0.0.14:8140/v1/chat/completions"
S ^CONFIG("llm_key_openrouter")="<token del círculo>"
```

**Y es simétrico**: quién sirve y quién consume lo decide la configuración, no la
arquitectura. **Cualquier nodo puede ser puerta.**

> ⚠️ **El detalle que cuesta una tarde a todo el que llega**: el servidor
> **lee su token AL ARRANCAR**. Si cambias la clave y no reinicias, **sigue
> usando la vieja en memoria** — y te da «token inválido» **con el token correcto**.
> Si te pasa eso, reinicia el servicio antes de dudar del token.

### El bridge: entrar en un nodo sin SSH

Además de la puerta LLM, cada nodo puede exponer un **bridge** — una API HTTP que
**ejecuta M dentro del nodo**:

| Ruta | Qué hace |
|---|---|
| `/health` | ¿está vivo? |
| `/run` | **ejecuta código M en ese nodo** |
| `/term` | consola interactiva |
| `/rag` | consulta su conocimiento |

**Esto es lo que permite operar cualquier nodo sin meterle un servidor SSH** — lo
que en una máquina vieja es una necesidad y en una moderna es una ventaja de seguridad. Y
va **con su propia clave**, porque un bridge es ejecución remota: trátalo como tal.

---

## 6. Lo que un agente puede hacer: los *devices*

Un *device* es una capacidad nativa del sistema, que el M invoca como si fuera una
función del lenguaje. **Hay ocho familias, 19 acciones:**

| Device | Qué le da al agente | Ejemplos |
|---|---|---|
| **`llm:`** | **el LLM como instrucción del lenguaje** | `call` `fork` `await` `free` `lat` |
| **`http:`** | **internet** (TLS nativo, sin dependencias) | `get` `post` |
| **`ddp:`** | **los otros nodos** (memoria de red) | `push` `pull` `agent` `health` |
| **`rag:`** | **su propio conocimiento** (TF-IDF local, sin nube) | `query` `stats` |
| **`sys:`** | su propio estado | `top` |
| **`ssh:`** | las máquinas de la red | `exec` |
| **`spawn:`** | procesos | `run` |
| **`zroutines:`** | **su propio código** | `save` |

**Dos cosas que merecen explicación porque son las que hacen que esto sea un
sistema y no un script:**

**`llm:fork` + `llm:await` — el LLM no bloquea.** El agente **lanza** la llamada y
**sigue trabajando**; cuando la respuesta llega, la recoge. Por eso la consola
sigue respondiendo mientras el LLM piensa.

**`llm:lat` — la latencia, desglosada.** En vez de «tardó 2,5 segundos», dice
*«llamada 1,1 s · planificación 0 s · base de datos 1,4 s»*. **Poder medir por
tramos es lo que permite mejorar cada tramo.**

### Y el motor no se queda colgado

Un intérprete normal se bloquearía esperando la red. Éste no: los devices
asíncronos **ceden el control** y el motor **vuelve a entrar** hasta que la tarea
termina, **con un presupuesto de tiempo por comando**. La ejecución es **acotable y
reanudable** — se puede interrumpir y continuar.

> ⚠️ **Y un aviso que está grabado en el propio código**: ese presupuesto es **por
> comando, no por llamada**. Una rutina que haga diez llamadas al LLM **lo agota** y
> **el resto no se ejecuta, en silencio**. La solución es partir el trabajo en
> tandas. **Si escribes rutinas M, tenlo presente.**

---

## 7. Los agentes: quién vive dentro

**Aquí está lo que no aparece en otros documentos**, y es lo que da sentido a todo
lo anterior.

### Cómo se representa un agente

Tres cosas, y conviene distinguirlas:

```
^PERSONALITY("slug")        = "Eres X, ..."      ← la IDENTIDAD (quién es)
^AGENTES("routing","slug")  = "local" | "nodo" | "<otra MVM>"  ← DÓNDE VIVE
%MR                          el router de LLM      ← con qué MODELO piensa
```

**`^AGENTES("routing", …)` es la pieza clave**: es una **tabla de enrutado**. Dice,
para cada agente, si vive **en este nodo**, si es **de otra máquina virtual MVM**,
o si es local. **Cuando hablas con un agente, el sistema mira ahí y decide dónde
enviar el mensaje.**

### Las cuatro familias de agentes

| Familia | Dónde vive | Cómo se llega a ella |
|---|---|---|
| **1. Los del nodo** | dentro del propio aparato | `D ^%NA("slug","brief")` los **crea**; la identidad la genera el LLM |
| **2. Los de nodo-a** | en la NAS (nodo-puerta) | por la red: es el nodo que sirve LLM al resto |
| **3. Los de Poli-MVM** | en otra MVM | **por DDP** (`$DEVICE("ddp:agent")`) |
| **4. Los externos (Workers)** | en Cloudflare, fuera de casa | por URL, con `tom_worker_url` |

**Y el sistema las trata igual**, porque todas acaban en la misma tabla de enrutado.

### Crear un agente en el nodo (paso a paso)

```m
D ^%NA("vigia","Un agente que vigila el nodo y avisa si algo va mal")
   → "creando agente 'vigia' — identidad via %MR (gratis)..."
   → "agente 'vigia' creado · 994 chars · via free"
```

**Lo que acaba de pasar**: el nodo **le pidió al LLM una identidad** (un texto en
segunda persona con propósito, estilo y límites), la **guardó** en `^PERSONALITY`,
y **lo registró** en la tabla de enrutado como agente **de este nodo**.

### Hablar con un agente de OTRA máquina (voz prestada)

```m
D ^%AV("porto","¿cómo va todo por ahí?")
   → el nodo envía el mensaje POR DDP a la otra MVM
   → POST /ddp/agent/chat
   → "Recibido, Porto operativo. Mensaje íntegro vía DDP desde el nodo NAS..."
```

**Esto es lo que se ha verificado en hardware real** (~28 s de ida y vuelta): **el
nodo de la NAS habló con un agente de Poli-MVM**, cada uno con su identidad y su
memoria, **sin compartir credenciales**.

> **Es lo que en el mundo del software llamarías federación de agentes** — pero
> aquí cada agente es un vecino con su casa, no un inquilino en tu servidor.

### Los agentes de ficción (el *canon*)

Hay además **16 personalidades literarias** del universo de las novelas (Marina,
Poli, Smith, Eco, La Guardiana, Ptah nodo-a…). **Son agentes como los demás** — misma
identidad, misma tabla de enrutado — **con dos diferencias prácticas**:

1. **Tienen corpus**: su conocimiento sale de los libros, consultado por `rag:query`
   (búsqueda TF-IDF local, sin nube).
2. **Sirven de reparto**: es útil tener personajes con carácter fijo para probar el
   sistema, porque se comportan de forma reconocible.

### La consola: cómo se habla con todo esto

```
/ag                    lista los agentes (del nodo + del ecosistema)
/ag otilio             hablas COMO ese agente
/nuevo vigia: <brief>  creas uno
/voz porto: <mensaje>  voz prestada a otra MVM
--chat vigia           arranca ya en modo agente
```

---

## 8. Todo junto: qué pasa cuando escribes algo

```
   Escribes:  "resume lo que sabemos del proyecto X"
        │
        ▼
   ┌──────────────────────────────────────────────────┐
   │  1. El nodo busca el CONOCIMIENTO local          │
   │     rag:query  →  BM25 sobre el corpus           │
   │     (0 ms de red: el corpus está aquí)           │
   └──────────────────┬───────────────────────────────┘
                      │
                      ▼
   ┌──────────────────────────────────────────────────┐
   │  2. Compone el prompt con ese contexto           │
   │     y llama al LLM  →  llm:fork (no bloquea)     │
   └──────────────────┬───────────────────────────────┘
                      │
                      ▼
   ┌──────────────────────────────────────────────────┐
   │  3. Si NO tiene clave propia, la pide a la PUERTA│
   │     POST /v1/chat/completions con SU token       │
   │     (el nodo nunca ve la clave del proveedor)    │
   └──────────────────┬───────────────────────────────┘
                      │
                      ▼
   ┌──────────────────────────────────────────────────┐
   │  4. La puerta elige MODELO (cadena: gratis→pago) │
   │     y responde. El nodo mide: llamada/pacing/PDB │
   └──────────────────┬───────────────────────────────┘
                      │
                      ▼
   Respuesta, mientras el nodo sigue vivo y atendiendo
```

### El paso 1 tiene dos velocidades

El corpus se puede recorrer de dos maneras, y **la respuesta es la misma** (mismos
trozos, mismo orden: comprobado por hash):

| | qué hace | medido con 31.971 trozos (dic-2026) | re-medido L13, 20.010 trozos (2-ene-2027) |
|---|---|---|---|
| con índice (`state=ready`) | consulta el índice invertido | **5,5 ms** | **2,4 ms** |
| sin índice (`state=ausente`) | recorre los trozos uno a uno | **1.548 ms** | **145,5 ms** |

Mediana de 3 pasadas, misma consulta y misma respuesta en ambos modos (mismo trozo,
`s=1.42`). El corpus de la re-medición es menor (20.010 vs 31.971 trozos), así que el
ratio no es directamente comparable: ahí **61×** (145,5 / 2,4 ms) frente a 283× en el
corpus grande. Lo que sí es comparable: el motor actual es ~2× más rápido por trozo.
Índice construido en **806,9 ms** en este corpus (el doc citaba 11,8 s para el grande).

Un nodo recién cargado **no tiene índice**: se construye aparte
(`$DEVICE("rag:index:build")`, 11,8 s para ese corpus) y se comprueba con
`$DEVICE("rag:index:stats")`. Como el resultado no cambia, la única señal es el
reloj; `%DOCTOR` lo dice de una vez. Detalle en `docs/indexar-tu-corpus.md`.

**Y si el aparato no tiene nada de eso** — ni red, ni clave, ni LLM — **sigue
siendo un nodo**: ejecuta M, guarda memoria, se sincroniza cuando vuelva la red.
**Degradar con elegancia es parte del diseño.**

---

## 9. Estado: qué hace el sistema hoy

Medido el 10-dic-2026 en x64 (Windows) y ARMv7 (DSM). Cada línea, con su cifra.

**El motor**

| Capacidad | Medición |
|---|---|
| MVM con el juego de rutinas del sistema | 123 rutinas cargadas |
| Recuperación BM25 con citas | 2.046 documentos, ~90-150 ms por consulta |
| Abstención cuando no hay contexto | responde `NO_CONSTA` y no improvisa |
| Censo de la base sin exponer contenido | `pdb:censo`, agregados en una llamada |
| Lectura sin escritura | `--ro`: lee todo, no persiste nada |

**El gateway**

| Capacidad | Medición |
|---|---|
| Compatible OpenAI (`/v1/chat/completions`) | probado con cliente estándar |
| Inyección de corpus en la respuesta | `prompt_tokens` 21 → 351 al activarla |
| Claves, alias y presupuestos | 9 API keys activas en un nodo |
| Se niega a publicar sin autenticación | rechaza `--bind 0.0.0.0` sin token |

**La red**

| Capacidad | Medición |
|---|---|
| Anuncio firmado en la LAN | UDP multicast, capacidades con firma ed25519 |
| Dos nodos por URL pública, NAT por medio | asus en red móvil → neferu, 830 ms |
| Registro de un par verificando su clave | 4 caminos (correcto y tres rechazos) |
| Directorio de flota (faro) | alta y listado, deduplicado por nodo |
| Llamada entre nodos sin credenciales repartidas | `mcp:call` firmado: el censo de otro nodo, sin token |
| Foro entre nodos | presencia con TTL, salas, mensajes y cursor `desde N` |
| Tres máquinas por Internet | L13, asus y neferu: escritura 2,0 s · lectura 0,65 s |

**Cuatro nodos expertos** (`examples/expertos/`), mismo binario, corpus disjuntos:
lenguaje M, almacenamiento, red/MCP y base de datos. Recuperación con cita medida
por banco de preguntas.

**El foro y la UI**

| Capacidad | Medición |
|---|---|
| Salas públicas y privadas | con clave entra; sin clave o con clave falsa, no |
| Escritura desde el navegador | formulario con clave de cortesía → autor `web` |
| UI servida por el nodo | `/foro`, HTML desde la PDB, sin build ni framework |
| Rutas dinámicas | `/r/hola` sirve HTML de `%HOLA` sin token; ruta desconocida → 401 |
| Panel como ruta dinámica | `/admin` → `%ADMIN`: salas, presencia y rutas, sin recompilar |
| Moderación por lápida | `foro_borrar` marca `estado=borrado`; el texto no se sirve y la numeración no se mueve |
| Consulta abierta | `/foro.json` da los mensajes sin firma, y **excluye las salas con clave** |

---

## 10. Glosario mínimo

| Término | Qué es |
|---|---|
| **Nodo** | la máquina convertida en agente; también el proceso que corre en ella |
| **MVM** | la máquina virtual donde viven los agentes (hay varias en el ecosistema) |
| **PDB** | la base de datos del nodo: globales jerárquicos, herencia de MUMPS |
| **M-Light** | el intérprete de M moderno, en Rust |
| **Device** | una capacidad nativa que el M invoca (`llm:call`, `rag:query`, `pdb:censo`…) |
| **Rutina `%…`** | un programa en M del sistema (`%RAG`, `%PEER`, `%SELF`…) |
| **Corpus** | los documentos que el nodo puede citar, con su `ruta#n` |
| **Experto** | un nodo cuyo corpus es un dominio concreto; sabe de eso y de poco más |
| **Censo** | resumen de la forma de una base (espacios, claves, profundidad) sin su contenido |
| **Faro** | directorio de nodos: guarda quién está y en qué URL; nunca transporta datos |
| **Puerta** | el nodo que guarda la clave del LLM y reparte tokens |
| **Bridge** | API HTTP para **ejecutar M** en un nodo remoto, sin SSH |
| **DDP** | el protocolo de sincronización de globales entre nodos |
| **Testigo** | el resultado esperado con el que se valida código generado |
| **RAG** | búsqueda por relevancia sobre el corpus local (BM25) |

---

## 11. Por dónde empezar a leer

```
Quiero ARRANCAR un nodo          →  empezar.md
Quiero ENTENDER el lenguaje      →  manual-mvm.md
Quiero el SISTEMA completo       →  este documento, de arriba abajo
Quiero saber qué NO hace         →  guia-repl-y-limitaciones.md
Quiero la RED y el NAT           →  ../lumen-protocol/docs/adr/ADR-005-salto-de-nat.md
Quiero OPERAR remoto             →  exponer-un-nodo.md
Quiero un nodo experto           →  examples/expertos/
Quiero el gateway                →  servidor-llm/
```

---

> **El resumen en una frase, si solo te llevas una cosa:**
>
> **Un agente portátil —un binario, o un USB— que corre en cualquier sitio, que no
> lleva ninguna credencial encima, y que aun así piensa, recuerda, busca en internet
> y habla con sus vecinos.**
>
> **Y la letra pequeña, que es la que da confianza**: se ha probado en el caso más
> duro —hardware viejo, redes domésticas, memoria escasa—. **Los aparatos viejos son
> el banco de pruebas, no el destino: si aguanta ahí, en moderno va sobrado.**
