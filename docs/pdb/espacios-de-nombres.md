# Espacios de nombres de la PDB

Generado por `tools/espacios_pdb.py` a partir del código. **No editar a mano.**

Una PDB es un árbol: cada global es una raíz y sus subíndices la rama.
Este documento recoge cómo se usan las que existen, con el número de usos
medido y la forma de sus subíndices. Sirve para dos cosas: entender una
global ajena antes de tocarla, y no inventar una nueva cuando ya hay una.

## Convenciones observadas

- Nombres en **mayúsculas**, cortos (`^CONFIG`, `^RAG`, `^FLOTA`).
- La primera clave suele ser el **espacio lógico** (`^RAG("doc",…)`).
- Los campos van **al final** y con nombre (`"texto"`, `"ruta"`, `"fuente"`):
  así se puede recorrer la estructura sin saber cuántos campos hay.
- Configuración del nodo en `^CONFIG`, siempre con clave en minúsculas.
- Los ids de documento llevan su origen: `routines/%ARB.m#3`.

## Globales más usadas

| Global | Usos | Ficheros | Patrón más frecuente |
|---|---:|---:|---|
| `^LCOG` | 564 | 20 | `^LCOG(<espacio>,<clave>,<n>,<clave>)` |
| `^LEVAL` | 171 | 11 | `^LEVAL(<espacio>,<expr>,<clave>)` |
| `^SELF` | 120 | 5 | `^SELF(<clave>)` |
| `^TMP` | 106 | 3 | `^TMP(<espacio>,<clave>)` |
| `^CONFIG` | 94 | 25 | `^CONFIG(<clave>)` |
| `^ARBX` | 58 | 2 | `^ARBX(<clave>)` |
| `^PERSONALITY` | 50 | 8 | `^PERSONALITY(<expr>,<clave>)` |
| `^SYSINFO` | 47 | 12 | `^SYSINFO(<clave>)` |
| `^LVt` | 44 | 2 | `^LVt(<clave>)` |
| `^%CONF` | 38 | 1 | `^%CONF(<espacio>,<$intr>,<clave>)` |
| `^EDIT` | 38 | 6 | `^EDIT(<expr>,<expr>)` |
| `^LLMFREE` | 37 | 11 | `^LLMFREE(<expr>)` |
| `^ROUTER` | 35 | 7 | `^ROUTER(<espacio>,<clave>,<clave>)` |
| `^EBVEC` | 34 | 1 | `^EBVEC(<espacio>,<clave>)` |
| `^%F5` | 33 | 1 | `^%F5(<espacio>,<clave>,<clave>)` |
| `^TST` | 30 | 7 | `^TST(<n>)` |
| `^RAG` | 28 | 6 | `^RAG(<espacio>,<CONST>,<clave>)` |
| `^WEB` | 27 | 3 | `^WEB(<espacio>,<clave>)` |
| `^OIDO` | 25 | 1 | `^OIDO(<espacio>,<CONST>,<CONST>)` |
| `^%F4` | 23 | 2 | `^%F4(<espacio>,<clave>,<clave>)` |
| `^%AG` | 21 | 6 | `^%AG(<clave>)` |
| `^%SS` | 21 | 3 | `^%SS(<clave>)` |
| `^ZZ` | 21 | 1 | `^ZZ(<clave>)` |
| `^AGENTES` | 20 | 6 | `^AGENTES(<espacio>,<expr>)` |
| `^SESSION` | 20 | 3 | `^SESSION(<expr>,<expr>,<expr>)` |
| `^LAPL` | 19 | 1 | `^LAPL(<clave>)` |
| `^NTX` | 19 | 1 | `^NTX(<clave>)` |
| `^USUARIO` | 18 | 2 | `^USUARIO(<clave>)` |
| `^MCPDEMO` | 17 | 4 | `^MCPDEMO(<espacio>,<clave>)` |
| `^ZZT` | 16 | 1 | `^ZZT(<n>)` |

## Notas medidas que valen para cualquier global

- `$DATA(^X)` devuelve **10** si hay descendientes, no 1: comprobar
  `!= 0`, no `= 1` (bug real corregido el 8-dic-2026).
- `$ORDER` necesita empezar por `""` y terminar en `Q:K=""`.
- Las claves son **cadenas**: el orden es alfabético, no numérico.
- Recorrer con `$ORDER` por nivel; recorrer TODO el árbol en cada tick
  es lo que saturó la NAS (327 GB en 5 días).
- En 32 bits el mapa de LMDB topa en ~1400 MB.

