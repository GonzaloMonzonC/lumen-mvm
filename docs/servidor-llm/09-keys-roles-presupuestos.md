# Keys, roles y presupuestos — implementación

**Fecha:** 2026-12-04 · **Estado:** fase 1 implementada y desplegada en nodo-a (ARMv7).

Objetivo: dar acceso a terceros con una API key propia, rol, modelos permitidos,
memoria por workspace y límites **solo cuando se configuran**. Sin configuración,
la key es ilimitada (modo nuestros tokens internos).

## 1. Roles

| Rol | Modelos | Memoria | Límites por defecto |
|---|---|---|---|
| `lumen-free` | free + `lumen-auto` forzado a free + `lumen-memory` forzado a free | Sí, en su workspace | Sin límite |
| `subscriber` | free + `lumen-auto` (flash→free) + `lumen-ds` + `lumen-ds-memory` | Sí | Sin límite |
| `pro` | todo lo de subscriber + `lumen-ds-pro` | Sí | Sin límite |
| `admin` | todos | Sí | Sin límite |

- `free` **nunca** llega a DeepSeek: `auto` se resuelve como free.
- `lumen-auto` nunca usa `v4-pro`; `lumen-ds` solo flash; `lumen-ds-pro` solo `pro`.
- El token legacy (`LUMEN_LLM_TOKEN` / `^CONFIG("llm_tokens")`) entra como `admin`.

## 2. Key

```text
lm_<key_id>_<secreto>
```

- `key_id` 16 hex; secreto de 32 bytes.
- Se muestra una sola vez.
- En PDB:

```text
^LLMKEY(<id>,"hash")    HMAC-SHA256(LUMEN_KEY_PEPPER, secreto)
```

- `LUMEN_KEY_PEPPER` en el entorno. Sin él, pepper de desarrollo + aviso.
- Revocación y expiración se comprueban en cada petición.

## 3. Esquema PDB

```text
; Identidad
^LLMKEY(<id>,"hash")
^LLMKEY(<id>,"label")
^LLMKEY(<id>,"role")          free | subscriber | pro | admin
^LLMKEY(<id>,"workspace")
^LLMKEY(<id>,"models")        lista separada por comas; opcional
^LLMKEY(<id>,"revoked")       1 = revocada
^LLMKEY(<id>,"created")       epoch
^LLMKEY(<id>,"last_used")     epoch
^LLMKEY(<id>,"expires")       epoch; vacío = sin caducidad

; Límites: key > rol > sin límite
^LLMKEY(<id>,"daily_req")     entero | "unlimited"
^LLMKEY(<id>,"monthly_req")
^LLMKEY(<id>,"daily_tokens")
^LLMKEY(<id>,"monthly_tokens")
^LLMKEY(<id>,"daily_usd")     micro-USD | "unlimited"
^LLMKEY(<id>,"monthly_usd")
^LLMKEY(<id>,"concurrency")   reservado

; Roles (opcional; sin esto no hay límites)
^LLMROLE("free","daily_req")       "200"
^LLMROLE("subscriber","monthly_usd") "20000000"
^LLMROLE("pro","daily_usd")        "unlimited"

; Precios: micro-USD por millón de tokens
^LLMPRICE("deepseek","deepseek-flash","in")   "TBD"
^LLMPRICE("deepseek","deepseek-flash","out")  "TBD"
^LLMPRICE("deepseek","deepseek-v4-pro","in")  "TBD"
^LLMPRICE("deepseek","deepseek-v4-pro","out") "TBD"
```

Los modelos free tienen coste 0. Si un límite USD está configurado y falta el
precio del modelo de pago, la llamada se deniega con 503.

## 4. Contabilidad

```text
^LLMQUOTA("DAY",<YYYY-MM-DD>,<key_id>,"req")
^LLMQUOTA("DAY",<YYYY-MM-DD>,<key_id>,"tokens_in")
^LLMQUOTA("DAY",<YYYY-MM-DD>,<key_id>,"tokens_out")
^LLMQUOTA("DAY",<YYYY-MM-DD>,<key_id>,"usd_micros")
^LLMQUOTA("MONTH",<YYYY-MM>,<key_id>,"req")
^LLMQUOTA("MONTH",<YYYY-MM>,<key_id>,"tokens_in")
^LLMQUOTA("MONTH",<YYYY-MM>,<key_id>,"tokens_out")
^LLMQUOTA("MONTH",<YYYY-MM>,<key_id>,"usd_micros")
```

- Sin límites configurados no se consultan ni se bloquean.
- La petición se cuenta aunque el upstream falle.
- Tokens y coste se registran con `usage` real.
- `^LLMUSE` sigue siendo la vista de consumo por día/modelo.

