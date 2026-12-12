# ¿Merece la pena el RAG semántico en este corpus? — medido el 12-dic-2026

Respuesta corta: **no, con este modelo**. Y se supo en 2 horas, no en dos semanas
de trabajo.

## Método

1. `tools/emb_corpus.py`: 25.227 trozos embebidos con
   `paraphrase-multilingual-MiniLM-L12-v2` (384 dims, el mismo que usa el device
   `vec:*` en Rust con mean pooling). **27,9 min**, matriz de 37 MB.
2. `tools/eval_semantico.py`: hit@k por coseno sobre los dos bancos.
3. `tools/banco_recuperacion.py`: hit@k léxico contra el nodo, **k=10** para
   comparar peras con peras (la herramienta devuelve hasta 10 candidatos).

## Resultados (k=10, misma verdad en los dos casos)

| banco | léxico | semántico | diferencia |
|---|---|---|---|
| **parafraseado** (70 preguntas generadas por el nodo) | **25,7%** | 20,0% | −5,7 |
| **a mano** (29, vocabulario del documento) | **86,2%** | 79,3% | −6,9 |

A k=5 el semántico gana por poco en el banco difícil (17,1% vs 14,3%), pero a
k=10 el léxico lo supera. **En ningún punto de operación el semántico es mejor.**

## Por qué (hipótesis, no conclusiones)

- El modelo es pequeño (384 dims, int8, multilingüe): bueno para "de qué va esto",
  flojo para distinguir *cuál* de los 4 trozos de un mismo documento responde.
  La verdad del banco es el FICHERO, no el tema: se le pide precisión de documento.
- El corpus es muy homogéneo (código y docs del mismo proyecto, 58% de un solo
  árbol): todo se parece con todo, y el coseno se aplana.
- Los trozos llevan la ruta en la cabecera (`[docs/servidor-llm/07-foro.md]`), que
  al embeber actúa como ruido compartido entre trozos del mismo fichero.

## Qué NO se hace, y por qué

- **No se guardan 25k vectores en la PDB.** Serían ~13-37 MB y una consulta
  híbrida más que mantener, para −6 puntos de acierto.
- **No se toca `rag:query`**: sigue léxico, con `min_pct=35` y `k=2` (medidos).

## Lo que SÍ queda, y sirve

- El device `vec:*` está implementado, probado y verificado en el asus
  (**45,3 ms** por consulta, `cos` 0,53 entre textos parecidos y 0,22 entre
  distintos). No es código tirado: es la pieza que hará falta si algún día entra
  un modelo mejor, y hoy sirve para agrupar/deduplicar textos en M.
- El instrumento de medida (`rag_query`, `banco_recuperacion`, `emb_corpus`,
  `eval_semantico`), que ya evitó una inversión equivocada una vez.

## Si se quiere reintentar

El candidato sería un modelo de 1024 dims (`intfloat/multilingual-e5-large`),
asumiendo ~1,5 h de embebido del corpus y sin garantía: el problema puede no ser
el modelo sino que la tarea (elegir el fichero correcto entre 1.900) es dura para
un vector de 384 números. Antes de eso, convendría **arreglar el banco**: exigir
que la pregunta no sea respondible por otro fichero, para que el techo medido sea
real y no un artefacto.
