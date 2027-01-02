# Indexar tu corpus: de tus repositorios a un oráculo que cita

Un nodo LUMEN no es otro agente que escribe código: es una capa de conocimiento
que se pone debajo de tu agente. Le das tus repositorios y, a partir de ahí, cada
respuesta llega con el fichero y el trozo exacto delante de la afirmación.

Esta página explica cómo se construye ese corpus, qué decisiones hacen que sirva
o no sirva, cómo volver a lanzarlo cuando el código cambia y cómo se usa desde un
agente que ya tengas. Al final, un caso de uso completo.

## Dos cosas distintas que se confunden

Claude Code, Cursor o Copilot son **herramientas finales**: leen tu repo, editan
ficheros y ejecutan órdenes. Un nodo LUMEN no compite con eso; es la capa que
ninguna de ellas te da: **tu conocimiento, con cita, servido por una API**.

| | Llamar al modelo directamente | Nodo con tu corpus |
|---|---|---|
| Qué sabe | lo que vio al entrenar | lo que tú has indexado |
| Qué cita | nada | fichero y trozo, comprobables |
| Si no lo sabe | improvisa con seguridad | responde `NO_CONSTA` |
| Auditoría | no hay | se abre el fichero original |
| Coste | el prompt que mandes | el corpus inyectado: la verdad son tokens |

Los dos se componen. Tu agente sigue siendo tu agente —el que edita, el que
ejecuta—; lo que cambia es de dónde saca lo que sabe. Cualquier cliente que
acepte una `base_url` compatible con OpenAI puede apuntar al nodo.

## La cadena completa

```
tus repos  →  indexar_repo.py  →  corpus .m  →  lumen-mvm  →  /v1/chat/completions
              trocea y cita      texto plano    se carga      tu agente, un curl, un script
```

## 1. Indexar

```bash
python tools/indexar_repo.py --repo ~/mi-repo \
    --corpus corpus/mi-repo.m --manifiesto corpus/mi-repo.json
```

Salen dos ficheros: el **corpus** (el texto que come el nodo) y el **manifiesto**
(qué entró, qué se saltó y por qué, más una huella del árbol indexado).

Así se ve indexar **este mismo repositorio** (medido, 11-dic-2026):

```
codigo   193 ficheros ·   4091 trozos ·   923399 chars
datos     10 ficheros ·     10 trozos ·     1468 chars
prosa     41 ficheros ·   1293 trozos ·   318396 chars
web       26 ficheros ·    785 trozos ·   171692 chars
total    270 ficheros ·   6179 trozos ·  1414955 chars · huella 5c25a0f8a2fca447
boilerplate descartado: 710 trozos (repetidos en >3 ficheros)
saltados: 1 (ver manifiesto)
```

Un repo de 18 MB —de los que 1,9 son de `.git`— deja un corpus de 1,4 MB de
texto útil. Lo que se descarta son dependencias, artefactos y texto repetido, no
contenido.

### Recortar el alcance

| Opción | Para qué |
|---|---|
| `--incluir dist doc` | indexar solo esas subrutas del repo |
| `--excluir legacy` | dejar fuera lo que contenga ese texto en la ruta |
| `--solo nutrinen` | indexar solo ficheros cuya ruta contenga ese texto |
| `--perfiles prosa codigo` | qué tipos entran (por defecto: todos) |
| `--repite-max 0` | no descartar texto repetido (por defecto, más de 3 ficheros) |

## 2. Qué entra y qué no

| Perfil | Extensiones | Trozo objetivo |
|---|---|---|
| `codigo` | `.rs .ts .js .tsx .jsx .py .m .astro .sql .sh .bat .toml .yaml .yml` | ~150 caracteres |
| `prosa` | `.md .mdx .txt .rst` | ~345 caracteres |
| `web` | `.html .htm` | ~400 caracteres |
| `datos` | `.json .csv .jsonl` | ~300 caracteres |

