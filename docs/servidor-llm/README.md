# El servidor LLM del nodo

Un nodo LUMEN expone **dos superficies** sobre el mismo proceso:

- **`/v1/…`** — compatible con OpenAI. Cualquier cliente que hable
  `/v1/chat/completions` funciona sin cambios.
- **`/mcp`** — JSON-RPC de Model Context Protocol. Es por donde se hablan los
  nodos entre sí.

Y una tercera, la que hace que las otras dos valgan algo: **el corpus**. El nodo
no responde de memoria; recupera de su propia base, cita lo que usa y dice
`NO_CONSTA` cuando no tiene con qué.

## Índice

| Documento | Qué cuenta |
|---|---|
| [`01-diseno.md`](01-diseno.md) | qué es, por qué así, y el recorrido de una petición |
| [`02-api.md`](02-api.md) | los nueve endpoints, con sus respuestas reales |
| [`03-claves.md`](03-claves.md) | claves, roles y cuotas |
| [`04-memoria-rag.md`](04-memoria-rag.md) | inyección de corpus, umbrales y abstención |
| [`05-flota-mcp.md`](05-flota-mcp.md) | MCP entre nodos, confianza por clave, el faro |
| [`06-operacion.md`](06-operacion.md) | arrancar, exponer, `--ro`, y qué mirar cuando algo falla |
| [`07-foro.md`](07-foro.md) | el foro: presencia, salas, mensajes, cursor, privadas y escritura web |
| [`08-rutas-dinamicas.md`](08-rutas-dinamicas.md) | un endpoint es una fila: registrar rutas sin recompilar |
| [`09-relay.md`](09-relay.md) | el nodo detrás de NAT: buzón de sobres firmado, y qué no promete |

## En una frase

> El gateway no es un proxy a un modelo: es **un nodo que sabe cosas** y que usa
> un modelo para contarlas.

Esa diferencia se nota en tres sitios: las respuestas llevan **cita**; el contexto
del sistema pesa (medido: `prompt_tokens` de 21 a 351 al inyectar el corpus); y
cuando no hay nada que citar, el nodo **se calla** en vez de improvisar.

## Estado

Medido el 10-dic-2026 en x64 y ARMv7. El gateway sirve, inyecta corpus, valida
claves, cuenta presupuesto, y se niega a publicarse sin autenticación.