## 5. API admin

Requiere `admin` (key admin o token legacy):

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

```json
{
  "key": "lm_7f3a9c2e_...",
  "key_id": "lm_7f3a9c2e",
  "role": "subscriber",
  "note": "se muestra una sola vez"
}
```

```http
GET  /admin/keys
POST /admin/keys/<key_id>/revoke
```

`daily_usd`/`monthly_usd` se envían en USD decimal y se guardan en micro-USD.

## 6. Flujo

```text
Bearer lm_...
  ├─ lookup ^LLMKEY(id)
  ├─ HMAC constante; revoked/expires
  ├─ rol + límites (key > rol > sin límite)
  ├─ ¿modelo permitido?  → 403 si no
  ├─ ¿cuota?             → 429 si agotada
  ├─ llamada al modelo
  └─ ^LLMQUOTA + ^LLMUSE
```

Errores:

| Caso | HTTP |
|---|---|
| Key inválida/revocada | 401 |
| Modelo no permitido | 403 |
| Cuota/presupuesto | 429 |
| Precio no configurado | 503 |
| Saturación | 429 |

## 7. Memoria

- `workspace` de la key entra en `^SESSION("llm",<workspace>,...)`.
- `^RAG("doc",id,"workspace")` filtra documentos con workspace; los documentos
  sin metadato se mantienen globales por compatibilidad.
- `free` tiene memoria/RAG automáticos en su workspace.
- `X-Lumen-Session` sigue separando conversaciones dentro del workspace.

## 8. Pendiente

1. CLI `--keygen`/`--keylist` además de `/admin/keys`.
2. Panel de consumo por key/modelo.
3. Límite de concurrencia por key (campo ya reservado).
4. Facturación/Stripe si se comercializa.
5. MCP con la misma identidad.
6. Migrar los tokens legacy en claro de `^CONFIG("llm_tokens")` a keys `lm_...`.

## 9. Pruebas realizadas

- `free` con `lumen-ds` → 403.
- `free` con `lumen-auto` → free, nunca DS.
- `free` con `lumen-memory` → free + RAG.
- `subscriber` con `lumen-ds` → flash.
- `subscriber` con `lumen-ds-pro` → 403.
- `pro` con `lumen-ds-pro` → `deepseek-v4-pro`.
- key con `daily_req=1` → segunda llamada 429.
- key sin límites → sin bloqueo.
- key revocada → 401.
- `/v1/models` filtrado por rol.
- `cargo test --bin mvm-nas memory_tests`: 5/5.
- En nodo-a: `/health` 200; `/v1/models` 200 con la owner key; `lumen-free` real 200;
  `lumen-memory` con sesión nueva `hist=0` y segunda llamada `hist=2`.
- `lumen-ds-memory` en nodo-a: `deepseek-flash`, `via=deepseek`, `x_lumen.route=lumen-ds-memory`,
  memoria forzada y `history_messages=0 → 2`.
- `free` con `lumen-ds` → 403; `free` con `lumen-ds-memory` → 403; `subscriber` con `lumen-ds-pro` → 403;
  `daily_req=0` → 429; key revocada → 401.

## 10. TLS ARMv7 y despliegue nodo-a (2026-12-04)

El binario ARMv7 usa `minreq 3`/`rustls 0.23`, que por defecto arrastra
`aws-lc-rs`; en el DS216se (ARMv7 soft-float) eso aborta con SIGABRT en HTTPS.
El binario histórico funcionaba porque usaba `rustls 0.21` + `ring`.

Solución aplicada en `main.rs`:

```rust
let _ = rustls::crypto::ring::default_provider().install_default();
```

y la dependencia directa:

```toml
rustls = { version = "0.23", default-features = false, features = ["ring", "std", "tls12"] }
```

Despliegue verificado en nodo-a:

- binario `3a21ec53f996daedac5d6f8602bcccb0` (ARMv7 musleabi); el anterior queda como
  `mvm-nas.pre-ds-memory-20261204` para rollback
- `mvm-nas` en `/volume1/backup/nodo-a`, launcher con
  `LUMEN_KEY_PEPPER` y `LUMEN_LMDB_MAPSIZE_MB=1400`
- `/health` correcto; `lumen-free` real respondió `OK`
- owner key con rol `admin`, sin límites; token legacy conservado como respaldo
- `hermes chat -m lumen-free --provider custom:nodo-a` funciona con esa key
- rollback disponible en `mvm-nas.old-keys-20261204` y backup de PDB
  `pdb-keys-20261204.tgz`
