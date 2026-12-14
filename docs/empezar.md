# Empezar: de cero a un nodo que responde

Cinco minutos, sin configuración. Todo lo que hay aquí está ejecutado y medido
(10-dic-2026, x64 Windows y ARMv7 DSM).

## 1. Conseguir el binario

**La vía rápida: descargarlo.** No hay nada que instalar — es un ejecutable estático.

```bash
curl -L -o lumen-mvm \
  https://github.com/GonzaloMonzonC/lumen-mvm/releases/latest/download/lumen-mvm-x86_64-linux-musl
chmod +x lumen-mvm
```

**Si prefieres compilarlo** (necesitas Rust y git):

```bash
git clone https://github.com/GonzaloMonzonC/lumen-mvm
cd lumen-mvm
cargo build --release --bin lumen-mvm     # deja target/release/lumen-mvm
```

Deja un binario de ~7,4 MB (x64) o ~5,9 MB (ARMv7 musl). No necesita base de
datos, ni servicio, ni Python: si el binario arranca, el nodo existe.

> **Sin instalar nada:** el [cuaderno de Colab](../examples/colab/lumen_quickstart.ipynb)
> hace todo esto en el navegador, en cinco minutos.

## 2. Arrancar

```bash
./lumen-mvm -p nodo.db -r routines --serve --bind 127.0.0.1 --port 8142
```

- `-p nodo.db` — la base (SQLite o LMDB según la extensión; se crea si no existe).
- `-r routines` — dónde están las rutinas `.m`.
- `--bind 127.0.0.1` — **solo local**. Para exponerlo hace falta token: el
  binario **se niega** a escuchar en `0.0.0.0` sin autenticación.

Comprueba que está vivo:

```bash
curl -s http://127.0.0.1:8142/health
{"ok":true,"nodo":"mi-nodo","uptime_s":3,"clave_pub":"e7a3…","public_url":""}
```

`clave_pub` es la identidad del nodo. Es pública: sirve para que otro nodo
verifique quién responde detrás de una URL.

### Cómo se llama el nodo y dónde se guarda

El nombre del nodo **se guarda en la PDB**, en `^CONFIG`:

| clave | qué es |
|---|---|
| `^CONFIG("nombre_nodo")` | el nombre que tú le pones; es el que se ve en `/health` |
| `^CONFIG("nodo_id")` | identidad para el anuncio a la flota (si está, manda sobre el anterior) |

Orden de autoridad al mostrarse: `nombre_nodo` > `^SYS("NODO")` (la identidad
que la semilla trae de la máquina donde se creó) > hostname real. Para
anunciarse en la flota: `nodo_id` > `nombre_nodo` > hostname.

Importa porque **es lo que el nodo dice ser**: con ese nombre aparece en
`/health`, en `^FLOTA` y en el descubrimiento de la red. Sin `nombre_nodo`, un
nodo nuevo se llama como su máquina; para darle otro nombre:

```bash
./lumen-mvm -p nodo.db -e 'S ^CONFIG("nombre_nodo")="asus-lumen"'
```

## 3. Preguntarle algo

Hay **dos claves distintas** y conviene no confundirlas:

| Clave | Para qué | Dónde va |
|---|---|---|
| **del modelo** (DeepSeek, OpenRouter…) | que el nodo pueda llamar a un LLM | dentro del nodo, en `^CONFIG` |
| **del nodo** (LUMEN) | que **tú** puedas llamar al nodo | en la cabecera `Authorization` |

Primero la del modelo — se guarda en la base del nodo, nunca en el corpus:

```bash
./lumen-mvm -p nodo.db -e 'S ^CONFIG("llm_key_deepseek")="sk-…"'
```

Y un token para ti, el que pedirá el gateway:

```bash
./lumen-mvm -p nodo.db -e 'S ^CONFIG("llm_tokens")="yo:mi-token-secreto"'
```

Con `llm_tokens` configurado el nodo exige credencial en cada petición; sin él,
solo escucha en local. Ahora sí:

```bash
curl -s http://127.0.0.1:8142/v1/chat/completions \
  -H "Authorization: Bearer yo:mi-token-secreto" -H "Content-Type: application/json" \
  -d '{"model":"lumen-auto","messages":[{"role":"user","content":"¿qué rutinas hay?"}]}'
```

Es compatible con OpenAI: sirve cualquier cliente que hable `/v1/chat/completions`.

> **Sin clave de modelo también sirve.** La recuperación no necesita LLM:
> devuelve los trozos con su origen. Es la forma de comprobar que el nodo sabe
> algo antes de gastar en un modelo.
>
> ```bash
> ./lumen-mvm -p nodo.db -e 'S R=$DEVICE("rag:query","¿qué hace $DATA?",3,"",0) W R,!'
> ```

