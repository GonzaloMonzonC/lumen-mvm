# Los cuatro fallos del intérprete que hay que conocer

Cuatro comportamientos de M-Light que **no son MUMPS estándar**, medidos con
sondas reproducibles. Los tres primeros no dan error: dan un resultado vacío o
una rutina que desaparece, y eso cuesta horas.

---

## 1. `^X(14)` y `^X("14")` son DOS nodos distintos

El más grave. En MUMPS los subíndices son cadenas y `^X(14)` escribe en el nodo
`"14"`. En M-Light, un subíndice **numérico** y su forma en **texto** son
almacenamientos separados.

```
S ^ZZ(1)="NUM"  S ^ZZ("1")="STR"
$G(^ZZ(1))    → NUM
$G(^ZZ("1"))  → STR
$O(^ZZ(K))    → [1]=NUM  [1]=STR     ← dos nodos con la MISMA etiqueta
```

Una global puede contener **nodos duplicados**. Los bucles de `$ORDER` los
listan dos veces y la mitad de las lecturas devuelven vacío.

**Cuándo muerde:** siempre que una capa escribe con cadena (el servidor Rust, que
serializa `"14"`) y la capa M lee con una expresión numérica
(`$G(^FORO("msg",+$G(^FORO("seq")),...))`).

**Arreglo:** forzar texto en el subíndice.

```mumps
 S MID=""_MSG          ; prefijo de cadena → subíndice de texto
 ... $G(^FORO("msg",MID,"autor"))
```

`$E(N_"",1,50)` también sirve. **`N_""` NO sirve**: el sufijo no cambia el tipo.

---

## 2. Una variable sin definir es un ERROR, no una cadena vacía

```
I N,EST="" S EST=$G(...)      →  ! undefined variable: EST
```

En MUMPS `EST` nacería como `""`. Aquí aborta la línea. Cualquier `I X` sobre una
variable que puede no existir hay que inicializarla antes:

```mumps
 S QUIEN="",SALA="",TEX=""
```

---

## 3. Una línea de más de ~255 caracteres se corta sin avisar

El límite clásico de M. Una línea de ~600 caracteres se trunca y el síntoma es
«no pinta nada»: el resto de la línea nunca se ejecuta, sin error.

**Arreglo:** partir en varias sentencias cortas. Medir la longitud al generar la
rutina es más rápido que depurar.

---

## 4. `^RUTINAS` manda, y no se sobrescribe sola

El binario carga los `.m` del directorio **y después** las rutinas de
`^RUTINAS(...)`, que **pisan** a las del fichero. Consecuencias:

- Editas el `.m`, ejecutas, y corre la versión vieja de la PDB. Sin aviso.
- `--recargar-rutinas` vuelca lo que hay **en memoria** — que ya es la versión de
  la PDB — así que reescribe la vieja en lugar de sustituirla.

**Procedimiento correcto tras editar un `.m` que vive en la PDB:**

```
./lumen-mvm -p BASE.db -e 'K ^RUTINAS("%RUTINA")'     ; borrar la copia vieja
reiniciar el nodo                                     ; carga el fichero
```

Comprobación de que el cambio llegó de verdad:

```
./lumen-mvm -p BASE.db -e 'W $L($G(^RUTINAS("%RUTINA")))'
```

Cero significa que no hay copia en la PDB y corre la del fichero.

---

## El fallo del parser con comillas encadenadas

**Síntoma:** el fichero se importa —está en `^RUTINAS`— pero **ninguna etiqueta
existe**. `D ALGO^%RUTINA` responde `unknown label ALGO in %RUTINA` aunque la
etiqueta esté escrita. **No hay mensaje de error de compilación**: la rutina
simplemente no está.

Pasó con `%FORO.m` (91 líneas) y costó varias sesiones darlo por «fallo raro».

### Cómo se aisló

`tools/aisla_parser.py` construye la rutina con las primeras N líneas más una
etiqueta **sonda** al final y comprueba si la sonda se registra. Bisección sobre N:

```
fichero: routines/%FORO.m · 91 líneas
el fichero COMPLETO ya rompe
rompe a partir de la línea 13:
 >>>   12:  S TX=$P(RES,CQ_"text"_CQ_":"_CQ,2)
       13:  I TX="" Q "{""error"":"""_$E(RES,1,120)_"""}"
```

### La causa, hasta donde se pudo medir

Esa línea, **sola**, compila. El par 12+13, **solo**, compila. El fichero entero
sin esa línea, **compila**. Es por tanto una **interacción** con el resto del
fichero: secuencias de comillas dobles encadenadas (`""`) dentro de una rutina
ya densa en comillas. No se ha llegado al mecanismo exacto del tokenizador; lo que
está medido es el disparador y el arreglo.

### El arreglo

Construir las cadenas con `$C(34)` en vez de comillas escapadas:

```mumps
 I TX="" S E="{"_CQ_"error"_CQ_":"_CQ_$E(RES,1,120)_CQ_"}" Q E
```

Con eso `%FORO.m` compila, y:

```
$$ESCAPA^%FORO("a""b")  →  a\"b
```

---

## Las reglas al escribir rutinas

| Regla | Por qué |
|---|---|
| Subíndices siempre como texto (`""_N`) | `^X(14)` y `^X("14")` son nodos distintos y `$O` los duplica |
| Inicializar las variables antes de leerlas | una variable indefinida aborta la línea |
| Sentencias cortas (< 255 caracteres) | el corte es silencioso: la línea deja de ejecutarse |
| Cadenas JSON con `$C(34)`, no con `""` | las secuencias de comillas encadenadas pueden borrar la rutina entera |
| Sin bucles anidados con bloque de puntos | el parser deja de registrar las etiquetas siguientes |
| Sin `Q` dentro de un bloque `F … D` | corta el bucle que lo contiene |
| Tras editar un `.m` que está en `^RUTINAS`: **borrar la entrada** y reiniciar | la PDB pisa al fichero y `--recargar-rutinas` reescribe la versión vieja |
| Comprobar con `aisla_parser.py` al añadir líneas con muchas comillas | el fallo no avisa: la rutina desaparece |

## Herramientas

| | |
|---|---|
| `tools/aisla_parser.py` | bisecciona un `.m` y señala la línea donde deja de registrarse la sonda |
| `tools/prueba_parser.py` | prueba construcciones sueltas contra el parser y dice cuáles pasan |

Ambas son de usar antes de dar por hecho que «el intérprete no soporta» algo:
casi siempre es una línea concreta.
