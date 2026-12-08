# Alias, roles y API keys del proveedor LLM

**Fecha:** 2026-12-04 · Estado real del código.

## Alias

| Alias | `free` | `subscriber` | `pro` | `admin` |
|---|---|---|---|---|
| `lumen-auto` | ✅ **forzado a free** | ✅ DS flash → free | ✅ DS flash → free | ✅ |
| `lumen-free` | ✅ free | ✅ free | ✅ free | ✅ free |
| `lumen-memory` | ✅ **auto+memoria forzado a free** | ✅ auto+memoria | ✅ auto+memoria | ✅ |
| `lumen-ds` | ⛔ 403 | ✅ `deepseek-flash` | ✅ flash | ✅ flash |
| `lumen-ds-memory` | ⛔ 403 | ✅ `deepseek-flash` + memoria | ✅ flash + memoria | ✅ flash + memoria |
| `lumen-ds-pro` | ⛔ 403 | ⛔ 403 | ✅ `deepseek-v4-pro` | ✅ pro |
| modelo de `^LLMFREE` | ✅ | ✅ | ✅ | ✅ |
| `lumen-fast` | — | — | — | 502 |

- `lumen-auto` **nunca** usa `deepseek-v4-pro`.
- `lumen-ds` está pinneado a `deepseek-flash`.
- `lumen-ds-pro` es el único camino a `deepseek-v4-pro`; rol `pro` separado.
- `free` usa memoria y RAG automáticamente dentro de su workspace.
- Los alias visibles en `GET /v1/models` se filtran por el rol de la key.

## Autenticación

El cliente envía:

```http
Authorization: Bearer lm_<key_id>_<secreto>
```

La key es, a la vez, el `api_key` del proveedor OpenAI-compatible. En Hermes:

```yaml
providers:
  lumen:
    base_url: https://llm.ejemplo.com/v1
    api_key: ${LUMEN_API_KEY}
```

También se acepta el token legacy de `^CONFIG("llm_tokens")` / `LUMEN_LLM_TOKEN`
como **admin** para no romper la instalación actual.

## Generación de keys

Endpoint admin (requiere rol `admin` o el token legacy):

```http
POST /admin/keys
Authorization: Bearer ***
Content-Type: application/json

{
  "label": "Ana / acme",
  "role": "subscriber",
  "workspace": "ana",
  "daily_req": 200,
  "monthly_usd": "20.00"
}
```

Respuesta:

```json
{
  "key": "lm_7f3a9c2e_...",
  "key_id": "lm_7f3a9c2e",
  "role": "subscriber",
  "note": "se muestra una sola vez"
}
```

Operaciones:

```http
GET  /admin/keys
POST /admin/keys/<key_id>/revoke
```

La PDB guarda solo el hash HMAC. El secreto no se puede recuperar.

## Límites

**Sin límites configurados no se aplica ninguno.** Es el modo de nuestros tokens
internos.

Los límites se pueden fijar por key (`^LLMKEY`) o por rol (`^LLMROLE`):

```text
daily_req, monthly_req
daily_tokens, monthly_tokens
daily_usd, monthly_usd      (API en USD; PDB en micro-USD)
```

- `unlimited`, vacío o `-1` = sin límite.
- `0` = bloqueado.
- Contadores en `^LLMQUOTA("DAY"|"MONTH", periodo, key_id, ...)`.
- Un límite de USD exige `^LLMPRICE`; si falta el precio de un modelo de pago,
  la llamada se deniega con 503 en lugar de inventar coste.
- El modo `stream` y las llamadas fallidas también cuentan como petición.

## Memoria y workspace

- La memoria de sesión usa `workspace` de la key:
  ```text
  ^SESSION("llm",<workspace>,<session>,"hist",n)
  ```
- `^RAG` se filtra por `^RAG("doc",id,"workspace")` cuando el documento declara
  workspace; los documentos antiguos sin metadato siguen siendo globales.
- `free` tiene memoria/RAG automáticos en su workspace.
- Dos keys del mismo workspace comparten memoria; dos workspaces no.

## Seguridad

- `LUMEN_KEY_PEPPER` debe estar definido en el entorno del nodo; sin él se usa
  un pepper de desarrollo y se avisa en el arranque.
- TLS en el túnel; el puerto directo no se expone en claro.
- `/admin/keys` requiere admin; el endpoint debe escuchar en loopback o estar
  detrás del túnel.
- `free` no puede consumir DeepSeek ni por `lumen-auto` ni por header.
- `subscriber` no puede consumir `deepseek-v4-pro`.
- `pro` es el único rol que puede usar `lumen-ds-pro`.

## Verificación realizada

- `free` pidiendo `lumen-ds` → **403**.
- `free` con `lumen-auto` → **free**, sin DeepSeek.
- `free` con `lumen-memory` → free + RAG.
- `subscriber` con `lumen-ds` → `deepseek-flash`.
- `subscriber` con `lumen-ds-pro` → **403**.
- `pro` con `lumen-ds-pro` → `deepseek-v4-pro`.
- key con `daily_req=1` → segunda llamada **429**.
- key sin límites → sin bloqueo.
- key revocada → **401**.
- `GET /v1/models` filtra alias por rol.