## 4. Darle conocimiento

Un nodo sin corpus contesta de memoria (y se lo inventa). Con corpus **cita**:

```bash
# indexa un repo entero como corpus
python tools/indexar_repo.py --repo . --incluir routines docs \
    --corpus corpus/nodo.m --manifiesto corpus/nodo.json

# lo carga en la base
./lumen-mvm -p nodo.db -r routines corpus/nodo.m

# comprueba
./lumen-mvm -p nodo.db -e 'W $DEVICE("rag:stats"),!'
docs=2046;chars=517547
```

Y pregunta:

```bash
./lumen-mvm -p nodo.db -e 'S R=$DEVICE("rag:query","qué devuelve $DATA",4,"",0) W R,!'
— [docs/pdb/espacios-de-nombres.md#9] (s=0.96) $DATA(^X) devuelve 10 si hay descendientes…
```

Si no hay nada que responda, el nodo dice **`NO_CONSTA`** en vez de improvisar.
Un nodo que cita es un nodo que se puede auditar.

## 5. Ver la base sin poder tocarla

```bash
./lumen-mvm -p nodo.db --ro -e 'W $DEVICE("pdb:censo"),!'
ns=RAG   claves=2046 prof=3 bytes=517547 nivel1=doc
ns=CONFIG claves=7   prof=1 bytes=78      nivel1=(sistema: solo agregados)
```

`--ro` lee todo y **no persiste nada**: las escrituras se quedan en memoria. Es
lo que usa el sandbox para probar código sin tocar la base del nodo.

## 6. Dos nodos que se hablan

En el nodo B:

```bash
./lumen-mvm -p b.db -r routines --serve --bind 127.0.0.1 --port 8143
```

En el nodo A, registra a B **verificando su clave** (la de B tiene que estar en
`^FLOTA` de A):

```m
S ^FLOTA("nodo-b","clave")="<clave_pub de B>"
S ^PEER("url")="http://127.0.0.1:8143"
D REGISTRA^%PEER
```

```
registrado nodo-b -> http://127.0.0.1:8143/mcp
```

Si la clave no coincide, **no se registra**. Una URL nueva no es un nodo nuevo.

## 7. Fuera de la LAN

Un nodo detrás de NAT no puede recibir conexiones, pero **sí puede salir**. Con
un túnel de Cloudflare (u otro) cada nodo queda en una URL HTTPS estable:

```bash
cloudflared tunnel --url http://127.0.0.1:8142
# → https://algo-al-azar.trycloudflare.com
```

Y entonces el registro es igual, con esa URL. Medido: asus en red móvil →
neferu por su URL pública, `830 ms`, clave verificada.

Para que esto sea un directorio y no una lista de URLs a mano está el **faro**:

```m
S ^CONFIG("faro_url")="https://faro.ejemplo"
S ^CONFIG("public_url")="https://yo.ejemplo"
D PUBLICAR^%FARO        ; me doy de alta
D SINCRONIZA^%FARO      ; leo la lista (cada par se verifica con %PEER)
```

## Lo que no hace falta

- **Nada que instalar** además del binario.
- **Ningún servicio central**: cada nodo lleva su base, sus rutinas y su clave.
- **Ningún ORM ni migraciones**: la PDB son globales jerárquicos.

## Si algo no arranca

| Lo que ves | Qué pasa |
|---|---|
| `RECHAZADO: --bind 0.0.0.0:8142 sin token` | el binario se niega a publicarse sin autenticación: configura `llm_tokens` o usa `127.0.0.1` |
| `Address already in use` | ya hay un nodo en ese puerto; cambia `--port` o para el anterior |
| `database is locked` | dos procesos escribiendo la misma base SQLite; para uno, o abre el segundo con `--ro` |
| Cambiaste una rutina y no se aplica | la rutina ya está en la base y **la base gana al directorio `-r`**: `K ^RUTINAS` y vuelve a arrancar |
| Responde con seguridad pero sin citar | el corpus no está llegando: mira `rag:index:stats` (¿`ausente`?), el `rag_scope` y el umbral del nodo |

Para cualquier otra cosa, [`operacion/diagnostico.md`](operacion/diagnostico.md) va por
síntoma, empezando por lo que hay que medir.

## Siguiente lectura

- [`manual-mvm.md`](manual-mvm.md) — el lenguaje: cada símbolo, qué hace y cómo se usa.
- [`como-funciona-todo.md`](como-funciona-todo.md) — el sistema completo.
- [`guia-repl-y-limitaciones.md`](guia-repl-y-limitaciones.md) — lo que el intérprete **no** hace.
- [`auto-mejora-self.md`](auto-mejora-self.md) — cómo se escribe código a sí mismo y qué puertas tiene.
