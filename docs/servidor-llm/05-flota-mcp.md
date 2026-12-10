# Flota y MCP: cómo se hablan los nodos

## La regla que ordena todo

> **Una URL no es un nodo. Un nodo es una clave.**

Cualquiera puede tener una URL. Lo que no puede es firmar con la clave privada de
un nodo que esté en tu `^FLOTA`. Todo lo demás —descubrimiento, directorios,
túneles— se construye sobre esa base.

## Qué se anuncia

Cada nodo anuncia sus **capacidades firmadas** con ed25519, por UDP multicast en
la LAN (`239.255.77.77:9444`). Las capacidades se derivan del estado real del nodo,
no de una lista escrita a mano: si algo no está configurado, no se anuncia.

`/health` publica además la **clave pública** y la **URL pública** del nodo, lo que
permite verificar identidad a quien llegue por Internet.

## Registrar un par: `%PEER`

```m
S ^FLOTA("nodo-b","clave")="<clave_pub de nodo-b>"
S ^PEER("url")="https://nodo-b.ejemplo"
D REGISTRA^%PEER
```

`%PEER` consulta `<url>/health`, extrae `nodo` y `clave_pub`, y **solo registra**
si esa clave está en `^FLOTA`. Tres negativas explícitas:

| Situación | Respuesta |
|---|---|
| el par no publica clave | no se registra |
| el par no está en `^FLOTA` | no se registra |
| la clave no coincide | no se registra |

La URL **no** entra en `^FLOTA`: la confianza es la clave; la URL es transporte y
puede cambiar mañana.

## Salir de la LAN

Un nodo detrás de NAT no recibe conexiones, pero **sí puede salir**. Con un túnel
de salida cada nodo queda en una URL HTTPS estable y el registro funciona igual:

```
nodo A (4G) ──saliente──▶ extremo público ──HTTPS──▶ nodo B
```

Medido: un nodo en red móvil registró a otro por su URL pública en **830 ms**,
verificando la clave. No se perfora NAT: se evita el problema.

Ver `../lumen-protocol/docs/adr/ADR-005-salto-de-nat.md` para las alternativas
descartadas y por qué.

## El faro: directorio, no autoridad

Un nodo público puede hacer de **faro**: los demás se dan de alta y consultan
quién está.

```m
S ^CONFIG("faro_url")="https://faro.ejemplo"
S ^CONFIG("public_url")="https://yo.ejemplo"          ; mi URL pública
S ^CONFIG("faro_token")="{""Authorization"":""Bearer <tok>""}"   ; JSON, si el faro lo pide
S ^CONFIG("http_allow")="faro.ejemplo"                 ; si el faro está en una IP privada

D PUBLICAR^%FARO       ; alta con nombre, URL y clave
D SINCRONIZA^%FARO     ; lee la lista, VERIFICA cada clave y registra
D VER^%FARO            ; estado local
```

`SINCRONIZA` no se fía de la lista: por cada nodo llama a su `/health`, compara la
clave con `^FLOTA` y solo entonces lo registra. Medido (10-dic-2026): con dos
entradas en el directorio, **una registrada y la otra rechazada** por clave.

⚠️ **Tres detalles medidos que cuestan una tarde:**

- Un faro detrás de Cloudflare devuelve **403 con código 1010** si la petición no
  lleva un `User-Agent` reconocible. Un cliente propio (Python, un script) tiene
  que enviarlo o no llega ni a la puerta.

- Las cabeceras de `http:post`/`http:get` van en **JSON**, no como una cadena
  `"Bearer x"` (`^CONFIG("faro_token")` debe ser un objeto). Y el cuerpo que
  devuelve `http:get` llega **escapado** (`\"`): hay que quitar las barras antes
  de parsearlo, o no se encuentra ni una clave.
- Una entrada del directorio con un host que **no resuelve** corta el recorrido
  entero: el error del device aborta la línea. Conviene que el faro no acumule
  URLs muertas, o el directorio se vuelve un pasillo de minas.

Endpoints: `POST /flota/registro` y `GET /flota`.

Dos propiedades que lo hacen barato de operar:

- **No es de confianza**: quien usa la lista verifica cada entrada con `/health` y
  `^FLOTA`. Si el faro miente sobre quién está, la firma del nodo lo delata.
- **No está en el camino de los datos**: solo sirve para descubrir. Si cae, los
  nodos siguen hablándose por su URL.

## MCP: usar las capacidades de otro nodo

`POST /mcp`, JSON-RPC. Herramientas expuestas: `pdb_get`, `pdb_set`, `pdb_censo`,
`memory_rag`, `llm_chat` y `mcp_run`.

Dos niveles de confianza:

| Herramienta | Requisito |
|---|---|
| `pdb_get`, `pdb_set`, `pdb_censo`, `memory_rag`, `llm_chat` | credencial: clave LUMEN o firma de flota |
| `mcp_run` | **firma de flota obligatoria** + rutina con prefijo `MCP` |

Los espacios de sistema (`CONFIG`, `SYS`, `FLOTA`, `LLMKEY`, `NODOS`, `SECRETS`)
quedan fuera de `pdb_get`/`pdb_set`: un par no lee tus claves ni tu configuración.
`pdb_censo` los resume en agregados — número de claves y profundidad, nunca
contenido.

## Firma de flota

La llamada lleva la identidad del nodo llamante:

```
X-Lumen-Clave: <clave pública hex>
X-Lumen-Nodo:  <nombre del nodo>
X-Lumen-Firma: <ed25519 sobre el mensaje canónico>
X-Lumen-Ts:    <segundos>
X-Lumen-Seq:   <secuencia, contra replay>
```

El receptor verifica la firma y comprueba `^FLOTA(<nodo>,"clave")`. **No hay
secretos compartidos**: revocar un nodo es quitar su clave de `^FLOTA`, no rotar un
token en toda la flota.

## Lo que aún no está

- La firma de flota en `mcp:call` está en implementación; hasta que esté, esa
  herramienta exige clave LUMEN.
- El faro no reenvía tráfico: no hace falta hasta que haya nodos que solo puedan
  salir y no puedan ser alcanzados por URL.