**Nunca entran**: dependencias y artefactos (`.git`, `node_modules`, `target`,
`build`, `__pycache__`, `.venv`…), binarios (imágenes, PDF, comprimidos, audio,
`.exe`, `.so`, `.wasm`…), ficheros de más de 2 MB, minificados (un bundle de una
sola línea enorme) y **nombres que huelen a secreto** (`.env`, `.pem`, `.key`,
`secret`, `credential`, `id_rsa`).

Esa última regla es una **red de seguridad, no una garantía**: se mira el nombre,
no el contenido. Un token pegado dentro de un `.md` entra sin protestar. No
indexes un repositorio que tenga secretos dentro.

## 3. Cómo se trocea, y por qué importa

El trozo es la unidad de recuperación: si el trozo no se sostiene solo, la
recuperación falla aunque el corpus sea perfecto. Seis decisiones, cada una con
su motivo medido:

1. **Por tipo, no por tamaño.** El código se parte a ~150 caracteres y la prosa a
   ~345. Un trozo de código de 150 se entiende; una ficha de producto partida en
   tres, no.
2. **El título de la sección va dentro del trozo.** Sin él, un trozo que dice
   «devuelve 10 si hay descendientes» no se encuentra: le falta de qué habla.
3. **El código se corta por líneas completas**, nunca a mitad de una, y arrastra
   la última función vista como pista de contexto.
4. **El texto repetido no es conocimiento.** Lo que aparece en más de tres
   ficheros (menús, avisos de cookies, «relacionados») se descarta: gana por
   frecuencia y tapa lo que importa.
5. **Nada de trozos que el motor no cargue.** El nodo no carga textos de más de
   ~520 caracteres —y falla en silencio—, así que el cortador se queda por
   debajo (460–480) en vez de confiar en que no pase.
6. **Determinista.** El mismo repo produce el mismo corpus, byte a byte: si algo
   cambia, el diff del corpus lo enseña. Sin eso no se puede revisar ni comparar.

Cada trozo se guarda con su **ruta y un número único**, y la ruta es lo que se
cita en la respuesta. Un experto sin cita no es auditable; es alguien que habla
con seguridad.

## 4. Cargar en el nodo

```bash
./lumen-mvm -p nodo.db -r routines corpus/mi-repo.m

# comprobar que ha entrado
./lumen-mvm -p nodo.db -e 'W $DEVICE("rag:stats"),!'
docs=6179;chars=1414955
```

Sin llave ni modelo: la recuperación funciona sola y devuelve los trozos con su
origen. Es la forma de comprobar que el nodo **sabe** algo antes de gastar en un
modelo.

> **Se carga por identificador.** Reindexar actualiza y añade, pero no borra lo
> que ya no está. Si borras ficheros del repo, reconstruye la base (o vacía el
> índice) en vez de confiar en que el diff lo arregle.

### Construir el índice (y comprobar que está)

Cargar el corpus **no construye el índice**. Se puede consultar sin él, pero cada
pregunta recorre los trozos uno a uno. Medido en un corpus de 31.971 trozos:
**1.548 ms por consulta sin índice frente a 5,5 ms con él** — y la respuesta es la
misma, con paridad comprobada, así que la única forma de enterarse es el reloj o
preguntar por el estado.

Re-medido en L13 (NVMe) el 2-ene-2027, corpus de 20.010 trozos, mediana de 3 pasadas:
**145,5 ms sin índice frente a 2,4 ms con él (61×)**; el índice se construyó en
**806,9 ms**. El corpus es menor que el de arriba, así que el ratio no se compara
directo: por trozo, el motor actual va ~2× más rápido.

```bash
# construir (11,8 s para 31.971 trozos en el Asus)
./lumen-mvm -p nodo.db -e 'W $DEVICE("rag:index:build","RAG"),!'

# comprobar
./lumen-mvm -p nodo.db -e 'W $DEVICE("rag:index:stats"),!'
state=ready;ns=RAG;n_index=31971;n_reales=31971;deriva=0;…;built_unix=…
```

