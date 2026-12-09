# Semántica de las intrínsecas — tabla curada

Esto es lo único del manual que **no** se genera del código: qué hace cada
símbolo, en una frase. Se escribe a mano porque la semántica no está en ninguna
parte del repositorio, y un manual que no la diga no sirve para aprender.

Regla: cada fila se apoya en un uso real del corpus o en una medición. Si no
estás seguro, **no la pongas** — el generador marcará el hueco con ⚠ y eso es
mejor que una explicación inventada.

Formato: `| símbolo | qué hace | nota medida |` (el generador lo lee tal cual).

| Símbolo | Qué hace | Nota |
|---|---|---|
| `$O` | Devuelve el **siguiente subíndice** de un global (o el anterior con `-1`). | Recorrido: `S k=$O(^X(k)) Q:k=""`. 96 usos medidos |
| `$D` | Dice si un nodo **existe**: `0` no existe, `1` existe sin descendientes, **`10` si tiene descendientes**. | Comprobar `!= 0`, no `= 1` (bug real corregido el 8-dic-2026) |
| `$G` | Lee un global y devuelve un **valor por defecto** si no existe. | `$G(^CONFIG("x"),0)`. 40 usos |
| `$E` | **Extrae** una subcadena por posición: `$E(txt,1,9)`. | 227 usos |
| `$F` | **Busca** una subcadena y devuelve su posición; `0` si no está. | `I $F(T,"LMDB")>0`. 225 usos |
| `$P` | Devuelve un **trozo** entre separadores: `$P(h,",",2)`. | 192 usos |
| `$L` | **Longitud**: de una cadena, o número de elementos de una lista. | `$L(txt)` / `$L(lista,",")` |
| `$TR` | **Traduce** caracteres uno a uno (no subcadenas). | 66 usos |
| `$H` | **Fecha y hora** interna del sistema (horolog). | `$P($H,",",2)` = segundos del día |
| `$S` | **Select**: devuelve el valor del primer par condición:valor que se cumpla. | 38 usos |
| `$A` | **Código** numérico de un carácter. | 7 usos |
| `$C` | **Carácter** a partir de su código. | 183 usos |
| `$DEVICE` | Llama a un **device** del nodo: RAG, LLM, MCP, HTTP, SSH, DDP. | Ver la sección de devices |
| `$DEVICE("rag:query")` | Busca en el corpus del nodo y devuelve los trozos con su `[id]`. | Acepta umbral y modo diagnóstico |
| `$DEVICE("llm:call")` | Llama al modelo del nodo con un prompt. **Cede el turno**: la MVM reejecuta el programa. | Por eso las rutinas que lo usan deben ser idempotentes |
| `$DEVICE("mcp:call")` | Llama a una herramienta de otro nodo. **No firma**. | Para ejecución remota usar `mcp:run` |
| `$DEVICE("pdb:censo")` | Censo de la base en solo agregados: espacios, claves, profundidad, bytes. | Los espacios de sistema no publican sus claves |
