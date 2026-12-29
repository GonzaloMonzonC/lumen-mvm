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
| `$E` | **Extrae** una subcadena por posición: `$E(txt,1,9)`. | |
| `$F` | **Busca** una subcadena y devuelve su posición; `0` si no está. | `I $F(T,"LMDB")>0`. 225 usos |
| `$P` | Devuelve un **trozo** entre separadores: `$P(h,",",2)`. | |
| `$L` | **Longitud**: de una cadena, o número de elementos de una lista. | `$L(txt)` / `$L(lista,",")` |
| `$TR` | **Traduce** caracteres uno a uno (no subcadenas). | |
| `$H` | **Fecha y hora** interna del sistema (horolog). | `$P($H,",",2)` = segundos del día |
| `$S` | **Select**: devuelve el valor del primer par condición:valor que se cumpla. | |
| `$A` | **Código** numérico de un carácter. | |
| `$C` | **Carácter** a partir de su código. | |
| `$DEVICE` | Llama a un **device** del nodo: RAG, LLM, MCP, HTTP, SSH, DDP. | Ver la sección de devices |
| `$DEVICE("rag:query")` | Busca en el corpus del nodo y devuelve los trozos con su `[id]`. | Acepta umbral y modo diagnóstico |
| `$DEVICE("llm:call")` | Llama al modelo del nodo con un prompt. **Cede el turno**: la MVM reejecuta el programa. | Por eso las rutinas que lo usan deben ser idempotentes |
| `$DEVICE("mcp:call")` | Llama a una herramienta de otro nodo. **No firma**. | Para ejecución remota usar `mcp:run` |
| `$DEVICE("pdb:censo")` | Censo de la base en solo agregados: espacios, claves, profundidad, bytes. | Los espacios de sistema no publican sus claves |
| `$DEVICE("llm:probe")` | Comprueba un proveedor y modelo con un prompt mínimo, sin gastar una respuesta completa. | Devuelve latencia y si responde |
| `$DEVICE("llm:lat")` | Latencia de la última llamada: `net_ms\|total_ms`. `net` es **solo** el HTTP. | Sirve para separar red de modelo |
| `$DEVICE("llm:fork")` | Lanza una llamada y devuelve un **id** en vez de esperar. | Se recoge con `llm:await` |
| `$DEVICE("llm:await")` | Espera el resultado de un `llm:fork` por su id. | Sin él, `fork` no sirve de nada |
| `$DEVICE("llm:free")` | Pide a la cadena de modelos gratuitos una respuesta. | Sin `OPENROUTER_API_KEY` la cadena falla |
| `$DEVICE("http:get")` | Petición HTTP GET con cabeceras; devuelve el cuerpo. | 10 usos |
| `$DEVICE("http:post")` | Petición HTTP POST con cuerpo JSON y cabeceras. | 4 usos |
| `$DEVICE("sys:top")` | Foto del proceso y del sistema (CPU, memoria, uptime) más globales del nodo. | Es la fuente de `/health` |
| `$DEVICE("rag:stats")` | Cuántos documentos y caracteres tiene el corpus del nodo. | `docs=N;chars=M` |
| `$DEVICE("ddp:pull")` | Trae los cambios de un espacio de nombres desde el hub DDP. | El par se declara en `^CONFIG("mount",NS)` |
| `$DEVICE("ddp:push")` | Empuja los cambios de un espacio de nombres al hub. | |
| `$DEVICE("ddp:health")` | Estado del enlace DDP: alcanzable, versión, desfase. | |
| `$DEVICE("ddp:cache")` | Estado de la caché DDP local. | |
| `$DEVICE("ddp:agent")` | Envía un mensaje a otro agente por DDP. | |
| `$DEVICE("zroutines:save")` | Guarda las rutinas del nodo en un fichero. | Es lo que permite llevarse el código |
| `$DEVICE("ssh:exec")` | Ejecuta un comando en otra máquina por SSH. | Credenciales fuera del corpus |
| `$DEVICE("mcp:list")` | Lista los pares MCP registrados en `^SYS("MCP",…)`. | |
| `$DEVICE("mcp:ping")` | Comprueba que un par responde. | |
| `$DEVICE("mcp:tools")` | Lista las herramientas que expone un par. | |
| `$DEVICE("mcp:run")` | Ejecuta una rutina `MCP*` en otro nodo con **firma** ed25519, `^FLOTA` y `seq` contra replay. | Devolverá evidencia, no respuestas largas: cede el turno |
| `$DEVICE("spawn:run")` | Ejecuta un comando o script en un **proceso hijo** con tope de tiempo; si cuelga, la salida empieza por `TIMEOUT`. | Es el sandbox que ya usa ``%SELF` para probar código generado (18-sep) |
| `$DEVICE("py:call")` | Llama a un **Python caliente** por tarjeta (proceso reutilizado, LUMEN SHM): `$DEVICE("py:call",tarjeta,metodo,query,cuerpo,[timeout])`. | El proceso se reutiliza (no arranca por peticion); tarjeta en `^CONFIG("py_call")` |
| `$DEVICE("py:status")` | Estado de las tarjetas `py:call` (procesos vivos). | |
| `$DEVICE("ext:call")` | Llama a una funcion de una **libreria nativa** C/C++: `$DEVICE("ext:call","lib:fun",args...)`. | Allowlist `^CONFIG("ext_allow")`; sin ella, deshabilitado |
| `$DEVICE("ext:list")` | Manifiesto de una libreria nativa (que funciones expone). | |
| `$DEVICE("ext:info")` | Librerias nativas cargadas. | |
| `$DEVICE("shell:exec")` | Ejecuta un **binario del sistema** (allowlist `^CONFIG("shell_allow")`), con timeout en segundos; el arg `@stdin` va por STDIN. | 1,32 s por llamada (arranca Python cada vez) -> usar `py:call` en caliente |
| `$DEVICE("json:set")` | Pone un campo en un JSON y devuelve el JSON nuevo; ruta con puntos/indices (`"a.b[2]"`). | No crea arrays; el indice debe existir |
| `$DEVICE("json:del")` | Quita un campo de un JSON (lo deja en `null`). | |
| `$DEVICE("pdb:json")` | Lee un global y lo devuelve como JSON **escapado por Rust**. Con `"crudo"` al final, sin escapar. | En M no hay forma de escapar bien (`$TR` es 1-a-1) |
| `$DEVICE("pdb:jsonv")` | Lee un global como valor JSON (num/bool) sin escapar. | |
| `$DEVICE("pdb:jsonarr")` | Dump de `^NS(i,n)` como array JSON. | |
| `$DEVICE("file:leer")` | Lee un fichero (`exists`, `size`, `leer`, `leer_json`, `escribir`, `append`, `borrar`, `listar`). | El puente para pasar arrays grandes al device gpu |
