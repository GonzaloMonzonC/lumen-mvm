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

## Las cuatro perillas de la memoria

Todas se leen de `^CONFIG` **en cada petición** (no hace falta reiniciar) y
ninguna es una constante del binario. Un nodo sin calibrar tiene una política
prestada, y eso hay que saberlo antes de fiarse de sus respuestas.

| Perilla | Qué controla | Si no está |
|---|---|---|
| `llm_memory_min_pct` | **umbral de relevancia**: qué fracción (en %) de la masa idf de la consulta debe cubrir el trozo para entrar | 70 |
| `llm_memory_k` | **cuántos** trozos se inyectan como máximo | 2 |
| `llm_memory_max_chars` | tope de caracteres del contexto inyectado | 4000 |
| `llm_memory_expand` | `0` apaga la reescritura del alias `lumen-ds-memory-plus` | encendida |

Lo medido, para no confundir perillas (detalle en
`docs/expansion-de-consulta-medida.md`): bajar `min_pct` de 35 a 10 **no cambia
los aciertos** —las mismas 5 de 20— y sólo llena el prompt de citas
irrelevantes; subir `k` de 2 a 10 tampoco mueve el acierto final, que ahí está
limitado por el modelo (cita en 1 de cada 4 respuestas), no por el índice.

## El índice: 5 ms o 1.548 ms, sin término medio

La recuperación funciona de dos maneras y **la diferencia no se nota en la
respuesta, sólo en el reloj**:

| estado | qué hace | medido en el nodo Asus |
|---|---|---|
| `state=ready` | consulta el índice invertido | **5,5 ms** |
| `state=ausente` | recorre los trozos uno a uno (scan) | **1.548 ms** |

Devuelve lo mismo por los dos caminos (paridad comprobada, hash idéntico), así
que un nodo sin índice *parece* que va bien: es 283 veces más lento y nadie se
entera. Por eso el estado no se adivina, se pregunta:

```m
W $DEVICE("rag:index:stats")
; state=ready;ns=RAG;n_index=31971;n_reales=31971;deriva=0;totaltok=…;built_unix=…
```

`deriva` es `n_reales - n_index`: si no es 0, el índice no cuadra con el corpus.
Si está `ausente`, se construye (11,8 s para 31.971 trozos, 32.305 términos):

```m
W $DEVICE("rag:index:build","RAG")
```

⚠️ `$DEVICE("rag:stats")` **no sirve para esto**: devuelve sólo `docs=N;chars=M`
y no trae `state`, `n_index` ni `deriva`. Leerlo en lugar de `rag:index:stats`
hace que un diagnóstico dé rojo permanente por mirar la fuente equivocada.

## El alias experimental `lumen-ds-memory-plus`

Hace lo mismo que `lumen-ds-memory` **más** una reescritura previa de la pregunta
al vocabulario del corpus, y busca con la **unión** (pregunta original +
reescritura). La reescritura sola empeora el resultado: se suma, no se sustituye.

- Cuesta **una llamada extra al modelo**: medido +3,4 s por consulta.
- Si la reescritura falla, busca sólo con la original: nunca rompe la petición.
- Se apaga sin recompilar con `^CONFIG("llm_memory_expand")=0`.

Medición completa y por qué: `docs/expansion-de-consulta-medida.md`.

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

### Excluir sin enumerar (`-` o `!` delante)

Hasta el 14-dic-2026 el alcance solo era lista de permitidos: apagar un corpus
(p. ej. el de código, que va con prefijo `codigo/`) obligaba a enumerar todos los
prefijos de la documentación. Ahora un elemento con **`-`** o **`!`** delante
excluye:

```
"codigo/"              → solo el corpus de código
"*,-codigo/"           → todo MENOS lo que empieza por codigo/   (igual: "*,!codigo/")
"docs/|!docs/borradores/" → docs/ salvo lo que empiece por docs/borradores/
```

Separadores: `,` `;` `|` (los mismos que ya aceptaba `rag_scope`). Vacío o `*` =
sin filtro. Se aplica en los tres sitios que filtran (scan, índice invertido y
vectores) y el índice recalcula `N` y `avgdl` sobre el subconjunto que queda.

Apagar el corpus de código en un nodo que lo tiene cargado:

```bash
S ^CONFIG("rag_scope")="*,-codigo/"
```

y para volver a tenerlo todo, se borra la clave o se pone `"*"`.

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
