# Cuando el parser se come una rutina entera

**Síntoma:** el fichero se importa —está en `^RUTINAS`— pero **ninguna etiqueta
existe**. `D ALGO^%RUTINA` responde `unknown label ALGO in %RUTINA` aunque la
etiqueta esté escrita. **No hay mensaje de error de compilación**: la rutina
simplemente no está.

Pasó con `%FORO.m` (91 líneas) y costó varias sesiones darlo por «fallo raro».

## Cómo se aisló

`tools/aisla_parser.py` construye la rutina con las primeras N líneas más una
etiqueta **sonda** al final y comprueba si la sonda se registra. Bisección sobre N:

```
fichero: routines/%FORO.m · 91 líneas
el fichero COMPLETO ya rompe
rompe a partir de la línea 13:
 >>>   12:  S TX=$P(RES,CQ_"text"_CQ_":"_CQ,2)
       13:  I TX="" Q "{""error"":"""_$E(RES,1,120)_"""}"
```

De «no compila» a un número de línea, en segundos.

## La causa, hasta donde se pudo medir

Esa línea, **sola**, compila. El par 12+13, **solo**, compila. El fichero entero
sin esa línea, **compila**. Es por tanto una **interacción** con el resto del
fichero: secuencias de comillas dobles encadenadas (`\"\"\"`) dentro de una rutina
ya densa en comillas. No se ha llegado al mecanismo exacto del tokenizador; lo que
está medido es el disparador y el arreglo.

## El arreglo

Construir las cadenas con `$C(34)` en vez de comillas escapadas:

```mumps
 I TX="" S E="{"_CQ_"error"_CQ_":"_CQ_$E(RES,1,120)_CQ_"}" Q E
```

Con eso `%FORO.m` compila, y:

```
$$ESCAPA^%FORO("a""b")  →  a\"b
```

## Las reglas al escribir rutinas

| Regla | Por qué |
|---|---|
| Cadenas JSON con `$C(34)`, no con `""` | las secuencias `\"\"\"` pueden borrar el fichero entero |
| Sin bucles anidados con bloque de puntos | el parser deja de registrar las etiquetas siguientes |
| Sin `Q` dentro de un bloque `F … D` | corta el bucle que lo contiene |
| Comprobar con `aisla_parser.py` al añadir líneas con muchas comillas | el fallo no avisa: la rutina desaparece |

## Herramientas

| | |
|---|---|
| `tools/aisla_parser.py` | bisecciona un `.m` y señala la línea donde deja de registrarse la sonda |
| `tools/prueba_parser.py` | prueba construcciones sueltas contra el parser y dice cuáles pasan |

Ambas son de usar antes de dar por hecho que «el intérprete no soporta» algo:
casi siempre es una línea concreta.
