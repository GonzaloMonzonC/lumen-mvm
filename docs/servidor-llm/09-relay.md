# El relay entre nodos

Un nodo detrás de NAT tiene una asimetría que rompe todo lo demás: **puede
salir, pero no puede recibir**. Cualquier diseño que necesite una conexión
entrante —un push, una llamada MCP, un webhook— no funciona ahí. La mitad de la
flota está en esa situación.

El relay resuelve eso sin abrir un puerto y sin depender de un tercero: un nodo
público (el **faro**) guarda sobres en un buzón, y cada nodo recoge los suyos
cuando le toca. No es un proxy: nadie mantiene una conexión abierta, así que el
nodo que solo sale funciona igual que el que tiene puerto abierto.

```
emisor   ──POST /relay  (firmado)──▶  faro guarda  (para, de, ts, sobre)
receptor ──GET /relay?desde=N (firmado)──▶  faro devuelve lo suyo desde N
```

## Las dos operaciones

| Operación | Qué hace | Canon de la firma |
|---|---|---|
| `POST /relay` | deja un sobre para otro nodo | `RELAY-ENVIO/v1` · clave, para, **sha256(sobre)**, ts, seq |
| `GET /relay?desde=N` | recoge los sobres propios posteriores a N | `RELAY-LECTURA/v1` · clave, desde, ts, seq |

Las dos exigen firma de nodo **siempre**: `X-Lumen-Clave`, `X-Lumen-Nodo`,
`X-Lumen-Firma`, `X-Lumen-Ts`, `X-Lumen-Seq`. Son los mismos encabezados que ya
usa `mcp:call`, y la verificación es la misma pieza del servidor: ventana de
±300 s, ed25519, y **la clave tiene que estar en `^FLOTA`**.

El `seq` del relay se guarda en `RELAYSEQ`, **separado del `MCPSEQ`** que usa
`mcp:call`. El cliente numera con el reloj en milisegundos; ese valor, metido en
el contador de `mcp_run`, dejaría al nodo sin poder ejecutar rutinas remotas
para siempre. Y el `seq` solo se consume cuando la petición **pasa**: un envío
rechazado no quema el contador del nodo.

### Por qué se firma el digest y no el sobre

Un sobre puede pesar kilobytes. Firmar el hex entero obliga a construir una
cadena gigante en los dos extremos para obtener el mismo resultado; el digest
tiene el tamaño de la clave. Lo que la firma garantiza es lo que importa:
**nadie puede cambiar el sobre sin cambiar la firma**.

### Por qué el destinatario de la lectura sale de la firma

`GET /relay` no acepta ningún parámetro de nodo. Si lo aceptara, el que firma
podría cambiarlo y leer el correo ajeno. No hay campo donde pedirlo, así que
ese fallo no existe. **La identidad sale de la firma, nunca del cuerpo.**

### Por qué la firma se comprueba antes de mirar el cuerpo y `^FLOTA`

Para que un cliente anónimo no pueda distinguir «sobre mal formado» (400) de
«nodo inexistente» (404) de «firma mala» (401): esa diferencia es un censo de la
flota sin credenciales. Orden: **identidad primero, cuerpo y mundo después**.

Por eso el JSON se parsea con tolerancia (`unwrap_or(Null)`): un cuerpo roto
deja `para` y `sobre` vacíos, la firma no cuadra y la respuesta es el mismo 401
que la de un cuerpo perfectamente válido sin firma. Medido: `POST` con
`esto no es json` → **401**, idéntico a `POST` con JSON válido sin firma → **401**.

## Cómo se usa

El cliente está en `tools/relay.py`, con la forma de los demás: la clave del
nodo en el directorio del nodo, y nada más.

```
# maat deja un sobre para seshat (la carga va en hex, ya cifrada por el cliente)
python tools/relay.py --dir ../expertos-demo/maat  --nodo maat \
    --url http://127.0.0.1:8160 envia seshat 00112233

# seshat recoge lo que tiene desde el id 0
python tools/relay.py --dir ../expertos-demo/seshat --nodo seshat \
    --url http://127.0.0.1:8160 recoge --desde 0
```

El buzón de cada nodo lleva su **propio contador de `id`**, que empieza en 1. El
nodo apunta el `id` del último sobre procesado y pide `--desde ese_id`: el faro
devuelve solo lo posterior. `--desde 0` pide el buzón entero, y el entero nunca
pasa de 200 sobres porque la poda recorta por arriba.

Para que un nodo pueda recibir correo, su clave tiene que estar en `^FLOTA`:

```m
S ^FLOTA("seshat","clave")="9a7230b4…"
S ^FLOTA("maat","clave")="62faa302…"
```

