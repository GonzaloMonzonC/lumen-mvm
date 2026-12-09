# Expertos en nodos: tres MVMs que saben lo suyo y colaboran

Ejemplo ejecutable de la idea central de LUMEN: **un nodo es una fila**, con su
corpus, su clave y su criterio. Tres nodos, tres dominios, y una regla que vale
más que cualquier demo: **si el dato no está en el corpus, el nodo se calla y
dice por qué**.

Corpus: el propio repo de `lumen-mvm` (102 rutinas, ~290 KB de documentación y
fuente). No hay datos inventados: lo que responde un experto está en su corpus y
se cita con su `[id]`.

---

## 1. Los tres expertos

| Nodo | Sabe de | Corpus | Trozos | k | Medido |
|---|---|---|---|---|---|
| **Maat** | el lenguaje M: cómo se escribe, qué hace cada rutina, dónde rompe el intérprete | 89 rutinas `%*` + 14 `.m` de test + guía de limitaciones | 1.760 | 4 | dato@4 **28/30** |
| **Seshat** | guardar y mover datos: LMDB, compactación, semillas, el caso DS216se | `caso-nas-ds216se.md`, `07-lumen-memory.md`, `cron-interno.md`, `%LMB %DS %DIAG %LCHK`, `lmdb_compact.rs`, `sqlite2lmdb.rs`, benches | 400 | 4 | dato@4 **29/30** · doc@4 100 % |
| **Thot** | hablar entre nodos: descubrimiento, MCP, claves, exponer un nodo | `lumen-mvm-y-lumen-protocol.md`, `exponer-un-nodo.md`, `net.rs`, `serve.rs`, `%NET`, `MCP*`, `bateria_enjambre.py` | 602 | 8 | dato@8 **87 %** |

Los corpus son **disjuntos** (cero ficheros compartidos, verificado por script).
Eso es lo que hace que el acto 1 del ejemplo signifique algo.

**El troceado no es universal**: 150 caracteres para Maat y Seshat, 345 para Thot.
Medido: Thot empeora al trocear fino (67 % → 63 %) porque su corpus son
argumentos de varios párrafos. Un troceado global habría empeorado dos de tres.

---

## 2. Los tres actos

### Acto 1 · aislamiento

Maat, preguntado por algo que no es suyo:

```
RAG: sin resultados · n=0;bajo_umbral=27;max_bajo=0.33;umbral=0.50;docs=1760
     · si el dato existe, baja ^CONFIG("rag_min_score")
```

No dice «no lo sé» a secas: dice **cuántos trozos descartó y con qué puntuación**.
El consumidor distingue «no está» de «está por debajo del corte».

### Acto 2 · dominio

```
La rutina %ARB convierte un árbol PDB en conocimiento (v2.2) [routines/%ARB.m#1].
Su regla 1: las llamadas $DEVICE van siempre en el label %ARB, inline.
```

Por la vía nativa `%RAG` (~4 s con el LLM) y por el gateway compatible con OpenAI
(~1,2 s). Mismo corpus, misma cita.

### Acto 3 · colaboración firmada

Thot delega en Seshat con **ejecución remota firmada** (ed25519 + `^FLOTA` +
anti-replay por `seq`), y Seshat devuelve evidencia de **su** corpus:

```
1  pdb_set  → Seshat guarda la pregunta en SU PDB
2  mcp:run  → Seshat ejecuta SU rutina MCPRAG  (firma + confianza + seq)
3  pdb_get  → Thot lee la evidencia
```

```
— [src/bin/lmdb_compact.rs#13] (s=0.45) «¿mapa menor que el fichero?
  mapsize={mapsize_mb} MB · en 32 bits el tope es 1400»
```

**Por qué devuelve evidencia y no una respuesta**: `%RAG` cede el turno en la
llamada al LLM, así que una rutina remota devolvería antes de tener la respuesta
(`[Yielded]` y `^MCPOUT` en «(sin respuesta)», medido). Devolver los trozos es
determinista, rápido y deja citar al otro nodo.

---

## 3. Ponerlo en marcha

```bash
# 1. corpus y PDB de cada experto (los tres son disjuntos)
python examples/expertos/preparar.py --repo .. --salida ./nodos

# 2. arrancar (respeta el umbral calibrado de cada uno)
cd nodos/maat && lumen-mvm -p maat.db -r ../../../routines --serve --port 8150 --bind 127.0.0.1
cd nodos/seshat && lumen-mvm -p seshat.db -r ../../../routines --serve --port 8151 --bind 127.0.0.1
cd nodos/thot   && lumen-mvm -p thot.db   -r ../../../routines --serve --port 8152 --bind 127.0.0.1

# 3. el acto 3, con la clave del nodo que pregunta
cd nodos/thot && LUMEN_CLAVE=$PWD/clave.key lumen-mvm -p thot.db acto3.m
```

Cada nodo necesita además:

