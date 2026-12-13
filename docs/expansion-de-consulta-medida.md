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

## Lo que NO se sostiene

Con n=70, el IC95 de 26/70 es 26–49 % y el de 21/70 es 20–41 %: **se solapan**.
La mejora es consistente en dirección y tamaño relativo (MRR +29 %), pero no está
demostrada a este n. Hace falta un banco de ~100–150 y/o repetir con otra
redacción del prompt.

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
