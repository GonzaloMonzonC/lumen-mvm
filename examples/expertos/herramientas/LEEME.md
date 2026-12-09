# Herramientas del ejemplo

Scripts **tal como se usaron** para construir los tres expertos y medirlos.
Llevan rutas absolutas de la máquina donde se desarrolló: ajústalas o pásalas
por argumento antes de ejecutarlos.

| Script | Qué hace |
|---|---|
| `reparto.py` | divide los 102 ficheros del repo en tres corpus **disjuntos** (verifica que no comparten ninguno) |
| `trocear.py` | parte cada fichero en trozos sin solape, con id verificable (`routines/%ARB.m#3`) |
| `preparar.py` | crea el directorio de cada nodo, carga su PDB, siembra `^CONFIG` y su clave ed25519 |

Los resultados están medidos y en el README: el troceado bueno **no es global**
(150 para Maat y Seshat, 345 para Thot) y el umbral se calibra por corpus.

Las herramientas que sí son estables y viven en `tools/` del repo:

- `tools/manual_mvm.py` — genera el manual del MVM desde el fuente (sin LLM)
- `tools/banco_ids.py` — mide preguntas con identificador (`%AG`, `$O`, `llm:call`)
