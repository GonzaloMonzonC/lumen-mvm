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

## Criterio para llevarlo al motor

Sólo entraría si (a) el efecto aguanta en un banco de ~100 con 3 pasadas, y
(b) el prompt de reescritura deja de meter identificadores genéricos (prohibir
ángulos, pedir términos del dominio, tope de 10–12 términos).

Coste en producción: **una llamada al LLM por consulta** antes de recuperar
(~2–3 s en el Asus). Con el gain actual (+7 puntos, en el borde del ruido) no
compensa; con +15 sí.
