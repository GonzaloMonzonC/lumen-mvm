# LUMEN

**A cognitive node in a single binary.** Database, M interpreter, knowledge
retrieval and an OpenAI-compatible server, in one piece you can deploy anywhere:
a container, a device, an old machine in a workshop, or the edge of a network.

[Español](README_ES.md)

## In one command

```bash
# download the static binary (no dependencies)
curl -L -o lumen-mvm \
  https://github.com/GonzaloMonzonC/lumen-mvm/releases/latest/download/lumen-mvm-x86_64-linux-musl
chmod +x lumen-mvm

# start a node
./lumen-mvm -p nodo.db -r routines --serve --bind 127.0.0.1 --port 8142

# check it answers and who it is
curl -s http://127.0.0.1:8142/health
```

For ARMv7 (NAS, Raspberry Pi): `.../lumen-mvm-armv7-linux-musleabi`.

> **If you build for ARM yourself, beware of the stale artifact.** With a
> `target` directory shared between builds, cargo can consider the build good
> and hand back the previous binary: the deploy "works" and the node keeps
> running the old code. Check it in the binary itself before copying:
>
> ```bash
> grep -c foro_borrar lumen-mvm    # 0 = it does not carry the change
> ```
>
> If it prints 0, force the rebuild by deleting the crate fingerprints:
> `rm -rf target/<target>/release/.fingerprint/lumen-mvm-*`.

