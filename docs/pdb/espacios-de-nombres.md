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
- El censo sale del **código**: una global escrita sólo desde una rutina `.m`
  puede faltar hasta regenerar (p. ej. `^DOCTOR`, que escribe `%DOCTOR`).
- Configuración del nodo en `^CONFIG`, siempre con clave en minúsculas.
- Los ids de documento llevan su origen: `routines/%ARB.m#3`.

## Globales, de más a menos usada

| Global | Usos | Ficheros | Patrón más frecuente |
|---|---:|---:|---|
| `^LCOG` | 564 | 20 | `^LCOG(<espacio>,<clave>,<n>,<clave>)` |
| `^LEVAL` | 171 | 11 | `^LEVAL(<espacio>,<expr>,<clave>)` |
| `^CONFIG` | 142 | 31 | `^CONFIG(<clave>)` |
| `^SELF` | 130 | 5 | `^SELF(<clave>)` |
| `^TMP` | 106 | 3 | `^TMP(<espacio>,<clave>)` |
| `^SYSINFO` | 64 | 17 | `^SYSINFO(<clave>)` |
| `^ARBX` | 58 | 2 | `^ARBX(<clave>)` |
| `^PERSONALITY` | 50 | 8 | `^PERSONALITY(<expr>,<clave>)` |
| `^LVt` | 44 | 2 | `^LVt(<clave>)` |
| `^EDIT` | 43 | 7 | `^EDIT(<CONST>,<expr>)` |
| `^%CONF` | 38 | 1 | `^%CONF(<espacio>,<$intr>,<clave>)` |
| `^LLMFREE` | 37 | 11 | `^LLMFREE(<expr>)` |
| `^RAG` | 35 | 7 | `^RAG(<espacio>,<CONST>,<clave>)` |
| `^ROUTER` | 35 | 7 | `^ROUTER(<espacio>,<clave>,<clave>)` |
| `^TST` | 34 | 8 | `^TST(<n>)` |
| `^EBVEC` | 34 | 1 | `^EBVEC(<espacio>,<clave>)` |
| `^%F5` | 33 | 1 | `^%F5(<espacio>,<clave>,<clave>)` |
| `^T` | 32 | 7 | `^T(<n>)` |
| `^SYS` | 30 | 8 | `^SYS(<clave>)` |
| `^WEB` | 27 | 3 | `^WEB(<espacio>,<clave>)` |
| `^OIDO` | 25 | 1 | `^OIDO(<espacio>,<CONST>,<CONST>)` |
| `^E` | 24 | 2 | `—` |
| `^%F4` | 23 | 2 | `^%F4(<espacio>,<clave>,<clave>)` |
| `^CT` | 23 | 2 | `—` |
| `^M` | 23 | 1 | `—` |
| `^R` | 22 | 3 | `—` |
| `^%AG` | 21 | 6 | `^%AG(<clave>)` |
| `^AGENTES` | 21 | 7 | `^AGENTES(<espacio>,<expr>)` |
| `^%SS` | 21 | 3 | `^%SS(<clave>)` |
| `^ZZ` | 21 | 1 | `^ZZ(<clave>)` |
| `^SESSION` | 20 | 3 | `^SESSION(<expr>,<expr>,<expr>)` |
| `^FLOTA` | 19 | 7 | `^FLOTA(<CONST>,<clave>)` |
| `^LAPL` | 19 | 1 | `^LAPL(<clave>)` |
| `^NTX` | 19 | 1 | `^NTX(<clave>)` |
| `^RUTINA` | 19 | 5 | `^RUTINA(<expr>)` |
| `^FARO` | 18 | 1 | `^FARO(<clave>)` |
| `^PEER` | 18 | 1 | `^PEER(<clave>)` |
| `^USUARIO` | 18 | 2 | `^USUARIO(<clave>)` |
| `^MCPDEMO` | 17 | 4 | `^MCPDEMO(<espacio>,<clave>)` |
| `^TOOLS` | 17 | 3 | `^TOOLS(<espacio>,<clave>)` |
| `^ZZT` | 16 | 1 | `^ZZT(<n>)` |
| `^%FORO` | 16 | 1 | `^%FORO(<espacio>,<CONST>)` |
| `^CRON` | 16 | 4 | `^CRON(<expr>,<clave>)` |
| `^%DS` | 15 | 6 | `^%DS(<espacio>,<clave>)` |
| `^TQ` | 15 | 2 | `^TQ(<expr>)` |
| `^EVO` | 15 | 3 | `^EVO(<espacio>,<expr>,<clave>)` |
| `^%USU` | 14 | 2 | `^%USU(<clave>)` |
| `^ANGI` | 14 | 1 | `^ANGI(<expr>,<expr>)` |
| `^%NA` | 13 | 4 | `^%NA(<espacio>,<clave>)` |
| `^ARB` | 13 | 2 | `^ARB(<espacio>,<clave>,<clave>)` |
| `^%RAG` | 13 | 2 | `^%RAG(<clave>)` |
| `^%Z` | 13 | 3 | `^%Z(<clave>)` |
| `^%LV4` | 12 | 5 | `^%LV4(<expr>)` |
| `^LVTOT` | 12 | 1 | `^LVTOT(<clave>)` |
| `^ROUTINE` | 12 | 5 | `^ROUTINE(<expr>)` |
| `^RUTINAS` | 12 | 3 | `^RUTINAS(<expr>)` |
| `^NS` | 12 | 4 | `^NS(<expr>)` |
| `^%ARB` | 11 | 3 | `^%ARB(<expr>,<expr>)` |
| `^KNO` | 11 | 2 | `^KNO(<expr>)` |
| `^LLMCHAIN` | 11 | 2 | `^LLMCHAIN(<clave>)` |
| `^SALUD` | 11 | 3 | `^SALUD(<$intr>,<clave>)` |
| `^CHANGES` | 10 | 6 | `^CHANGES(<expr>)` |
| `^%LEVAL` | 10 | 2 | `^%LEVAL(<espacio>,<expr>)` |
| `^%AV` | 9 | 4 | `^%AV(<espacio>,<clave>)` |
| `^%DM` | 9 | 2 | `^%DM(<clave>)` |
| `^LVIVA` | 9 | 3 | `^LVIVA(<clave>)` |
| `^QUIET` | 9 | 3 | `^QUIET(<clave>)` |
| `^%WR` | 9 | 2 | `^%WR(<clave>)` |
| `^P` | 8 | 5 | `^P(<expr>)` |
| `^FORO` | 8 | 1 | `^FORO(<clave>)` |
| `^%LCOG` | 8 | 1 | `^%LCOG(<clave>)` |
| `^%LV5` | 8 | 2 | `^%LV5(<expr>)` |
| `^%WB` | 8 | 3 | `^%WB(<expr>)` |
| `^NODOS` | 8 | 5 | `^NODOS(<clave>)` |
| `^G` | 8 | 2 | `^G(<n>)` |
| `^%GL` | 7 | 4 | `^%GL(<clave>)` |
| `^HTTP` | 7 | 1 | `^HTTP(<espacio>,<clave>)` |
| `^LEVREF` | 7 | 1 | `^LEVREF(<expr>,<clave>)` |
| `^%MR` | 7 | 4 | `^%MR(<clave>)` |
| `^%E` | 6 | 3 | `^%E(<clave>)` |
| `^%ERRLLM` | 6 | 3 | `^%ERRLLM(<CONST>)` |
| `^%FARO` | 6 | 1 | `^%FARO(<CONST>)` |
| `^TNODO` | 6 | 2 | `^TNODO(<espacio>,<clave>)` |
| `^KANBAN` | 6 | 3 | `^KANBAN(<expr>)` |
| `^%LV3` | 6 | 1 | `^%LV3(<espacio>,<CONST>)` |
| `^CRONICA` | 6 | 4 | `^CRONICA(<CONST>)` |
| `^%SELF` | 6 | 3 | `—` |
| `^SK` | 6 | 2 | `^SK(<clave>)` |
| `^COLAB` | 6 | 1 | `^COLAB(<clave>)` |
| `^MCPARGS` | 6 | 1 | `^MCPARGS(<clave>)` |
| `^EBTXT` | 5 | 1 | `^EBTXT(<expr>)` |
| `^ZT` | 5 | 1 | `^ZT(<n>)` |
| `^%GS` | 5 | 2 | `^%GS(<clave>)` |
| `^PROV` | 5 | 2 | `^PROV(<n>)` |
| `^%SH` | 5 | 1 | `^%SH(<espacio>,<clave>)` |
| `^CRONTMP` | 5 | 1 | `^CRONTMP(<expr>)` |
| `^COLAB2` | 5 | 1 | `^COLAB2(<clave>)` |
| `^X` | 5 | 4 | `—` |
| `^MEt` | 4 | 1 | `^MEt(<expr>)` |
| `^%SKICK` | 4 | 1 | `—` |
| `^CRONX` | 4 | 2 | `^CRONX(<clave>)` |
| `^JOB` | 4 | 1 | `^JOB(<clave>)` |
| `^RES` | 4 | 1 | `^RES(<espacio>,<clave>,<expr>)` |
| `^MCPOUT` | 4 | 1 | `^MCPOUT(<clave>)` |
| `^NAS` | 4 | 2 | `—` |
| `^global` | 4 | 2 | `—` |
| `^GUIA` | 4 | 2 | `—` |
| `^MAPA` | 3 | 1 | `^MAPA(<CONST>,<clave>)` |
| `^%LAPL` | 3 | 1 | `^%LAPL(<clave>)` |
| `^%LS5` | 3 | 1 | `^%LS5(<espacio>,<clave>)` |
| `^%OIDO` | 3 | 1 | `^%OIDO(<clave>)` |
| `^MCPIN` | 3 | 1 | `^MCPIN(<clave>)` |
| `^GLOBAL` | 3 | 3 | `^GLOBAL(<expr>,<expr>)` |
| `^T10` | 3 | 1 | `—` |
| `^%PAGE` | 3 | 1 | `—` |
| `^%X` | 2 | 2 | `—` |
| `^%LDISC` | 2 | 1 | `^%LDISC(<n>)` |
| `^%LE5` | 2 | 1 | `^%LE5(<clave>)` |
| `^%LEVREF` | 2 | 1 | `^%LEVREF(<clave>)` |
| `^MRW` | 2 | 1 | `^MRW(<clave>)` |
| `^NET` | 2 | 1 | `^NET(<expr>,<expr>,<clave>)` |
| `^%PRB2` | 2 | 1 | `—` |
| `^%PTEST` | 2 | 1 | `—` |
| `^TSTOK` | 2 | 1 | `—` |
| `^%CRON` | 2 | 2 | `^%CRON(<expr>)` |
| `^%TT2` | 2 | 1 | `—` |
| `^MCPENTRENODOS` | 2 | 1 | `—` |
| `^POLI` | 2 | 2 | `^POLI(<clave>)` |
| `^MCPSEQ` | 2 | 1 | `^MCPSEQ(<clave>)` |
| `^GX` | 2 | 1 | `—` |
| `^R1` | 2 | 1 | `—` |
| `^R2` | 2 | 1 | `—` |
| `^competir` | 2 | 1 | `—` |
| `^GLOBALes` | 2 | 1 | `—` |
| `^%G` | 2 | 1 | `—` |
| `^C` | 2 | 1 | `—` |
| `^%AUDITA` | 1 | 1 | `—` |
| `^%COGEV` | 1 | 1 | `—` |
| `^%DIAG` | 1 | 1 | `—` |
| `^%DIAG2` | 1 | 1 | `—` |
| `^%GD` | 1 | 1 | `—` |
| `^%HB` | 1 | 1 | `—` |
| `^%SY` | 1 | 1 | `—` |
| `^%WD` | 1 | 1 | `—` |
| `^HISTORY` | 1 | 1 | `^HISTORY(<expr>)` |
| `^LAM` | 1 | 1 | `—` |
| `^%LCHK` | 1 | 1 | `—` |
| `^%LCOGS` | 1 | 1 | `—` |
| `^%LCOGSX` | 1 | 1 | `—` |
| `^%LFM` | 1 | 1 | `^%LFM(<espacio>,<CONST>)` |
| `^%LJV` | 1 | 1 | `^%LJV(<clave>)` |
| `^%LLT` | 1 | 1 | `—` |
| `^LVEL` | 1 | 1 | `—` |
| `^%LVPRB` | 1 | 1 | `—` |
| `^%NET` | 1 | 1 | `—` |
| `^%PEER` | 1 | 1 | `—` |
| `^%PRB` | 1 | 1 | `—` |
| `^%PRB3` | 1 | 1 | `—` |
| `^%PRB4` | 1 | 1 | `—` |
| `^%RB` | 1 | 1 | `—` |
| `^%RC` | 1 | 1 | `—` |
| `^%RZ` | 1 | 1 | `—` |
| `^%TBAT1` | 1 | 1 | `—` |
| `^%TGL` | 1 | 1 | `—` |
| `^%TT` | 1 | 1 | `^%TT(<espacio>,<n>)` |
| `^RTN` | 1 | 1 | `—` |
| `^%ZTEST` | 1 | 1 | `—` |
| `^%ZDEMO` | 1 | 1 | `—` |
| `^EBVECLOAD` | 1 | 1 | `—` |
| `^GCD` | 1 | 1 | `^GCD(<expr>)` |
| `^CAM` | 1 | 1 | `—` |
| `^RUT` | 1 | 1 | `^RUT(<vacío>)` |
| `^PERSONALIDAD` | 1 | 1 | `—` |
| `^SYSERR` | 1 | 1 | `^SYSERR(<expr>)` |
| `^HELP` | 1 | 1 | `—` |
| `^NODO` | 1 | 1 | `^NODO(<clave>)` |
| `^ns` | 1 | 1 | `^ns(<expr>)` |
| `^SPACE` | 1 | 1 | `^SPACE(<expr>,<clave>)` |
| `^NAME` | 1 | 1 | `^NAME(<expr>,<expr>)` |
| `^NOEXISTE` | 1 | 1 | `—` |
| `^SMITHID` | 1 | 1 | `^SMITHID(<clave>)` |
| `^%` | 1 | 1 | `—` |
| `^%UTL` | 1 | 1 | `^%UTL(<expr>)` |
| `^%AGENTE` | 1 | 1 | `^%AGENTE(<expr>,<expr>)` |
| `^CRONLOG` | 1 | 1 | `^CRONLOG(<expr>,<expr>)` |
| `^%NLAN` | 1 | 1 | `—` |
| `^LLMUSE` | 1 | 1 | `—` |

## Notas medidas que valen para cualquier global

- `$DATA(^X)` devuelve **10** si hay descendientes, no 1: comprobar
  `!= 0`, no `= 1` (bug real corregido el 8-dic-2026).
- `$ORDER` necesita empezar por `""` y terminar en `Q:K=""`.
- Las claves son **cadenas**: el orden es alfabético, no numérico.
- Recorrer con `$ORDER` por nivel; recorrer TODO el árbol en cada tick
  es lo que saturó la NAS (327 GB en 5 días).
- En 32 bits el mapa de LMDB topa en ~1400 MB.
- Las globales que **solo** usa el servidor en Rust se nombran como
  texto (`get_str(host, "RUTA", …)`) y este mapa no las ve: el
  escáner busca `^GLOBAL` en rutinas y fuentes del motor.