```
S ^CONFIG("nombre_nodo")="maat"
S ^CONFIG("rag_min_score")=0.50        ; calibrado con SU corpus, no global
S ^CONFIG("llm_memory_min_pct")=50     ; el gateway tiene su propia perilla
S ^CONFIG("llm_model_ds")="deepseek-chat"
```

Y `^FLOTA` con las claves públicas de los tres (formato `^FLOTA(<barco>,"clave")`).
Sin eso, `mcp:run` rechaza la ejecución remota — es la puerta 3, y funciona.

---

## 4. Lo que este ejemplo demuestra y lo que no

**Demuestra**: aislamiento por corpus, abstención con motivo, citas verificables,
y colaboración firmada entre nodos con confianza explícita.

**No demuestra**: auto-mejora ni ejecución de código generado. Para eso hace
falta la puerta de la sección 5, que hoy no está implementada.

---

## 5. Siguiente paso: código propuesto por los nodos

`EVOLUCIONA.m` ya existe y hace lo correcto: el nodo **propone** una rutina con su
LLM y **no la ejecuta ni la promueve**. Deja la fuente en `^EVO("prop",…)` y la
promoción es un acto aparte y explícito.

Una app que reparta la escritura de código entre nodos necesita cuatro puertas,
en este orden:

1. **Propuesta** — el nodo escribe la rutina y declara qué globales toca.
2. **Compilación sin ejecución** — se compila y se comprueba que solo usa
   globales de una lista blanca.
3. **Ejecución en espacio de nombres propio** — `^SANDBOX`, con tope de tiempo,
   sin acceso a `^CONFIG`, `^FLOTA`, `^LLMKEY`, `^SECRETS`.
4. **Promoción** — solo si pasa los bancos (`tools/banco_ids.py` y el banco
   conceptual) y no degrada ninguno.

Sin la puerta 3, ejecutar código generado por un LLM en el mismo espacio de
nombres que `^CONFIG` es un incidente esperando su turno: una rutina puede
`K ^CONFIG` y dejar el nodo sin configuración, o quedarse en un bucle infinito
sin tope. El prefijo `MCP` de `mcp:run` es el precedente: **la ejecución remota
ya está limitada por lista blanca**; la generada debe estarlo igual.

Y la puerta 4 no es burocracia: es lo que convierte «el nodo propone» en «el nodo
mejora». Sin medir contra los bancos, la auto-mejora es deriva con buena prensa.

### Medido el 9-dic-2026 (esto no es teoría)

Se pidió a Maat: *«rutina NODECNT que cuente cuántos documentos hay en `^RAG`»*.
`EVOLUCIONA` devolvió en 1 segundo:

```m
MCPG_GEN ; Genera rutina NODECNT que cuenta docs en ^RAG y escribe en ^EVO
 N COUNT,SET
 S COUNT=0,SET=""
 F  S SET=$O(^RAG(SET)) Q:SET=""  S COUNT=COUNT+1
 S ^EVO("res")=COUNT
 Q
```

Compila, se ejecuta, y **devuelve 1 cuando hay 1.760 documentos**: recorre el
primer subíndice (solo existe `doc`) en vez de `^RAG("doc",id)`. Es código
plausible, ejecutable y **falso**.

Ese es el argumento entero de las cuatro puertas. Sin la puerta 3 (ejecutar en un
espacio propio con un resultado esperado) y la 4 (comparar contra la verdad), esa
rutina se promueve y el nodo empieza a producir cifras inventadas con la misma
autoridad que las buenas.

**Y el manual que genera `tools/manual_mvm.py` es la otra mitad de la solución**:
si el prompt de `EVOLUCIONA` incluye `MANUAL/$O` y las limitaciones medidas del
intérprete, el mismo LLM deja de proponer `N` (no soportado) y tiene delante la
forma correcta de recorrer una global. Generar el manual y generar el código son
el mismo círculo.

### Puerta 2 y 3 ya existen: `tools/casos.py`

```bash
python tools/casos.py --bin <lumen-mvm> --rutina gen/NODECNT.m --casos casos.json
```

Ejecuta la rutina en una **PDB nueva** (la frontera real en la MVM es otra base en
otro proceso: no hay namespaces que impidan un `K ^CONFIG`), con **tope de tiempo
fuera del intérprete**, y compara cada caso contra la verdad escrita a mano.

Medido con los casos de `examples/expertos/casos/`:

| Rutina | Resultado | exit |
|---|---|---|
| `NODECNT_MALO` (la que generó Maat) | `^EVO("res")` = **1**, esperado 3 → **FALLA** | 1 |
| `NODECNT` (correcta) | 3 → **ok** | 0 |
| `INFINITO` (bucle a propósito) | **TIEMPO AGOTADO (3 s)**, proceso matado | 1 |

El testigo **nunca lo escribe el que propone el código**: si el mismo LLM declara
la rutina y el resultado esperado, puede escribir algo que devuelve 1 y un testigo
que espera 1. La verdad va en un fichero del repo.