Sin esa fila, el envío devuelve `404 el nodo destino … no esta en ^FLOTA` — y
solo lo devuelve **después** de verificar la firma.

## Qué está medido

Sobre un nodo de prueba (`--port 8199`, copia limpia de `maat.db`), con tres
identidades reales de `expertos-demo`: **11-12-2026**, `cargo check` 0 errores,
binario debug.

### Las diez negativas

| Prueba | Resultado |
|---|---|
| anónimo `POST /relay` | **401** · «relay exige firma de nodo» |
| anónimo `GET /relay` | **401** · idéntico |
| anónimo `POST` con **JSON roto** | **401** · idéntico (no revela forma) |
| firma de maat con la clave de seshat | **401** · «firma invalida para la clave declarada» |
| envío legítimo | **200** · `{"ok":true,"id":1,"para":"seshat"}` |
| replay del mismo `(ts, seq)` | **401** · «seq repetido o retrocedido» |
| `ts` 600 s en el pasado | **401** · «fuera de ventana temporal» |
| destino fuera de `^FLOTA`, firmado | **404** |
| destino fuera de `^FLOTA`, anónimo | **401** (no revela) |
| sobre no hexadecimal | **400** |
| maat recoge el buzón | **0** sobres de seshat |

### La entrega real (lo que las negativas no prueban)

Un buzón que no entregara nada **también pasaría las diez de arriba**. Estas
cuatro sí exigen que el sobre llegue al buzón correcto y a ningún otro:

| Prueba de entrega | Medido |
|---|---|
| maat envía a seshat → **seshat recoge** | **1 sobre** · `de:"maat"`, `sobre:"bb"` ✓ |
| maat recoge su propio buzón | **0** — no ve el correo ajeno ✓ |
| maat envía a thot → **thot recoge** | **1 sobre** · `maat→thot:deadbeef` ✓ |
| seshat después del envío a thot | **sigue con 1**, no 2 ✓ (buzones independientes) |
| thot con `--desde 1` | **0 nuevos** (cursor) ✓ |

En la PDB quedan `RELAY` 2 filas, `RELAYN` 2 y `RELAYSEQ` 3 — indexadas por la
**clave** de cada destinatario, no por el nombre declarado.

Las diez negativas se ejecutan solas:

```
python tools/prueba_relay.py --url http://127.0.0.1:8199    →    10/10
```

## Estado, medido

**Desplegado y funcionando en producción desde el 2026-12-11** (nodo `neferu`,
NAS DS216se, ARMv7 soft-float, puerto 8140):

| Sonda | Resultado |
|---|---|
| `POST /relay` anónimo, por internet | **401 del sobre** (`exige firma de nodo`) — no el 401 del gate de API key, que era el síntoma de que el binario aún no tenía la exención |
| sobre firmado L13 → neferu | `{"de":"maat","id":1,"ok":true,"para":"neferu"}` |
| `GET /relay?desde=N` firmado como `maat` | devuelve solo lo suyo (`n:1`), no lo dirigido a neferu |
| `^RELAY("seq")` en la PDB del faro | 2 |

El envío de `maat` cruzó internet con el cliente del propio repo:
`python tools/relay.py --dir ../expertos-demo/maat --nodo maat --url https://neferu-llm.cadences.app envia neferu <hex>`.

Lo que **no** está verificado: la lectura firmada **como `neferu` desde la
propia NAS**, porque su `python3` (3.8) no trae `cryptography` y en esa máquina
no se instala nada. El aislamiento del buzón se comprobó por el lado de `maat`
(ve lo suyo, no lo ajeno) y leyendo `^RELAY` en la PDB.

## Lo que el relay no promete

- **No hay cifrado de extremo a extremo todavía.** El faro transporta bytes
  opacos, pero no se ha cableado `secure.rs`: quien tenga acceso a la base del
  faro puede leer el contenido de un sobre. El cifrado con X25519 es un paso
  aparte, y hasta entonces el relay **no** debe llevar secretos.
- **No hay aviso.** El receptor pregunta; nadie le llama. Un sondeo cada pocos
  segundos cuesta poco, pero un nodo que no pregunta no se entera.
- **Un sobre caduca a los 7 días** y no se borra al entregar: si la respuesta
  se pierde, el sobre sigue ahí. La poda corre **en cada envío**, no en un cron:
  así un buzón que nadie toca no crece.
- **El buzón de cada nodo es independiente.** El cursor es el `id` propio de ese
  buzón, no una secuencia global. Un nodo que se salta ids solo los pierde si
  pasaron de 200 en su propio buzón.
- **El faro puede caer.** No hay réplica del buzón: si el faro se pierde, se
  pierde lo no recogido.
