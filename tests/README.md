# 🧪 Suite de tests del nodo LUMEN en NAS02

Los tests del nodo **se escriben en M** (rutinas en `tests/routines/`) y cuentan
la historia del nodo que vive en la NAS — enlazando con la ficción de LUMEN:
cada caso imprime su evidencia y una frase del «Registro del ecosistema».

## Casos

| Rutina | Prueba | Device/sistema |
|---|---|---|
| `T01NODO` | despertar: `^SYSINFO` (nodo, versión, PDB, filas) | host |
| `T02ARCH` | PDB: SET/`$O`/`$D` sobre `^T2` | PDB local |
| `T03REFS` | monta KANBAN y lee del hub **sin materializar** + caché | refs DDP |
| `T04SYNC` | latido del nodo → push al hub | `ddp:health`/push + `%DS` |
| `T05WEB` | hub por LAN + **Jina reader** (abrir web) | `http:get` (+SSRF allowlist) |
| `T06LLM` | el nodo piensa | `llm:call` (+ `^CONFIG` key) |
| `T07ESCALA` | 2.000 filas locales + recorrido de tareas remotas | PDB + refs |
| `TCRONICA` | diario del nodo (llm + datos reales → `^CRONICA`) | llm + PDB |
| `T08CADENA` | **La Cadena (equipo·Poli)**: Jina → llm → PDB → DDP en un ciclo | todo el nodo |
| `T09CRITERIO` | **El Criterio (equipo·Poli)**: elegir entre refs y registrar el porqué | refs + llm |
| `T10HERENCIA` | **La Herencia (equipo·Zalo)**: persistencia entre procesos | PDB |
| `T11CONFLICTO` | **El Libro que se Contradice (equipo·Smith)**: decisión bajo conflicto (¿elige, duda o alucina?) | llm + PDB + http |
| `T12` (sh) | **La Voz Intacta (equipo·Poli)**: el nodo no pierde los acentos ni aborta con un `.m` en Latin-1 | loader + parser (shell) |

💡 Las ideas del equipo (Sala de Equipo `mu0im5wlv9mr`) y las pendientes:
[`IDEAS-EQUIPO.md`](IDEAS-EQUIPO.md).

## Cómo correr

```bash
# Codificacion (T12) — NO necesita NAS ni red, corre en local (5 casos):
bash tests/t12_codificacion.sh                 # usa target/release, o pásale el binario

# Dry-run local (DB desechable; claves desde hermes/.env y secrets.env — nunca a git):
python tests/dryrun_local.py

# En la NAS (evidencia documentada en tests/evidence/):
SSH_PASS='...' python tests/run_suite.py
```

Requisitos en la máquina: `^CONFIG` configurado (`ddp_peer`, `ddp_hmac_key`,
`http_allow`, `llm_key_deepseek`) + rutinas desplegadas en `tests/`
(`cp tests/routines/*.m <nodo>/tests/`). El binario necesita `-r routines -r tests`
(multi-`-r`, admitido desde la 0.2.0; el binario actual es 0.3.1).

## Evidencia

`tests/evidence/evidencia-<fecha>.md` — salida cruda por caso + tabla resumen
(RSS pico real vía `--mem`, tiempos). Ejecuciones destacadas:

- **2026-09-14: 12/12 verde · pico RSS 1,6–3,2 MB** en el nodo de 256 MB de RAM.
- Hallazgo asociado: **hipos DNS esporádicos de la LAN** (~1 de cada N lookups,
  «Try again»/EAI_AGAIN) → diagnosticado con la sonda `dnsprobe/` (12 rondas
  main+thread: fallo aislado y el mismo lookup 20 ms después OK) → **retry con
  backoff en el core** (`minreq_send_retry`, host.rs) → T06/T05 estables.

## Notas

- La narrativa LUMEN es a propósito (los libros viven en `libros.cadenceslab.com`):
  el nodo es un personaje más del ecosistema.
- `T05` requiere el host en `^CONFIG("http_allow")` (o en el env
  `LUMEN_HTTP_ALLOW`, que manda si está).
- `T07` tarda ~2,5 min en ARM soft-float (2.000 escrituras + recorrido remoto):
  normal en este hardware.
- `TCRONICA` escribe en `^CRONICA(<$H>)` del nodo — su diario persiste en su PDB.
