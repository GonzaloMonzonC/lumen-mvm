# Comparativa de nodos LLM + Hermes vs DeepSeek directo (21-sep-2026)

Pruebas pedidas: (1) **taller (PC) vs nodo-a** — misma batería contra ambos nodos;
(2) **desde Hermes**: free-vía-nodo vs **DeepSeek v4 Flash directo** (config actual).

## 1) Batería de nodos (6 pruebas, misma cadena free de 7 modelos)

| Prueba | Taller (PC) | nodo-a (NAS) |
|---|---|---|
| simple («ok») | 946 ms | 1.637 ms |
| es (2 frases PDB) | 6.787 ms | 47.827 ms* |
| code (1 línea Python) | 973 ms | 4.812 ms |
| razon (lápices → 105) | 1.963 ms ✓ | 2.588 ms ✓ |
| tools (get_time) | 984 ms · `tool_calls` ✓ | 2.018 ms · `tool_calls` ✓ |
| forzado (mismo modelo, ambos) | 1.478 ms | 15.161 ms* |

**Éxito: 6/6 en ambos nodos**, respuestas correctas (105 céntimos ✓, código ✓, tools ✓).

### Retest de varianza (mismos casos repetidos)

| Caso | Taller | nodo-a |
|---|---|---|
| es r1 / r2 | 38.1 s / 5.6 s | 18.7 s / 12.9 s |
| forzado r1 / r2 | **1.4 s / 63.0 s** | 1.97 s / 2.53 s |

**Conclusión clave**: la varianza de latencia es del **upstream free (OpenRouter)**, NO del
nodo ni de la LAN: el mismo prompt+modelo dio **1,4 s ↔ 63 s**, y los dos nodos muestran el
espectro completo según la ventana. La LAN añade solo ~30 ms (health). CPU del NAS libre
(load 0.02) durante las pruebas.

## 2) Desde Hermes (agente completo, mismos 2 prompts)

| Prompt | DeepSeek v4 Flash directo | Free vía taller (PC) | Free vía nodo-a |
|---|---|---|---|
| p1 — explicar PDB en 3 frases | 25,4 s | 36,1 s | 37,4 s |
| p2 — haiku 5-7-5 | 46,6 s | 27,4 s | 24,7 s |
| exit / calidad | 0 · alta | 0 · alta | 0 · alta |

- Free p2 ganó a DeepSeek en tiempo; p1 al revés. **Mismo orden de magnitud.**
- DeepSeek: estable (25-47 s en esta muestra) pero **de pago**. Free: gratis, calidad
  sorprendentemente buena, pero **varianza alta** (de 1 s a >60 s según cola).
- El haiku se generó correctamente en ambos nodos (5-7-5 verificado en el reasoning del modelo).

## Notas de la corrida
- Durante las pruebas se confirmó: runner `--cron` (pid 6515) y serve (pid 20182) de nodo-a
  conviven; un falso «runner muerto» fue un fallo de la sonda local (`$()` sustituido por el
  bash del PC antes de llegar al NAS → `kill -0` con variable vacía). Lección: valores
  LITERALES en comandos remotos.
- CLI de Hermes imprime un `UnicodeDecodeError` cosmético en el cleanup del bridge (no afecta
  exit 0 ni la respuesta).
- Scripts: `_llmsrv_compare.py`, `_llmsrv_cmp2.py`, `_llmsrv_hermes_cmp.py` (logs completos
  `_hermes_cmp_*.log` en scripts/).

## Recomendación

- **Free-vía-nodo**: ideal para async/crons/trabajo de fondo (calidad ≈ DeepSeek, coste 0;
  la varianza no importa si nadie espera en vivo).
- **DeepSeek directo**: sigue siendo el default para conversación interactiva (predecible).
- Ambos nodos operativos y equivalentes; nodo-a listo como producción; taller como dev.