Lo que hay que ver es `state=ready` **y** `deriva=0`. Si `state` sale `ausente`, el
nodo va por scan; si `deriva` no es 0, el índice no cuadra con el corpus.

⚠️ `$DEVICE("rag:stats")` **no sirve para esto**: sólo devuelve `docs=N;chars=M`.
Se necesitan los dos. Y si el nodo se reinició con otra base, el índice de la
anterior no viaja con el fichero del corpus: hay que reconstruirlo.

El doctor del nodo lo comprueba todo de una vez: `D ^%DOCTOR`
(ver `docs/operacion/diagnostico.md`).

## 5. Servir y usar

```bash
# un token para ti: el gateway lo pedirá en cada petición
./lumen-mvm -p nodo.db -e 'S ^CONFIG("llm_tokens")="yo:mi-token-secreto"'

# y el nodo hablando el dialecto de OpenAI
./lumen-mvm -p nodo.db -r routines --serve --bind 127.0.0.1 --port 8142
```

```python
from openai import OpenAI

nodo = OpenAI(base_url="http://127.0.0.1:8142/v1", api_key="yo:mi-token-secreto")
r = nodo.chat.completions.create(model="lumen-auto", messages=[
    {"role": "user", "content": "¿dónde se valida la clave antes de leer el cuerpo?"}])
print(r.choices[0].message.content)
```

En un agente que ya tengas, el cambio es ese: `base_url` y `api_key`. Nada más.
Lo que antes era una respuesta segura de sí misma pasa a ser una respuesta con
la ruta del fichero delante.

## 6. Cómo saber si sirve: el banco de preguntas

Con impresiones no se mide un corpus. Hacen falta dos listas:

- **preguntas dentro**: 20–30 cuya respuesta está en el corpus, con el documento
  donde debería encontrarse;
- **preguntas de control**: cuya respuesta **no** está, para medir si el nodo se
  abstiene en vez de inventar.

Y se mide acierto por posición (`@1`, `@3`, `@5`) y cuántas de control contesta.
Si subes el acierto y también subes las respuestas a las de control, no has
mejorado nada: has cambiado un problema por otro.

La abstención es la mitad del resultado. Un nodo que acierta 90 de 100 pero
contesta las 10 que no sabe es peor que uno que acierta 80 y calla las otras 20.

## 7. Volver a lanzarlo

El corpus no se genera a mano: se regenera. Mismo comando, mismo resultado.

```bash
for repo in lumen-mvm lumen-protocol ProjectOS; do
  python tools/indexar_repo.py --repo ~/Documents/GitHub/$repo \
      --corpus corpus/$repo.m --manifiesto corpus/$repo.json
done

for f in corpus/*.m; do
  ./lumen-mvm -p nodo.db -r routines "$f"
done
```

El manifiesto guarda la **huella** del árbol indexado: si no ha cambiado, el
corpus es el mismo y no hace falta recargar. Ojo al matiz: la huella combina
rutas y tamaños, así que detecta altas, bajas y cambios de longitud; una
edición que deje el fichero del mismo tamaño no la mueve. Cuando hay duda, se
compara el corpus, que sí es determinista.

Cambiar el troceado también es reindexar: se vuelve a lanzar con el cortador
nuevo y se recarga. Por eso conviene poder repetirlo sin pensar.

## 8. Caso de uso: tu agente, con memoria de tus repos

Tienes tres repositorios y un agente. Hasta ahora, o le pegabas ficheros en el
chat, o le dejabas buscar con `grep` y esperar. Ahora:

```bash
for repo in api web infra; do
  python tools/indexar_repo.py --repo ~/$repo \
      --corpus corpus/$repo.m --manifiesto corpus/$repo.json
done
./lumen-mvm -p nodo.db -r routines corpus/api.m corpus/web.m corpus/infra.m
```

