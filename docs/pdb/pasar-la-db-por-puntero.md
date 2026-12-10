# Pasar la PDB por puntero al sandbox

Medido el 9-dic-2026 al intentar probar un candidato de `%SELF` sin instalarlo:
el hijo que lanza `$DEVICE("spawn:run")` abre **la misma** LMDB que el padre y
falla con:

```
! kill ns: database is locked
```

No es que LMDB no admita dos procesos —admite muchos— sino que el padre tiene
una **transacción de escritura abierta** mientras ejecuta `%SELF`, y dos
escritores sobre la misma base se bloquean. El sandbox necesita, por tanto, un
**puntero a una base propia**, no un préstamo de la del padre.

---

## Por qué no basta un «espacio de nombres»

En MUMPS/M-Light un global no es un *namespace* aislado: si la rutina del
candidato hace `K ^CONFIG`, se lleva la configuración del nodo. La única
frontera que el intérprete no puede saltar es **otra base, en otro proceso**.
De ahí que el sandbox tenga que recibir una base, y de ahí la petición de
pasarla por puntero.

## Tres formas, con su coste

| Opción | Cómo | Coste medido / estimado | Sirve para |
|---|---|---|---|
| **A. Solo lectura + base de trabajo** | El hijo abre la base del padre en `MDB_RDONLY` y escribe `^TST` en una base aparte (`-p scratch.db`) | Un `open` extra; el mapa de 1 GB no se copia | Rutinas que **leen** del nodo (lo normal) |
| **B. Semilla por puntero** | El hijo crea su base y **importa** los espacios que necesita desde la del padre: `--seed <pdb> --solo RAG,CONFIG` | 342 KB de corpus = ~1 s; una base de 76 MB = minutos | Rutinas que leen mucho y escriben poco |
| **C. Volcado y recarga** | Se vuelca a `.m` con el `carga.m` y se recarga en el hijo | Reutiliza lo que ya existe, pero hay que tener el `carga.m` de cada base | Corpus reconstruibles (los expertos) |

**Recomendación: A, con B como respaldo.** A cubre el 90 % de los casos —un
candidato que consulta `^RAG` o `^CONFIG`— y no copia nada. B entra cuando el
candidato necesita leer volúmenes grandes y escribir de verdad.

## Lo que hay que añadir al motor

1. `-p <ruta>` ya existe: el binario **sí** acepta la base por puntero. Lo que
   falta es decirle **cómo** abrirla:
   ```
   lumen-mvm -p /ruta/datos.db --ro        # lector: MDB_RDONLY, sin txn de escritura
   lumen-mvm -p /ruta/scratch.db --seed /ruta/datos.db --solo RAG,CONFIG
   ```
2. `spawn:run` debe aceptar esos dos punteros y pasarlos al hijo:
   ```m
   S so=$DEVICE("spawn:run",chk,timeout,"/ruta/datos.db","ro","/ruta/scratch.db")
   ```
3. Y `%SELF` **cierra su transacción** antes de lanzar el hijo. Hoy ejecuta con
   la escritura abierta: aunque el hijo abriera en solo lectura, es más limpio
   no tenerla.

## Lo que esto arregla de una vez

- El candidato se prueba **sin instalarse** (era el objetivo del `X` de hoy:
  `X` del código copiado a un global, en el hijo, sin `zroutines:save`).
- Un fallo **no deja código malo dentro**: hoy se guarda antes de probar.
- El testigo sigue viniendo de fuera (`examples/expertos/casos/`), nunca del
  modelo que escribe el código.

## Estado

- ✅ `%SELF` ya **no genera ni instala** sin testigo externo (`sin_testigo`).
- ✅ **`--ro` implementado** en los dos backends. Medido: lee todo, las escrituras
  se quedan en memoria y **no se persisten**; desaparece el bloqueo entre el padre
  y el hijo, porque el hijo no escribe en el fichero.
- ✅ `spawn:run` acepta un tercer argumento `"ro"` para lanzar el hijo en ese modo.
- ⏳ Queda el importador de semilla (`--seed <pdb> --solo RAG,CONFIG`) para el caso
  en que el hijo necesite mucho más que leer: hoy `--ro` cubre el caso normal.
