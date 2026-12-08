# Servidor LLM del nodo — estado actual

`mvm-nas --serve` expone un gateway **OpenAI-compatible** para que Hermes y otros
clientes usen el nodo como proveedor LLM. El código vive en `src/serve.rs`; no forma
parte de `lumen-protocol`.

Código relacionado: `src/main.rs` (proveedor TLS `ring` en ARMv7), `Cargo.toml`
(`rustls`, `hmac`, `sha2`), `routines/%RAG.m` y `routines/%LAPL.m`.

## Documentos actuales

| Documento | Contenido |
|---|---|
| [`07-lumen-memory.md`](07-lumen-memory.md) | Memoria por sesión/workspace, RAG, `hist first`, límites y despliegue nodo-a |
| [`08-aliases-permisos.md`](08-aliases-permisos.md) | Alias, roles, API keys y permisos |
| [`09-keys-roles-presupuestos.md`](09-keys-roles-presupuestos.md) | Keys, roles, cuotas opcionales, contabilidad y despliegue |
| [`10-flota-descubrimiento-mcp.md`](10-flota-descubrimiento-mcp.md) | Flota de nodos: descubrimiento LAN, `^FLOTA`, MCP entre pares (`llm_chat`, `mcp_run`) y las trampas de identidad |

Los documentos `00`–`06` son el **histórico de diseño** (debate, spike F1, evaluación
free y perfiles por tarea). Se conservan como contexto; no deben leerse como estado
operativo actual.

## Estado verificado (2026-12-08)

- Binario ARMv7 desplegado en nodo-a: `3a21ec53f996daedac5d6f8602bcccb0`.
- `/health` correcto; `/v1/models` y `/v1/chat/completions` operativos.
- **Flota de 4 nodos certificada (25/25)**: nodo-a · nodo-b · nodo-c · nodo-d, todos en
  0.3.1, con RAG propio y confianza mutua vía `^FLOTA`. Ver
  [`10-flota-descubrimiento-mcp.md`](10-flota-descubrimiento-mcp.md).
- Las cuatro rutas verificadas en nodo-a (2 tandas, 8-dic): `lumen-ds` **2,7–4,8 s** ·
  `lumen-ds-pro` **4,1–4,4 s** · `lumen-memory` **17,7–31,7 s** · `lumen-free`
  **12,5–46 s**. La ruta free depende del modelo que toque en la cadena y varía mucho
  entre llamadas; DS es la estable.
- Memoria: `lumen-memory` con sesión nueva `hist=0`; segunda llamada `hist=2`.
- Tests de memoria: `5/5` (`cargo test --bin mvm-nas memory_tests`).
- Alias: `lumen-auto`, `lumen-free`, `lumen-memory`, `lumen-ds`, `lumen-ds-memory`, `lumen-ds-pro`.
- Roles: `free`, `subscriber`, `pro`, `admin`; cuotas solo si se configuran.
- Rollback: `mvm-nas.pre-memory-prune-20261204`, `mvm-nas.old-keys-20261204` y
  `pdb-keys-20261204.tgz`.

## Límites que no hay que esconder

- El gateway **no ejecuta tools del lado del cliente**, pero desde el 7-dic el nodo
  **sí expone** un servidor MCP propio en `POST /mcp` (`node_info`, `pdb_get`,
  `pdb_data`, `pdb_order`, `pdb_set`, `llm_chat`, `mcp_check`, `mcp_run`). Ver
  [`10-flota-descubrimiento-mcp.md`](10-flota-descubrimiento-mcp.md).
- `^FLOTA` se cachea al arrancar: registrar una clave exige **reiniciar** el servicio.
- `clave.key` se resuelve **relativa al CWD** salvo que se fije `LUMEN_CLAVE` absoluta.
- `stream:true` devuelve un único evento SSE; streaming token a token está pendiente.
- El historial no se inyecta si el cliente manda turnos `assistant`.
- Sin `X-Lumen-Session` se usa `default`; dos keys del mismo workspace comparten historial.
- El tier free es inestable; `lumen-ds` no cae a free por diseño.
- No hay PKI pública; el puerto directo no debe exponerse en claro.
- Los documentos RAG sin `workspace` siguen siendo globales.
