# Cron interno del nodo: trabajos periódicos

Los jobs del nodo (latido, salud, crónica…) ya no dependen de tareas DSM externas:
**el propio binario los ejecuta** con `--cron` (residente) o `--cron-once` (una pasada).
Portable a cualquier dispositivo donde corra el binario: NAS, router, móvil.

## Registro de jobs — global `^CRON`

| Campo | Significado |
|---|---|
| `^CRON(id,"m")` | código M a ejecutar (1 línea, p.ej. `D ^%HB`) |
| `^CRON(id,"cada")` | segundos entre ejecuciones |
| `^CRON(id,"on")` | `1` activo · `0` en pausa |
| `^CRON(id,"ultimo")` | epoch del último run (lo sella el runner; `0` = forzado) |
| `^CRON(id,"ultimo_h")` | $H legible del último run |
| `^CRON(id,"estado")` | `ok · 12ms` o `fail · …` |

Historial: `^CRONLOG(epoch,id)` = estado de cada ejecución.
Runner: `^CRONX("tick")` (epoch del último pase), `("modo")`, `("arranque")`.

## Panel — rutina `%CRON`

```
D ^%CRON                        → lista de jobs (cada · estado · próxima)
D ^%CRON("run","latido")        → fuerza ejecución en el próximo tick
D ^%CRON("pause","latido")      · D ^%CRON("resume","latido")
D ^%CRON("add","id",300,"D ^MIRTN")   → alta/edición
D ^%CRON("del","id")            · D ^%CRON("seed")   · D ^%CRON("log")
```

Jobs de serie (`seed`): `latido` (900 s), `salud` (3600 s), `cronica` (3600 s) —
los mismos cuerpos que las tareas DSM (`^%HB`, `^%WD`, `^%SY`).

## Modos del binario

```sh
lumen-mvm -p nodo.db -r routines --cron         # residente: tick cada 30 s (^CONFIG("cron_tick"))
lumen-mvm -p nodo.db -r routines --cron-once    # ejecuta vencidos y sale (para cron externo)
```

- **Catch-up**: si el nodo estuvo apagado, al arrancar ejecuta UNA vez lo vencido (el latido no se pierde).
- **Sin solapes**: secuencial; job más largo que su intervalo simplemente corre menos veces.
- **Siembra automática**: si `^CRON` está vacío, primer arranque siembra latido/salud/cronica.
- Salida: `[cron] id → ok · 12ms` por stderr + el stdout de cada job.
- `^cron` solo ejecuta código M ya cargado en `-r`; los cuerpos viven en las rutinas (`%HB`…), editables con `%E` + `:save` en caliente.

## Servicios por dispositivo (para que corra siempre)

Ver `deploy/servicio/` — ejemplos listos: OpenWrt (procd), Entware/init.d, termux-services.

## Migración desde las tareas DSM (NAS) — HECHO 16-sep-2026: modo B (final)

Decisión de Gonzalo: «en otras tecnologías no habrá planificador externo → B».
NAS02 corre **cron residente + guardesa** (igual que será en routers con procd):

- **`/etc/cron.d/lumen`**: `*/5 * * * * root f4/cron_keeper.sh` — la cadencia real,
  cada 5 min TODO el día, vía el crond nativo (independiente del planificador DSM).
- **`f4/cron_keeper.sh`** (guardesa): detección por `/proc` (el `ps` de busybox NO
  lista procesos sin tty), **cerrojo mkdir** anti-carrera (con limpieza de cerrojos
  >2 min), relanza `lumen-mvm --cron` con nohup → `f4/cron.log`.
- **`/usr/local/etc/rc.d/lumen_cron.sh`** (755): al boot autorepara el cron.d + keeper.
- Tarea DSM **7** («LUMEN cron keeper»): disparador de reserva.
  ⚠️ Descubrimiento: **el planificador DSM solo repite dentro de la HORA del `run hour`**
  (`repeat min=5, run hour=0` ⇒ crontab `0,5,…,55 0 * * *` — solo 0:00–0:55).
  Por eso la cadencia fina NO puede vivir ahí. Las tareas 4/5/6 sufrían lo mismo.
- Tareas DSM **4/5/6 (modo A) DESACTIVADAS** como rescate; `f4/run.sh cron` hace
  `--cron-once` si se quiere volver al modo A (corregir antes su ventana horaria).
- OJO CRLF: scripts que suban a la NAS = LF (`core.autocrlf=true` en Windows rompe
  shebangs); `_nas_put.py` (Hermes) normaliza CRLF→LF desde 16-sep-2026.

E2E verificado: matar el residente → **solo el cron.d lo resucita** en ≤5 min (hecho).

Catch-up: si el nodo estuvo apagado, al arrancar ejecuta UNA vez lo vencido — el latido no se pierde.

## Limitaciones v1

- Ejecución secuencial en el hilo principal (sin paralelismo de jobs).
- `^CRONLOG` sin poda automática (crece lento; `K ^CRONLOG` manual si hace falta).
- Multi-proceso SQLite: el runner escribe poco (sellos + log); con WAL/busy-timeout
  convive con bridge y consolas abiertas.
- Los jobs LLM largos deben usar los devices asíncronos ya existentes (presupuesto 120 s en `run_command`).
```
