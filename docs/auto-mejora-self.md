# Auto-mejora: `%SELF`, lo que ya existe y lo que le falta

Escrito al descubrirlo el 9-dic-2026, mientras construíamos desde cero una
herramienta de validación que **ya existía en producción**. Este documento es
para que no vuelva a pasar.

---

## 1. El bucle que ya funciona (`%SELF`, v1, desde el 18-sep-2026)

`%SELF` es un agente que **se reescribe a sí mismo**. El ciclo, leído de la
rutina:

```
1. PIDE     al LLM una rutina M nueva para un objetivo
2. PIDE     en el MISMO prompt los valores esperados  → ^SELF("exp",1..N)
3. INSTALA  la rutina (zroutines:save) con ^TST vacío
4. PRUEBA   en un PROCESO HIJO con tope de tiempo ($DEVICE("spawn:run"))
            comparando ^TST(i) con ^SELF("exp",i)  → "VED1" o "VED0"
5. FEEDBACK si falla, devuelve el error real al LLM y vuelve a intentarlo
```

Y no es teoría: el sandbox está medido. Cuando el candidato cuelga, `spawn:run`
devuelve `TIMEOUT` y el padre no muere — se caza al hijo y el fallo queda como
feedback, con la explicación del error de sintaxis de M incluida.

**La lección incómoda**: hoy construimos `tools/casos.py` (PDB limpia, tope de
tiempo, testigo externo) sin saber que esto existía. Dos implementaciones de la
misma idea porque no había un documento que dijera «esto ya está». Ese es el
coste real de no tener el manual: no es leer más, es **rehacer sin saberlo**.

---

## 2. El agujero: el testigo lo escribe el que propone

En el paso 2, los valores esperados salen **del mismo LLM** que escribe el
código. El prompt pide: *«3) Los resultados van a `^TST(1)`…»* y el modelo
devuelve, en la misma respuesta, el código y lo que espera que produzca.

Eso significa que un candidato que devuelve `1` con un testigo que espera `1`
**pasa el test**. Y no es hipotético: la primera propuesta que generamos hoy
contaba espacios de nombres en vez de documentos y devolvía **1 donde hay 1.760**.

Un test que el examinador escribe junto con su propia respuesta no verifica: confirma.

---

## 3. Cómo se cierra

Tres piezas, cada una con una fuente de verdad distinta:

| Pieza | Qué comprueba | De dónde sale la verdad |
|---|---|---|
| `tools/audita_pdb.py` | **la forma**: ¿el espacio de nombres existe? ¿recorre el nivel correcto? | `$DEVICE("pdb:censo")` — la estructura real del nodo |
| `tools/casos.py` | **el resultado**: PDB limpia, tope de tiempo, valor esperado | un fichero de casos escrito **fuera** del prompt |
| `%SELF` | **el ciclo**: generar, instalar, probar, corregir | el LLM (aceptable para *iterar*, nunca para *aprobar*) |

La regla que sale de aquí, y que vale para cualquier auto-mejora futura:

> **El que propone el código no puede definir el testigo.**
> Iterar con el LLM está bien; aprobar, no.

Y hay una fuente de verdad aún mejor que un fichero: **otro nodo**. Si la rutina
calcula algo sobre `^RAG`, el nodo vecino tiene un corpus distinto y la misma
estructura: si el resultado coincide en los dos, la probabilidad de que ambos
estén inventando lo mismo es baja. Eso es lo que hace que la validación
distribuida por MCP tenga sentido — no el consenso, sino la **medición
independiente**.

---

## 4. Lo que queda por hacer

1. **Cambiar el origen del testigo en `%SELF`**: leer los esperados de un fichero
   de casos del repo (`examples/expertos/casos/`) en vez de pedírselos al LLM.
   Si no hay caso para ese objetivo, la propuesta se queda en `^EVO` con estado
   `sin_testigo` y **no se instala**.
2. **Unificar**: `casos.py` como CLI del mismo mecanismo de `spawn:run`, no como
   un sandbox paralelo.
3. **Medir el bucle**: cuántas propuestas pasan a la primera, cuántas tras
   feedback, y cuántas se quedan sin testigo. Sin esas tres cifras, «auto-mejora»
   es una palabra.
