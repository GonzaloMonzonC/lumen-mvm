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
| Tope por defecto | 2000 ms · máximo 5000 (`^RUTA(...,"ms")`) |
| Al agotarse | 500 con el motivo; el nodo sigue |
| Escritura | permitida: la rutina es del dueño del nodo |

## Detalles que se aprendieron midiendo

- **La ruta se busca sin la query.** La query se pasa en `^HTTP("req","query")`.
  Antes de capturarla aparte, llegaba vacía.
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
