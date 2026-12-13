# Expansión de consulta por reescritura: medido, y no como esperaba

**12-dic-2026 · nodo Asus · corpus 25.227 trozos · banco generado de 70 preguntas
(verdad = `doc_origen`) · BM25 idéntico al del motor, medido en local
(`tools/bm25_baseline.py`, que replica `rag_tokens` + el scorer de `host.rs`).**

## Punto de partida

El motor **ya es BM25** (k1=1.2, b=0.75, idf de Robertson/Sparck-Jones, score
normalizado por la masa idf de la consulta). La réplica local da lo mismo que el
motor: hit@10 21/70 (30 %). No había nada roto en el ranking.

## Las tres variantes

Misma pregunta, mismo corpus, mismo BM25. `tools/reescribe_banco.py` pide al LLM
una reescritura «con el vocabulario de la documentación», **sin memoria** (con el
RAG activo el modelo vería el contexto y la medida se contaminaría).

| variante | hit@1 | hit@3 | hit@5 | hit@10 | MRR |
|---|---|---|---|---|---|
| original | 5 (7 %) | 10 (14 %) | 14 (20 %) | **21 (30 %)** | 0,133 |
| solo reescrita | 1 (1 %) | 3 (4 %) | 4 (6 %) | **9 (13 %)** | 0,041 |
| **unión** (original + reescrita) | 6 (9 %) | 14 (20 %) | 19 (27 %) | **26 (37 %)** | 0,172 |

**Sustituir la pregunta por la reescritura la hunde a la mitad.** El motivo se ve
en la salida del modelo: devuelve identificadores genéricos entre ángulos
—`<value>`, `<function>`, `<conceptCellValue>`— y **tira los términos que
discriminaban** («binomios», «epoch», «sello de bloque»). Buscar sólo con eso es
buscar con las palabras más comunes del corpus.

**La unión conserva lo que discriminaba y añade vocabulario del dominio**: +7
puntos en hit@10, +7 en hit@3, +6 en hit@5, top-1 de 7 % a 9 %, y **MRR
0,133 → 0,172 (+29 %)**. Mejora en todas las k a la vez, que es la firma de un
efecto real y no de un reordenamiento.

## Réplica con banco nuevo de 119 (clave de trozo) y prompt endurecido

`tools/tanda120.sh` genera un banco nuevo de 119 preguntas (86 ficheros distintos,
con `clave` = id de trozo) y repite las tres variantes. **Mismo corpus, mismo
BM25, comparación emparejada por pregunta.**

| variante | hit@1 | hit@3 | hit@5 | hit@10 | MRR |
|---|---|---|---|---|---|
| original | 14 (12 %) | 27 (23 %) | 33 (28 %) | 41 (**34 %**) | 0,184 |
| solo reescrita | 9 (8 %) | 17 (14 %) | 19 (16 %) | 27 (**23 %**) | 0,117 |
| **unión** | 17 (14 %) | 29 (24 %) | 36 (30 %) | 49 (**41 %**) | 0,214 |

**McNemar exacto (emparejado, hit@10):**

- unión vs original: **11 preguntas arregladas, 3 rotas** → p = 0,057 (dos colas),
  **p = 0,029 a una cola**. La hipótesis era direccional y previa a la medida, así
  que el contraste a una cola es legítimo — pero se dan los dos números porque
  p = 0,057 está justo por encima de la convención del 5 %.
- solo-reescrita vs original: **14 arregladas, 28 rotas** → p = 0,044 →
  **significativamente PEOR**. Confirmado con n=119, no es artefacto del n=70.

**El tamaño del efecto se replicó**: +7 puntos en hit@10 en los dos bancos
independientes (30→37 con 70 preguntas; 34→41 con 119) y MRR +29 % / +16 %. Dos
muestras distintas dando el mismo +7 es más informativo que cualquiera de los dos
p-valores por separado.

**El control que descarta «más términos = mejor»**: el PRF añadía 5–10 términos
por pregunta sacados del top-10 recuperado y **no movió nada** (26–31 %). Si el
beneficio de la unión fuera sólo alargar la consulta, el PRF habría subido igual.
Sube el vocabulario que elige el LLM, no la longitud.

## Otras dos cosas medidas el mismo día

