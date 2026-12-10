# Claves, roles y cuotas

Hay **tres tipos de clave** en un nodo, y confundirlas es el error más caro:

| Tipo | Dónde vive | Para qué |
|---|---|---|
| **Claves LUMEN** | `^LLMKEY` (hash) | identifican a un **cliente** del gateway |
| **Clave del nodo** | `clave.key` + `^FLOTA` | identifica al **nodo** ante otros nodos |
| **Claves de proveedor** | `^LLMKEY` o entorno | son el acceso a OpenAI/DeepSeek/OpenRouter |

Las dos primeras son **tuyas**; la tercera es del proveedor y solo la necesita el
nodo que llama al modelo.

## Roles

| Rol | Qué puede |
|---|---|
| `free` | usar la cadena gratuita; sin acceso a modelos de pago |
| `subscriber` | además, modelos de pago con presupuesto |
| `pro` | presupuesto mayor y prioridad en la cadena |
| `admin` | gestionar claves (`/admin/keys`) |

El rol se guarda con la clave y se resuelve en cada petición: **nunca se confía en
lo que diga el cliente**.

## Crear una clave

```bash
curl -s -X POST http://127.0.0.1:8162/admin/keys \
  -H "Authorization: Bearer <clave admin>" -H "Content-Type: application/json" \
  -d '{"label":"web-nutrinen","role":"subscriber","workspace":"nutrinen"}'
```

Campos: `label` (para ti), `role`, `workspace` (se usa como identidad en memoria y
métricas). La clave se devuelve **una sola vez**; en la base queda su hash.

`workspace` importa: separa métricas y memoria por cliente sin duplicar el nodo.

## Cuotas

El límite se aplica **antes** de llamar al modelo, para que una clave agotada no
gaste dinero. Al superarlo, `429` con el formato de error de OpenAI.

Los contadores viven en la base (`^LLMQUOTA`, `^LLMUSE`), así que sobreviven a
reinicios: reiniciar el nodo no regala presupuesto.

## Tokens heredados

`^CONFIG("llm_tokens")` admite el formato antiguo `usuario:token`. Se mantiene por
compatibilidad con scripts que ya estaban en producción; para clientes nuevos,
usa claves LUMEN.

## La puerta de publicación

Si hay claves y el nodo arranca con `--bind` no local, el gateway exige
autenticación. Si **no** hay ninguna clave configurada, se niega a escuchar fuera
de loopback:

```
[llmsrv] RECHAZADO: --bind 0.0.0.0:8142 sin token.
```

Es una comprobación en el arranque, no un aviso en el log: el proceso no levanta.

## Rotación

- **Clave LUMEN**: se crea otra y se borra la vieja; no hay estado que migrar.
- **Clave del nodo**: si se cambia, hay que actualizar `^FLOTA` en **todos** los
  nodos que confían en él. Por eso la clave del nodo se genera una vez y se
  custodia; rotarla es una operación de flota, no de nodo.
- **Clave de proveedor**: vive en `^LLMKEY` del nodo, nunca en el corpus ni en la
  documentación.
