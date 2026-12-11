# Los cuatro fallos del intérprete que hay que conocer

Cuatro comportamientos de M-Light, medidos con sondas reproducibles. Tres de
ellos **no son MUMPS estándar** y no dan error: dan un resultado vacío o una
rutina que desaparece, y eso cuesta horas. El primero es el caso contrario —
ya **es** MUMPS estándar desde el 11-dic-2026, y se documenta aquí precisamente
porque el error que sustituyó costó sesiones.

---

## 1. El subíndice es el NOMBRE del nodo, no un valor con tipo

**Esto cambió el 11-dic-2026** (commit `c2213a4`, «pdb: el subindice es el
NOMBRE del nodo, no un valor con tipo — X11.1 §3.1»). Antes de ese día, `^X(14)`
y `^X("14")` eran **dos nodos distintos** y `$O` los listaba duplicados. Ya no.

Se deja escrito el error a propósito: costó horas, y explica por qué el binario
reescribe la base al arrancar.

Hoy el texto numérico **se pliega a número al entrar**, así que el tipo no decide
a dónde apunta. Medido con `D ^%CANON` sobre el binario actual
(`LUMEN M-Light 3.0.0-rust · lumen-mvm 0.3.1`):

| Sonda | Resultado |
|---|---|
| `S ^T(1)="num"` y luego `S ^T("1")="str"` | `$D(^T(1))=1`, `$D(^T("1"))=1`, valor `str` → **un solo nodo, gana el último** |
| `S ^T("014")="cero"` | `$D(^T(14))=1` → los ceros a la izquierda pliegan |
| `S ^T("+14")="mas"` | `$G(^T(14))` = `mas` |
| `S ^T("1.0")="uno"` | `$G(^T(1))` = `uno` |
| `$O` sobre `2, 10, "1", "014", "alfa", "-3"` | `-3 1 2 10 14 alfa` → orden numérico, **sin duplicados** |
| `"1,5"`, `"14a"`, `"1e"`, `"2026-12-10"` | se quedan texto; `^N(14)` y `^N(1)` dan `0` → no colisionan |
| `S ^N("15")="quince"` | `$D(^N(15))=1` → `"15"` sí pliega a `15` |

La causa está en `value.rs` y no en un parche: `canonizado()` («la forma que se
guarda y se ordena: texto numérico → `Number`»), y `Eq`/`Hash` por **nombre
canónico**, para que `Number(14)` y `String("14")` caigan en la misma cubeta.

**Consecuencia práctica:** sigue siendo buena costumbre escribir `""_N` cuando
el subíndice es un id, pero ya **no es obligatorio para evitar duplicados** —
lo que evita es que un id con forma rara se te cuele como número donde no
quieres.

**Lo que sí sigue mordiendo:** una base escrita por un binario anterior a
`c2213a4` puede tener los dos nodos duplicados. Por eso el arranque migra
(medido en producción: **40.635 nodos migrados, 98 colapsados**). Y por eso,
antes de estrenar binario sobre una base viva, se copia la base.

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
| Subíndices con forma de número: se pliegan al entrar (`^X(14)` ≡ `^X("14")`) | no hay duplicados desde `c2213a4`, pero una base vieja puede tenerlos: el arranque migra |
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
