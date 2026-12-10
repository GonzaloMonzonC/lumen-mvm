# lumen-mvm y lumen-protocol

**Qué es cada uno y cómo se relacionan.**

---

> **La pregunta que este documento responde.** Al llegar aquí surge de inmediato:
> *«esto se parece mucho a `lumen-protocol` — ¿en qué se diferencian? ¿por qué dos
> repositorios?»*

---

## 1. La respuesta en una frase

> **`lumen-protocol` es la LIBRERÍA.** El motor M-Light, la PDB, el transporte,
> la identidad de flota. MIT, pública, sin binario que arrancar.
>
> **`lumen-mvm` es el PRODUCTO.** Un binario que envuelve ese motor y arranca en
> un aparato real: consola M, gateway OpenAI-compatible, servidor MCP, y una PDB
> propia al lado.

**No son versiones de lo mismo: son el mismo motor con dos propósitos.** El
protocolo define *cómo hablan* los agentes; este repo resuelve *cómo un ordenador
viejo se convierte en un nodo sin instalar nada*.

---

## 2. No es una opinión: es una dependencia de compilación

Este repo **consume** `lumen-protocol` como librería, por git:

```toml
[dependencies]
lumen-m-light = { git = "https://github.com/GonzaloMonzonC/lumen-protocol",
                  branch = "main", default-features = false,
                  features = ["sqlite", "minreq", "ssh", "zroutines", "spawn", "lmdb"] }
lumen-nodo    = { git = "https://github.com/GonzaloMonzonC/lumen-protocol", branch = "main" }
lumen-znet    = { git = "https://github.com/GonzaloMonzonC/lumen-protocol", branch = "main" }
```

Consecuencia práctica: `git clone` + `cargo build` **funciona sin nada más** —
cargo trae el protocolo solo. No hace falta clonar repos hermanos a mano ni
registrar crates.

Y esa dependencia va en un solo sentido: **el protocolo no sabe que este repo
existe.** Aquí se eligen las *features* que el nodo necesita (`lmdb`, `minreq`,
`ssh`, `spawn`) y todo lo que hay alrededor: la consola, el gateway, el MCP y el
despliegue. El protocolo aporta el motor; este repo, el binario.

---

## 3. Los dos, lado a lado

| | **lumen-protocol** | **lumen-mvm** |
|---|---|---|
| **Qué es** | la **librería** y la especificación | **un producto**: un binario que arranca |
| **Pregunta que responde** | *¿cómo hablan los agentes entre sí?* | *¿cómo hago que este PC viejo sea un nodo?* |
| **Alcance** | multi-lenguaje: C#, PHP, Python, Rust, TypeScript | un lenguaje: Rust, estático |
| **Entregable** | crates y MCP server para instalar en Hermes | un **binario** (7,4 MB x64 · 5,8 MB ARMv7, medido 9-dic-2026) |
| **Plataformas** | donde corra el lenguaje anfitrión | x64, ARMv7 soft-float, musl estático |
| **Expone** | protocolo, transporte, identidad | consola M, `/v1/chat/completions`, `/mcp` |
| **Licencia** | MIT | MIT *or* Apache-2.0 (dual) |

---

## 4. Qué usa este repo del protocolo

| Del protocolo | Para qué en el nodo |
|---|---|
| `lumen-m-light` | el motor M-Light: `$O`, `$D`, `$G`, arrays, `$DEVICE` |
| `lumen-m-light::host` | la PDB sobre LMDB o SQLite (mmap, sin precarga) |
| `lumen-flota` | anuncio firmado ed25519, identidad del nodo, capacidades |
| `lumen-nodo` | hechos firmados, cadena de hashes, `^FLOTA`, `mcp_run` |
| `lumen-znet` | transporte QUIC y réplica de hechos por referencia |

**Lo que este repo añade encima:** el CLI (`-p`, `-r`, `-e`, `--serve`, `--chat`,
`--cron`), el gateway compatible con OpenAI, el servidor MCP del nodo, el RAG
sobre `^RAG`, y el empaquetado para hardware concreto.

---

## 5. ¿Y si solo quiero el protocolo?

Entonces no necesitas este repo. Ve a
[`lumen-protocol`](https://github.com/GonzaloMonzonC/lumen-protocol) y usa los
crates directamente: tendrás el motor M-Light y la PDB **sin** el gateway ni el
servidor MCP del nodo, en tu propio proceso y con tu propio ciclo de vida.

Este repo existe porque **arrancar** un nodo —con su puerto, su PDB, su
descubrimiento y su servicio— es un trabajo distinto al de incrustar un motor.
