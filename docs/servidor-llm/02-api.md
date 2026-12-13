# API del nodo

Nueve endpoints. Las respuestas de abajo están **copiadas de un nodo real**
(10-dic-2026), no son ejemplos inventados.

Autenticación: `Authorization: Bearer <clave LUMEN o token legacy>`.
`/health` y `/panel` son abiertos a propósito: sirven para saber si el nodo está
vivo antes de tener credencial.

---

## Abiertos

### `GET /health`

Estado mínimo, sin autenticación. Es lo que consulta otro nodo para verificar
identidad y para el registro de flota.

```json
{"ok":true,"nodo":"maat","version":"LUMEN M-Light 3.0.0-rust · lumen-mvm 0.3.1",
 "uptime_s":893,"modo":"free+ds",
 "rutas":{"free":true,"ds":true,"ds_pro":true,"tom":false,"memoria":true},
 "rag_scope":"*",
 "clave_pub":"62faa302ff211b118e9aaa8af5694abc658f8078a128a6260581b0923d38d58e",
 "public_url":""}
```

| Campo | Para qué sirve |
|---|---|
| `clave_pub` | identidad del nodo: permite verificar quién responde detrás de una URL |
| `public_url` | cómo se anuncia fuera de la LAN (vacío si no se publica) |
| `rutas` | qué está configurado de verdad: cadena gratuita, DeepSeek, Tom, memoria |
| `rag_scope` | alcance del corpus; `*` = todo el índice |

### `GET /panel`

Panel HTML de estado. Sin autenticación, misma política que `/health`: no muestra
contenido, solo forma.

---

## Modelos y conversación

### `GET /v1/models`

Lista de modelos: los alias del nodo y los modelos reales de la cadena.

```json
{"object":"list","data":[
  {"id":"nvidia/nemotron-3-super-120b-a12b:free","owned_by":"openrouter",
   "object":"model","x_puntuacion":{"calidad_velocidad":0.0,"cognicion":0.0,"combinado":0.0}},
  {"id":"lumen-auto","object":"model","owned_by":"mvm"},
  {"id":"lumen-free","object":"model","owned_by":"mvm"}]}
```

Los `lumen-*` son **alias**: el gateway decide qué modelo real los atiende según
la cadena configurada. El cliente no necesita saber qué modelo hay detrás.

| Alias | Qué hace |
|---|---|
| `lumen-auto` | cadena completa en orden: modelos gratuitos primero, pago como respaldo |
| `lumen-free` | solo la cadena gratuita; nunca gasta |
| `lumen-fast` | reservado para la vía rápida de pago; hoy responde `502` |
| `lumen-memory` | `lumen-auto` + memoria: inyecta corpus e historial en el prompt |
| `lumen-ds` | ruta de pago fija; no cae a la cadena gratuita |
| `lumen-ds-pro` | la variante de razonamiento largo del mismo proveedor |
| `lumen-ds-memory` | `lumen-ds` + memoria |
| `lumen-ds-memory-plus` | como `lumen-ds-memory` y además reescribe la pregunta al vocabulario del corpus antes de buscar (**experimental**, +3,4 s) |

Los alias de memoria exigen rol `Subscriber` o superior; el rol gratuito no los
ve en `/v1/models`. Cualquier modelo puede activar la memoria sin cambiar de
alias con `"memory": true` en el cuerpo o la cabecera `X-Lumen-Memory: 1`.

La cadena se lee de `^LLMFREE(1..N)` y se puede inspeccionar en `/v1/stats`
(`cadena.modelos`). Las **puntuaciones por tarea** (`x_puntuacion`) permiten
ordenar la cadena por perfil —código, herramientas, prosa, matemáticas, JSON— en
lugar de por orden de lista.

### `POST /v1/chat/completions`

Compatible con OpenAI. Acepta `model` y `messages`; el resto de parámetros se
reenvían al proveedor.

```bash
curl -s http://127.0.0.1:8160/v1/chat/completions \
  -H "Authorization: Bearer <clave>" -H "Content-Type: application/json" \
  -d '{"model":"lumen-auto","messages":[{"role":"user","content":"¿qué devuelve $DATA?"}]}'
```

La respuesta incluye la cita del trozo usado (`[routines/%ARB.m#1]`) porque el
contexto se inyecta con esa obligación. Si el nodo no tiene nada que citar,
responde `NO_CONSTA`.

**Uso medido**: con el corpus inyectado, `prompt_tokens` sube de 21 a 351. No es
un coste oculto: es el conocimiento viajando en la petición.

---

## Métricas

### `GET /v1/stats`

Contadores del nodo: cadena, router y uso por modelo.

```json
{"nodo":"maat","uptime_s":893,"salud":"ok","modo":"free+ds",
 "rutas":{"free":true,"ds":true,"ds_pro":true,"tom":false,"memoria":true},
 "cadena":{"n":1,"modelos":["nvidia/nemotron-3-super-120b-a12b:free"]},
 "router":{"stats":{"free":{"ok":0,"fail":3},"err":{"net":0}}}}
```

`router.stats` distingue **fallos por red** de fallos del modelo: sin esa
distinción, un problema de DNS parece un problema de calidad.

---

## Claves

### `GET /admin/keys` · `POST /admin/keys`

Requiere rol `admin`. `GET` lista; `POST` crea una clave con
`{"label": "...", "role": "free|subscriber|pro|admin", "workspace": "..."}`.

La clave se devuelve **una sola vez**: en la base se guarda su hash.

---

## MCP

### `POST /mcp`

JSON-RPC de Model Context Protocol. Métodos: `initialize`, `tools/list`,
`tools/call`. Expone las capacidades del nodo a otros nodos:

| Herramienta | Qué hace |
|---|---|
| `pdb_get` / `pdb_set` | leer y escribir globales (los espacios de sistema quedan fuera) |
| `pdb_censo` | forma de la base en solo agregados |
| `memory_rag` | consultar el corpus |
| `llm_chat` | pedir una respuesta al modelo |
| `mcp_run` | ejecutar una rutina `MCP*`, **firmada** por el llamante |

Autenticación: clave LUMEN, o **firma de flota** (clave ed25519 del nodo
llamante, contrastada con `^FLOTA`). Ver [`05-flota-mcp.md`](05-flota-mcp.md).

---

## Flota

### `POST /flota/registro`

Alta de un nodo en el directorio (el «faro»).

```json
{"nodo":"maat","url":"https://maat.example","clave_pub":"62fa…"}
→ {"ok":true,"nodo":"maat"}
```

Re-registrar **no borra** la clave si se envía vacía. El faro es un directorio: no
autentica, y quien lo usa verifica cada entrada por su cuenta.

### `GET /flota`

```json
{"ok":true,"nodos":[{"nodo":"maat","url":"https://maat.example",
  "clave_pub":"62fa…","ts":"1796866843"}],"n":1}
```

---

## Códigos de error

| Código | Cuándo |
|---|---|
| `401` | sin credencial, o clave/token inválido |
| `404` | endpoint inexistente (y `/health` de un túnel mal enrutado) |
| `413` | cuerpo mayor de 4 MB |
| `429` | cuota agotada para esa clave |

El formato de error es el de OpenAI (`{"error":{"message":…,"type":…}}`) para que
los clientes existentes lo entiendan sin cambios.