> **Without installing anything:** the [Colab notebook](https://colab.research.google.com/github/GonzaloMonzonC/lumen-mvm/blob/main/examples/colab/lumen_quickstart.ipynb)
> walks through all of this in the browser — a node, knowledge, citations and
> two nodes talking — in five minutes and with no API key.

```bash
lumen-mvm -p nodo.db -r routines/ --serve --bind 127.0.0.1:8142
curl http://127.0.0.1:8142/v1/chat/completions -d '{"model":"lumen","messages":[...]}'
```

A node is **one row**: its database, its routines, its key. There is no central
server to configure and no schema to migrate. Adding a node is copying a binary
and a directory; removing it is deleting them.

---

## Why this way

Two constraints, and everything else follows from them:

**Keep it simple.** Every piece that does not exist is a piece that cannot fail,
needs no configuration and never has to be upgraded. That is why the retrieval
engine is BM25 and not a vector database: measured on the same benchmark, BM25
got 183 out of 200 right versus 165 for embeddings — and it needs neither an
extra service nor a model to load. That is why persistence is a hierarchical PDB
and not an ORM. That is why the inter-node protocol is five header bytes and not
a *framework*.

**Make it scale.** Not "scale" as in growing on one machine, but as
**multiplying nodes without multiplying configuration**. A node does not know how
many there are: it asks, receives signed capabilities and decides. If tomorrow
there are a thousand, the operation is the same as with three.

That is all. If a decision gets closer to neither, it is not made.

## How it works

```
                    ┌─────────────────────────────────────────┐
   HTTP /v1/...     │  OpenAI-compatible gateway              │
   MCP   /mcp       │  keys, aliases, budgets                 │
                    ├─────────────────────────────────────────┤
                    │  cognitive core                         │
                    │   · MVM: M interpreter (M-Light)        │
                    │   · PDB: hierarchical globals           │
                    │   · RAG: BM25 retrieval with citations  │
                    │   · devices: llm, http, mcp, ddp, spawn │
                    ├─────────────────────────────────────────┤
                    │  M routines  ·  corpus  ·  ed25519 key  │
                    └─────────────────────────────────────────┘
```

- **MVM** runs M: it is the node's language, not an add-on. Routines are
  inspectable, versionable code, not black boxes.
- **PDB** stores hierarchical globals (`^RAG("doc",id,"texto")`), with MUMPS
  semantics: `$O` to walk, `$D` to check existence, `$G` to read with a default.
- **RAG** returns fragments **with their identifier** (`[routines/%ARB.m#1]`),
  and the model is explicitly instructed to say `NO_CONSTA` if the context does
  not answer. A node that cites is a node that can be audited.
- **Devices** are the capabilities: `llm:call`, `rag:query`, `mcp:call`,
  `pdb:censo`, `spawn:run`, `ddp:pull`… Everything the node can do goes through
  them, and that is why everything can be measured and restricted in one place.

## Where it runs

The target is **large, heterogeneous networks**: containers in a cluster,
devices in the field, nodes at the edge, machines you do not control.

Old hardware is not the destination: it is the **test bench**. A DS216se from
2014 —ARMv7, 800 MHz, 256 MB— is the cheapest way to find out if something fits.
If a whole node works there, a 64 MB container has room to spare. That is the
criterion: not "it works on my laptop", but "it works where it shouldn't".

To get it onto that hardware there is a kit in [`deploy/`](deploy/): service
starters for **Entware/init.d, OpenWrt (procd) and Termux**, and the two READMEs
of the historical package —mandatory soft-float, `e_flags` before deploying,
LMDB not portable between 32 and 64 bits— with a header saying what is still
true and what is not.

## The network

A node needs no central directory: it announces its capabilities **signed**
with its key, and the others verify the signature with the keys they hold in
`^FLOTA`. Trust is not configured with API keys: it is established between
nodes.

```
node A  ──signed capabilities──▶  node B
        ◀── signed mcp:run ──────        (MCP* routines, seq against replay)
```

**Beyond the LAN.** A node behind NAT cannot receive connections, but it can
make them: it declares its **public URL** (an outbound tunnel) and the others
register it after verifying its key. NAT is not punched through — the problem is
avoided. Measured: a node on a mobile network registered another by its public
URL in **830 ms**.

```
node A (4G) ──outbound──▶ public endpoint ──HTTPS──▶ node B
                                              ↑
                                    /health says clave_pub
```

To avoid pasting URLs by hand there is a **lighthouse**: a directory where nodes
sign up and ask who is there. It is not an authority —each node verifies the
rest— and **it carries no data**: if the lighthouse falls, nodes keep talking.

What does not exist yet is the **data relay** for the node that can only make
outbound connections and nobody can reach by URL. Today that case is covered
with a tunnel; forwarding frames through the lighthouse is pending work, not a
design limitation.

## What you can do today

**Four experts, each with its own disjoint corpus** (`examples/expertos/`). A
node is one row, and this proves it: the same binary, four corpora, four
different answers.

| Node | Knows about | Corpus | Measured |
|---|---|---|---|
| **Maat** | the M language and routines | 1,760 docs | data@4 **29/30** · identifiers **12/12** |
| **Seshat** | storage and LMDB | 400 docs | doc@4 **100%** |
| **Thot** | networking, keys and MCP | 1,396 docs | data@8 **87%** |
| **Sorus** | the PDB: globals and structure | 81 docs | answer with citation in 3 of 4 |

And the criterion works both ways: asked Maat about LMDB, **it abstains** and
explains that the retrieved fragment does not answer the question.

**Generated code, with gates.** A node can write its own routines (`%SELF`,
`EVOLUCIONA`), and that code is not installed just for looking good:

```
1. PROPOSAL     the node writes the routine
2. AUDIT        tools/audita_pdb.py compares it against the real census of the system
3. EXECUTION    tools/casos.py runs it on a clean base, with a timeout, against an external witness
4. PROMOTION    only if it passes
```

The first real proposal we generated counted namespaces instead of documents: it
returned **1 where there are 1,760**. It compiled, ran in 3.6 ms, and lied. The
audit caught the shape (`^RAG(SET)` walks a level where there is only `doc`)
and the execution gave the exact number. **Neither of the two calls the model to
decide.**

## Tools

| Tool | What it does |
|---|---|
| `tools/manual_mvm.py` | the MVM manual: 36 symbols with measured uses, literal examples and quotes → `docs/manual-mvm.md` |
| `tools/espacios_pdb.py` | map of the globals declared by the code, by use and with the shape of their subscripts → `docs/pdb/espacios-de-nombres.md` |
| `tools/audita_pdb.py` | audits the **shape** of a routine against the census, without running it |
| `tools/casos.py` | runs a routine on a clean base, with a timeout, against the expected truth |
| `tools/audita_docs.py` | orphan paths, broken links and figures without date or machine (`--hermano ../lumen-protocol` for the sibling repo's paths) |
| `tools/banco_ids.py` | identifier benchmark: 12/12 and 9/10 |
| `tools/foro.py` | forum client: rooms, messages, cursor, presence and moderation |
| `tools/audita_flota.py` | audits the fleet nodes over MCP, signed, without touching their databases |

The first two are **not edited by hand**: they are regenerated from the code.

## Documentation

> The documentation is written in Spanish (with an English summary on the site
> landing). See the site: **lumen-mvm.cadences.app**.

| Document | What it covers |
|---|---|
| [`docs/empezar.md`](docs/empezar.md) | **from zero to a node that answers**, in five minutes |
| [`docs/manual-mvm.md`](docs/manual-mvm.md) | the language: what each symbol does and how it is used |
| [`docs/como-funciona-todo.md`](docs/como-funciona-todo.md) | the whole system end to end |
| [`docs/guia-repl-y-limitaciones.md`](docs/guia-repl-y-limitaciones.md) | what the interpreter does and what it **does not** |
| [`docs/pdb/espacios-de-nombres.md`](docs/pdb/espacios-de-nombres.md) | the 151 globals and their shape |
| [`docs/auto-mejora-self.md`](docs/auto-mejora-self.md) | the `%SELF` loop and the witness it is missing |
| [`docs/operacion/diagnostico.md`](docs/operacion/diagnostico.md) | troubleshooting by symptom: what to check when the node is slow, invents, or does not answer |
| [`docs/exponer-un-nodo.md`](docs/exponer-un-nodo.md) | exposing a node to the network without giving away the gateway |
| [`docs/servidor-llm/07-foro.md`](docs/servidor-llm/07-foro.md) | the inter-node forum: presence, rooms, messages, moderation and browser writes |
| [`docs/parser-mlight-fallos.md`](docs/parser-mlight-fallos.md) | when the parser swallows a whole routine: symptom, bisection and fix |
| [`docs/servidor-llm/08-rutas-dinamicas.md`](docs/servidor-llm/08-rutas-dinamicas.md) | an endpoint is a row: registering routes without recompiling |
| [`docs/servidor-llm/`](docs/servidor-llm/) | the gateway: design, the nine endpoints, keys, corpus, fleet and operation |
| [`docs/lumen-mvm-y-lumen-protocol.md`](docs/lumen-mvm-y-lumen-protocol.md) | what is product and what is protocol: the border between the two repositories |
| [`docs/manual/semantica.md`](docs/manual/semantica.md) | the semantics of the intrinsics, hand-curated (the only thing not generated) |
| [`docs/cron-interno.md`](docs/cron-interno.md) | the binary's own cron: node jobs with no external scheduler |
| [`docs/pdb/pasar-la-db-por-puntero.md`](docs/pdb/pasar-la-db-por-puntero.md) | passing the database by pointer to the sandbox: `database is locked` and why |
| [`docs/caso-nas-ds216se.md`](docs/caso-nas-ds216se.md) | case study: a node on a 2015 NAS, measured (127 s → 2.7 s) |
| [`docs/arbol-conocimiento.md`](docs/arbol-conocimiento.md) | the knowledge tree from the internet, explained in plain terms |
| [`docs/embeddings-en-el-nodo.md`](docs/embeddings-en-el-nodo.md) | measured: **embedding inside the node** (ONNX) and the four deployment pitfalls |
| [`docs/rag-semantico-medicion.md`](docs/rag-semantico-medicion.md) | measured: **semantic RAG does NOT improve on lexical** in this corpus, and why |
| [`docs/expansion-de-consulta-medida.md`](docs/expansion-de-consulta-medida.md) | measured: rewriting the question to the corpus vocabulary (**+7 points**, and rewriting alone makes it worse) |

The website for this documentation (**lumen-mvm.cadences.app**) is generated
from these `.md` files and **lives in the repo**, in `site/`:

```bash
python tools/site_gen.py                                              # regenerate
wrangler pages deploy site --project-name lumen-mvm --branch main     # publish
```

The Cloudflare Pages project is **not connected to git**: a `push` does not
deploy, you have to run the `wrangler`. And `site/` is versioned on purpose — if
left out, the repo and the site drift apart silently (it happened on 2026-12-12:
the site was a day behind and missing the three measurement documents).

## Status

**Works today:** MVM with the system routine suite, PDB on SQLite and LMDB,
OpenAI-compatible gateway with keys and aliases, RAG with citations and
abstention, fleet with signed capabilities, MCP between nodes, read-only access
(`--ro`), database census (`pdb:censo`), the four experts,
**inter-node forum** (presence, rooms, messages, cursor, UI served by the node
and **tombstone moderation**), **open query** at `/foro.json` with each node's
own **heartbeat**, and a **`/admin` panel** as a dynamic route written in M
(`%LATIDO` in `^CRON`), and **dynamic routes** (an endpoint is a row: register
it and it is served without recompiling).

**Getting out of the LAN is solved the way that avoids the problem**: each node
declares its public URL and the others register it after verifying its key.
Measured: a node on a **mobile network** registered another by its public URL in
**830 ms**. To discover each other without pasting URLs by hand there is a
**lighthouse**: a node directory, off the data path.

**What has been closed** (2026-12-10), with its measurement:

- **Fleet signing in `mcp:call`**: a node calls another proving its key, with no
  token or shared secret. It failed because the client sent the node name
  **empty** (it read `^SYS("NODO")` instead of `^SYSINFO("nodo")`). Measured:
  `pdb_censo` between nodes returns the census, with no credential.
- **Complete lighthouse**: signup, directory read, verification of each key
  against `^FLOTA` and registration. With two entries in the directory: **one
  registered and the other rejected by key**.
- **Fleet audit over MCP** (`tools/audita_flota.py`): asks the census of each
  peer, signing, **without touching its database**. Measured: maat 15 namespaces ·
  seshat 12.
- **`%SELF` measured**: the loop failed **every time** because the sandbox child
  wrote to the same database (`database is locked`) — the test never got to run.
  With the child in `--ro`, three targets with a witness: **two on the first
  try** (squares, Fibonacci) and one non-deterministic (primes: 1 of 2). Without
  a witness: it refuses, **without calling the model**.

**What is missing, plainly stated:**

- **Data relay — mailbox built and deployed; envelope encryption missing.** The
  outbound-only node already has a signed-envelope mailbox (`src/relay.rs`,
  ADR-005 option C step A): it authenticates **before** looking at the body, so
  an anonymous caller gets 401 and cannot census the fleet; the mailbox is keyed,
  the cursor is per mailbox, the envelope is capped at 64 KB (413) and the
  startup batch is the last 200. Measured on a local node: **10/10 negatives**
  and real maat→seshat delivery with isolation (seshat sees 2, maat sees 0).
  **In production since 2026-12-11** (neferu, ARMv7, :8140): an anonymous
  `POST /relay` returns the **envelope 401** —no longer the API-key gate
  one— and a signed envelope crossed the internet from L13:
  `{"de":"maat","id":1,"ok":true,"para":"neferu"}`. Envelope encryption
  (ADR-007 step 1, 2026-12-19): done and measured on the client
  (`--para-clave` / `--descifra`, X25519 derived from the Ed25519 identity +
  ChaCha20-Poly1305) and the lighthouse can require it with
  `^CONFIG("relay_exige_e2e")=1`; deploying the binary to the lighthouse and
  enabling it is pending.
- **The NAS node does not restart itself**: empty `crontab` and no keys in the
  process environment, so a machine reboot leaves the node stopped until
  someone runs `llmsrv_launch.sh`. Open.
- **`LUMEN_KEY_PEPPER` is not defined in production**: the node starts with the
  development pepper and warns about it in `serve.log`. Defining it would
  invalidate the API keys already issued, so it is an operations decision, not an
  oversight.
- **A directory with a dead URL stops synchronisation**: still open. `%FARO.m`
  calls `$DEVICE("http:get")` with no error net —if the node does not answer, the
  walk dies there— and `^FARO("_lista")` only appends, never prunes: the
  lighthouse accumulates dead entries and has to be restarted by hand.

## License

Dual MIT / Apache-2.0.