y el agente apunta al nodo. Preguntas que antes costaban veinte minutos de
búsqueda —«¿dónde se valida la clave antes de parsear el cuerpo?», «¿qué tabla
guarda los cupones?», «¿por qué el cron lee 327 GB?»— vuelven con la ruta del
fichero y el trozo. Si la respuesta no está en ninguno de los tres, el nodo lo
dice en vez de rellenar el hueco.

Si quieres acotar por proyecto sin levantar tres nodos, se filtra por prefijo de
ruta con `rag_scope` (ver [memoria y corpus](servidor-llm/04-memoria-rag.md)).

## 9. El nodo también ejecuta lo tuyo

Aquí está la diferencia con una herramienta agente final: el nodo no solo busca,
también **corre programas pequeños que escribes tú** y los publica como
endpoints. Es la parte de «asistente» que un chatbot no tiene: lo mismo que te
responde sobre tus repos te lleva la cuenta de tus horas de sueño o te resume los
temas de las reuniones.

Ejemplo verificado en un nodo real (11-dic-2026): apuntar las horas dormidas y
pedir la media.

```m
SUENO ; apunta las horas dormidas y devuelve la media ($1 = id de la peticion)
 N hoy,horas,q,i,n,suma,dia
 S hoy=$P($H,",",1)
 S q=$G(^HTTP($1,"req","query"))
 S horas=0,i=$F(q,"horas=")
 I i>0 S horas=+$P($E(q,i,999),"&",1)
 I horas>0 S ^SUENO(hoy)=horas,^HTTP($1,"res","cuerpo")="apuntado "_hoy_": "_horas_" h" Q
 S n=0,suma=0,dia=""
 F  S dia=$O(^SUENO(dia)) Q:dia=""  S n=n+1,suma=suma+^SUENO(dia)
 I n=0 S ^HTTP($1,"res","cuerpo")="todavia no hay nada apuntado" Q
 S ^HTTP($1,"res","cuerpo")="media de "_n_" dia(s): "_$J(suma/n,0,1)_" h"
 Q
```

Se guarda la rutina, se le da una ruta y ya es un endpoint:

```m
S ^RUTA("/sueno","rutina")="SUENO"
```

```
$ curl "http://127.0.0.1:8142/sueno?horas=7.5"
apuntado 67915: 7.5 h

$ curl "http://127.0.0.1:8142/sueno"
media de 1 dia(s): 6.0 h
```

`$HOROLOG` da el día como número, así que hay **una entrada por día y la última
gana**: en el ejemplo, los dos apuntes cayeron el mismo día y la media es de uno.
Un programa de verdad separaría por día y llevaría la media de la semana; y con
el [cron del nodo](cron-interno.md) puede mandártela cada domingo sin que nadie
lo arranque.

Ese es el punto: el corpus y tus programas viven en la misma base. El nodo que
sabe de tu código también sabe cuántas horas duermes.

## 10. Lo que no hace

- **No edita tu código ni ejecuta órdenes por ti**: eso es trabajo de tu agente.
- **No indexa PDF, imágenes ni audio**: solo texto de los formatos de la tabla.
- **No lee el historial de git**: indexa el árbol de trabajo tal como está.
- **No adivina**: cuando el corpus no responde, dice `NO_CONSTA`.
- **No es un backup**: si borras el repo, el corpus se queda congelado en el
  tiempo, no te devuelve los ficheros.

## Siguiente lectura

- [Memoria y corpus](servidor-llm/04-memoria-rag.md) — los dos umbrales y el filtro por prefijo.
- [La API del nodo](servidor-llm/02-api.md) — los nueve endpoints, con respuestas reales.
- [Claves y roles](servidor-llm/03-claves.md) — si vas a dar acceso a más gente.
- [Rutas dinámicas](servidor-llm/08-rutas-dinamicas.md) — un endpoint es una fila.
- [Trabajos periódicos](cron-interno.md) — lo que el nodo hace solo.
