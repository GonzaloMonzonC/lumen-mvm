# Memoria: el corpus y cómo se inyecta

## Dónde vive el conocimiento

En `^RAG`, con tres niveles:

```
^RAG("doc", "<ruta>#<n>", "texto")  = el trozo
^RAG("doc", "<ruta>#<n>", "ruta")   = el fichero de origen
^RAG("doc", "<ruta>#<n>", "fuente") = cómo se generó (indexar_repo, ficha, rutina…)
```

El id lleva **la ruta y el número de trozo**: por eso una respuesta se puede abrir
en el fichero original. Sin eso, una cita no es una cita, es una decoración.

## Cómo se construye

```bash
python tools/indexar_repo.py --repo . --incluir routines docs \
    --corpus corpus/nodo.m --manifiesto corpus/nodo.json
lumen-mvm -p nodo.db -r routines corpus/nodo.m
```

El indexador trocea **por tipo**: código a ~150 caracteres, prosa a ~345, y
descarta el texto que se repite en muchas páginas (menús, avisos, «relacionados»),
porque gana por frecuencia sin aportar nada. Cada corrida deja un manifiesto con
qué entró, qué se saltó y por qué, y una huella `sha256` para saber si el corpus
está al día.

## La recuperación: BM25

Se puntúa con BM25 (`k1=1,2`, `b=0,75`) y se devuelven los `k` mejores. Cuatro
detalles que cambian el resultado:

1. **Identificadores cortos con dígito** (`F4`, `Q1`) se indexan. Sin esto, la
   pregunta por `F4` no encuentra su ficha.
2. **Los acentos no separan** (`intrínseca` ≡ `intrinseca`).
3. **El nombre del símbolo suma**, en lugar de sustituir: quien pregunta por `$O`
   quiere la ficha de `$O` y también los trozos que lo usan.
4. **El título de la sección va dentro del trozo.** Sin él, un trozo que dice
   «devuelve 10» no se encuentra.

## Inyección en la conversación

El corpus recuperado entra en el **mensaje de sistema**, con tres instrucciones:

- este contexto es la fuente de verdad, aunque contradiga lo que el modelo sepa;
- cada afirmación debe apoyarse en un trozo y citarlo;
- si el contexto no responde a la pregunta, hay que decir **`NO_CONSTA`**.

Medido en producción: sin inyección, `prompt_tokens` = 21 y el modelo improvisa;
con inyección, 351 y cita. **El coste de la verdad son tokens.**

## Dos umbrales, y no son lo mismo

| Perilla | Qué controla |
|---|---|
| `^CONFIG("rag_min_score")` | a partir de qué puntuación un trozo entra en el contexto |
| `^CONFIG("llm_memory_min_pct")` | qué porcentaje del presupuesto de memoria puede ocupar |

Se leen **del nodo**, no de una constante del binario. Un nodo sin calibrar tiene
un umbral prestado, y eso hay que saberlo antes de fiarse de sus respuestas.

## El alcance del corpus (`rag_scope`)

`rag_scope` filtra por **prefijo de id**. Tres valores que hay que distinguir:

```
"*"     → todo el índice (NO es un prefijo literal)
"doc/"  → solo los documentos cuya ruta empieza por doc/
""      → igual que "*"
```

Un `*` tratado como prefijo literal no encuentra nada: el contexto llega vacío y
el modelo responde de memoria. Es el fallo más silencioso de todo el sistema,
porque el nodo sigue contestando con seguridad.

## Cómo se comprueba que sirve

Con **bancos de preguntas**, no con impresiones:

- preguntas cuya respuesta está en el corpus, con el documento esperado;
- preguntas de control, cuya respuesta **no** está, para medir si el nodo se
  abstiene;
- se mide acierto por posición (`@1`, `@3`, `@5`) y separación entre dentro y
  fuera del corpus.

Sin banco no hay experto: hay alguien que habla con seguridad. Y la abstención es
la mitad del resultado — un nodo que acierta 90 de 100 pero contesta las 10 que no
sabe es peor que uno que acierta 80 y calla las otras 20.
