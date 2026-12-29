# Rutas dinámicas: un endpoint es una fila

Añadir un endpoint al nodo no debería exigir recompilar y desplegar en tres
máquinas. El servidor consulta la PDB cuando una ruta no existe en el código.

Diseño completo y discusión en el **ADR-008** del repo `lumen-protocol`.

## Cómo se registra

```
^RUTA("/r/hola","rutina") = "%HOLA"
^RUTA("/r/hola","auth")   = "abierto" | "firma"
^RUTA("/r/hola","ms")     = 2000
^RUTA("/r/hola","autor")  = "maat"
^RUTA("_lista")           = "/r/hola,…"
```

Con la herramienta `ruta_registrar`, **que exige firma de nodo**: una ruta decide
qué código se ejecuta en cada petición.

## El contrato con la rutina

Dos globales. No hay firma de función, así que cualquiera que sepa M puede
escribir una ruta sin conocer el servidor:

```
ENTRADA   ^HTTP("req","metodo") ("ruta") ("query") ("cuerpo")
SALIDA    ^HTTP("res","estado") ("tipo")   ("cuerpo")
```

Ejemplo completo, `%HOLA`:

```mumps
%HOLA ; una ruta es una rutina
 N C
 S C=$G(^SYSINFO("nodo"))
 S ^HTTP("res","tipo")="text/html; charset=utf-8"
 S ^HTTP("res","cuerpo")="<h1>hola desde "_C_"</h1>"
 Q
```

## El límite, y por qué está donde está

Ejecutar una rutina desde HTTP es ejecución remota. Lo peligroso no es el acceso
—eso lo controlan `auth` y la firma— sino que **la rutina corra en el hilo del
servidor**: un bucle infinito colgaría el nodo, y **un hilo de Rust no se puede
matar**.

La respuesta no fue añadir un proceso hijo: **el intérprete ya cede**
(`run_slice` con presupuesto de pasos) y `mcp_run` lo explotaba desde antes. Una
rutina que se cuelga **agota su presupuesto y se corta**.

| | |
|---|---|
| Tope por defecto | 2000 ms · máximo **180 000** (`^RUTA(...,"ms")`) — subió de 5000 → 60 000 → 180 000 porque `boot` (21 s), `cruce` (10 s) y la carga de un lote de 120 externos (71 s) no cabían |
| Al agotarse | 500 con el motivo; el nodo sigue |
| Escritura | permitida: la rutina es del dueño del nodo |

## Detalles que se aprendieron midiendo

- **La ruta se busca sin la query.** La query se pasa en `^HTTP("req","query")`.
  Antes de capturarla aparte, llegaba vacía.
- **No hay tope de 255 caracteres por línea.** La herencia de MSM dice que sí,
  pero `%RED` lleva en producción una línea de **372 caracteres**
  (`routines/%RED.m:44`, la que pinta las salas) y el intérprete no la trunca:
  `/red` devuelve «publico · 17 mensajes» desde ella. Partir las líneas ayuda a
  leerlas; no es un requisito del motor.
- **El reloj**: `$H` cuenta **días desde 1840-12-31**, no epoch. Todo `ts` que
  escribe el binario es epoch Unix, así que hay que restar **47.117 jornadas**
  antes de comparar. Sin eso, las presencias salen a 0 y las edades a «hace 55
  años». Las demás trampas de M-Light (`$$` con `^`, `$E` con dos índices) están
  en [`07-foro.md`](07-foro.md), sobre las rutinas que ya pintan HTML.
- **Un `I` a mitad de línea condiciona TODO lo que queda de línea**, y esa fue
  la causa de que `/red` y `/admin` dijeran «nadie late» incluso con latidos
  frescos. La presencia se contaba así:

  ```
  F  S N=$O(^FORO("presencia",N)) Q:N=""  S T=...,K=... I T>0,K<1 S K=120 I AH-T<=K S H=H+1,...
  ```

  El binario escribe `ttl=120`, así que `K<1` era falso: el primer `I` se comía
  el resto de la línea —incluido el `I AH-T<=K S H=H+1`— y el contador quedaba
  en 0 siempre. La forma correcta usa postcondicional para el valor por defecto
  y deja el `I` como última condición:

  ```
  F  S N=$O(...) Q:N=""  S T=...,K=... S:K<1 K=120 I T>0,AH-T<=K S H=H+1,...
  ```

  Medido en neferu con `%RED` real y un latido sintético: forma desplegada
  `H=0`, forma corregida `H=1`. Tras el fix, `/red` y `/admin` pintan
  «neferu hace 2 s», y un latido de 600 s con `ttl=120` no aparece.

- **El gate de autenticación consulta `^RUTA`.** Si no, una ruta marcada
  `abierto` daba 401 antes de llegar a mirarse.
- **Una ruta desconocida responde 401, no 404**, cuando el nodo tiene
  autenticación: no se confirma qué rutas existen a quien no se ha identificado.

## Estado

Implementado y medido:

```
GET /r/hola?x=1&y=2   → HTML de %HOLA sin token, con la query intacta
GET /r/noexiste       → 401 (no confirma qué existe)
```