- **Realimentación ciega (RM3/PRF)**: 19 configuraciones (N=5/10/20 docs, M=5/10
  términos, peso 0,2/0,3/0,5). hit@10 se queda en 26–31 % frente al 30 % de
  partida: no hace nada. Los términos que saca del top-10 de un vecindario ya
  equivocado son genéricos y refuerzan ese mismo vecindario.
- **Densidad de distractores**: mismo BM25, corpus restringido a los 70 ficheros
  que el banco cita (8.108 trozos en vez de 25.227): hit@10 30 % → **51 %**.
  O sea, ~21 puntos de la pérdida son competencia entre trozos, no vocabulario.
  Cualquier comparación con demos de corpus pequeño (cientos de trozos) no
  transfiere a este corpus.

## ¿Queda «limpiar el prompt»? Medido: no hace falta

`tools/diagnostico_reescritura.py` cruza los términos añadidos por la reescritura
con su `df` en el corpus y con si la pregunta se arregló o se rompió (detalle
emparejado). Sin llamar al LLM.

| grupo (hit@10, unión vs original) | n | añadidos | en el corpus | fuera del corpus |
|---|---|---|---|---|
| arreglada | 11 | 5,5 | **3,6** | 1,9 |
| rota | 3 | 4,3 | **3,0** | 1,3 |
| igual | 105 | 4,4 | **2,0** | 2,4 |

Dos conclusiones:

1. **Los términos inventados no cuestan nada.** Casi la mitad de lo que añade el
   modelo no existe en el índice (`adapter`, `monotonic`, `invalidinput`…): no
   tienen postings, no puntúan, no diluyen. Endurecer el prompt para que no los
   meta **no mejora la recuperación** — sólo acorta la línea.
2. **Lo que distingue a las arregladas es cuántos términos REALES del corpus
   añaden: 3,6 frente a 2,0.** Y casi todos los que acierta están en el corpus y
   son de baja frecuencia (`discriminativos` ≈ `en corpus` en los tres grupos).
   El modelo ya elige el vocabulario correcto cuando acierta; no hay un sesgo de
   prompt que corregir.

Por eso la vía «limpiar el prompt» se descarta con datos y no se gastan otras 119
llamadas. Si se quiere más, el camino es otro mecanismo (feedback de acierto, o
un índice semántico de verdad), no retocar el texto del prompt.

## El alias en producción: `lumen-ds-memory-plus`

Implementado en `serve.rs` como **alias de modelo**, no como default: se elige
por petición y el resto del nodo no cambia.

- Aparece en `GET /v1/models` con la clave (el rol anónimo no ve ninguno).
- En Hermes está dado de alta en `providers.asus.models` → seleccionable como
  cualquier otro modelo del proveedor `asus`.
- Hace lo mismo que `lumen-ds-memory` **más** una reescritura previa de la
  consulta, y busca con la **unión** (pregunta original + reescritura).
- Si la reescritura falla, busca sólo con la original: **nunca rompe la petición**.
- Se apaga sin recompilar con `^CONFIG("llm_memory_expand")=0` (se lee fresca).

**Coste medido** (misma pregunta, sin `max_tokens` en la petición, dos pasadas):

| modelo | latencia |
|---|---|
| `lumen-ds-memory` | 2,5 s · 3,3 s |
| `lumen-ds-memory-plus` | 6,1 s · 6,8 s |

**+3,4 s por consulta**, que es la llamada extra de reescritura. El log del nodo
lo deja escrito: `[llmsrv] expansion: «…»`.

⚠️ Con `max_tokens` bajo (800) la misma pregunta tardó **22,5 s**: deepseek-flash
agotó el cap razonando dos veces y el nodo reintentó a 1600 y 3200. No es del
modo plus — es el tope de salida. Sin tope, 6,8 s.

## Criterio para llevarlo al motor

Sólo entraría si (a) el efecto aguanta en un banco de ~100 con 3 pasadas, y
(b) el prompt de reescritura deja de meter identificadores genéricos (prohibir
ángulos, pedir términos del dominio, tope de 10–12 términos).

Coste en producción: **una llamada al LLM por consulta** antes de recuperar
(~2–3 s en el Asus). Con el gain actual (+7 puntos, en el borde del ruido) no
compensa; con +15 sí.
