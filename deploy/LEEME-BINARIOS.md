# Binarios por plataforma (la estantería) — kit histórico

> **ESTADO (2026-12-11).** Este documento viene del repo `mvm-nas`, que quedó
> archivado: el servidor vivo es este repo, `lumen-mvm`. Se conserva porque las
> trampas que cuenta se pagaron caras y siguen siendo válidas (`e_machine` y
> `e_flags` antes de desplegar, LMDB no portátil entre 32 y 64 bits, el `--rm`
> que se lleva el artefacto, `maxreaders`). Lo que ya no se aplica aquí:
>
> - **El binario se llama `lumen-mvm`**, no `mvm-nas`.
> - **La receta vigente es la de Docker** de `docs/servidor-llm/06-operacion.md`
>   (`messense/rust-musl-cross:armv7-musleabi`, target fuera del repo), medida
>   en **10 m 32 s** el 2026-12-11. Abajo se documenta `cargo zigbuild` como «la
>   que FUNCIONA»: en esta máquina **no lo es** — zig no está instalado y falla
>   con `Failed to find zig`. Se deja escrito porque el resto de su explicación
>   (por qué no vale envolver `cc` a mano) sigue siendo correcta.
> - La tabla de tamaños y md5 es del 16-sep-2026: **no** describe el binario
>   actual. No desplegar por md5 de esta tabla.

# Binarios mvm-nas por plataforma (la estantería)

> Generado por `_pack_matrix.py` (Hermes) el 16-sep-2026. Todos son **static musl**:
> sin dependencias, sin Python. Acompañar SIEMPRE de `deploy/routines/` y `deploy/mini-pdb.db`
> (o la PDB que toque). El paquete móvil completo con instrucciones ya está en `deploy/movil/`.

| Binario | Tamaño | md5 (12) | Plataformas |
|---|---|---|---|
| `mvm-nas-armv7-musleabi` | 5.541.180 B | `f09e3a26dd66` | NAS02 y routers ARMv7 — soft-float: corre en CUALQUIER ARMv7 (con o sin VFP) |
| `mvm-nas-aarch64-musl` | 3.945.016 B | `b6582b143c96` | Móvil Android (Termux), placas ARM64, routers ARM64 |
| `mvm-nas-x86_64-musl` | 4.519.520 B | `f7872f9d2efe` | PCs y servidores 64 bits (Linux) |
| `mvm-nas-i686-musl` | 4.009.560 B | `e832bd211280` | PCs antiguos 32 bits (Linux) |
| `mvm-nas-mipsel-musl` | 5.403.840 B | `eac9a0ad5422` | Routers MIPS little-endian (OpenWrt/Entware) |

## ⚠️ Qué binario va a cada nodo (leer ANTES de desplegar)

> **El nodo Neferu (`/volume1/backup/neferu`, 192.168.1.14) es `armv7l` de 32 bits**
> — Synology NAS02 / DS216se, SoC Marvell Armada 370. Su binario es
> **`armv7-unknown-linux-musleabi`**. NO aarch64.
>
> Comprobarlo SIEMPRE antes de subir nada (2 segundos, ahorra una caída):
>
> ```bash
> ssh usuario@nodo 'uname -m'          # -> armv7l  (no aarch64)
> ```
>
> **Si te equivocas de arquitectura el sintoma es `Exec format error`** — que
> NO es un fallo de enlace ni de compilacion. La causa raiz se ve en los 20
> primeros bytes del binario:
>
> ```bash
> head -c 20 mvm-nas | od -An -tx1
> #   02 01 ... b7 00  -> ELF 64-bit AArch64   (MAL para el nodo .14)
> #   01 01 ... 28 00  -> ELF 32-bit ARM       (BIEN — e_machine 0x28)
> ```
>
> Antes de teorizar sobre enlazadores (`_start` duplicado, imagen base, `.bss`):
> **mirar el `e_machine`**. `e_class=e_machine` en los bytes 4 y 18-19 del ELF.
> El 24-sep-2026 se perdio una tarde entera persiguiendo un "bug de enlace" que
> era solo arquitectura equivocada.

## Receta con zigbuild (probada y DESCARTADA en esta máquina)

```bash
export PATH="$PATH:/c/Users/gonzalo/tools/zig-x86_64-windows-0.16.0"
cargo zigbuild --release --target armv7-unknown-linux-musleabi --bin lumen-mvm
```

> **No es la receta vigente.** El 2026-12-11 falló con `Failed to find zig` en
> esta máquina; lo que funcionó fue Docker, en **10 m 32 s**. Se conserva el
> razonamiento, que sigue siendo cierto.

- Se usa **`cargo zigbuild`** (plugin `cargo-zigbuild`), NO `zig` a mano.
  Intentar hacer de wrapper cc-rs->zig a mano (`CC_aarch64_...="zig cc ..."`)
  falla: cc-rs no ejecuta un CC con argumentos, y forzar zig como LINKER
  filtra los `crt*.o` de Rust y produce un ELF que Linux no arranca.
- zig **0.16.0** para armv7/x86_64/aarch64; **0.14.1** SOLO para mips.
- El binario bueno lleva las cadenas `zig` y `LLD` dentro (firma de zigbuild).

### Receta vigente: Docker

`cargo build --target armv7-unknown-linux-musleabi` a secas **falla en este Windows**:
`ring v0.17.14` necesita un compilador C para su asm y no hay `cc`/gcc/mingw
(`ToolNotFound: failed to find tool "cc"`). Con Docker (verificado 6-dic-2026,
medido en 10 m 32 s el 11-dic-2026):

```bash
docker volume create lumen-arm
docker run --name mk_arm -v C:/Users/gonzalo/Documents/GitHub:/gh \
  -v C:/Users/gonzalo/.cargo/registry:/usr/local/cargo/registry -v lumen-arm:/target \
  -w /gh/lumen-mvm \
  -e CC_armv7_unknown_linux_musleabi=armv7-unknown-linux-musleabi-gcc \
  -e AR_armv7_unknown_linux_musleabi=armv7-unknown-linux-musleabi-ar \
  -e CARGO_TARGET_ARMV7_UNKNOWN_LINUX_MUSLEABI_LINKER=armv7-unknown-linux-musleabi-gcc \
  -e CARGO_TARGET_DIR=/target \
  messense/rust-musl-cross:armv7-musleabi \
  cargo build --release --bin lumen-mvm
docker cp mk_arm:/target/armv7-unknown-linux-musleabi/release/lumen-mvm ./lumen-mvm-armv7
```

- **NUNCA `--rm`** en ese `docker run`: borra el artefacto con el contenedor
  (7 min y medio tirados el 7-dic). Volumen para `/target` + `docker cp` después.
- El montaje debe ser la raíz `GitHub` (las deps viven en `../lumen-protocol`).
- `ghcr.io/cross-rs/armv7-…` NO sirve (no trae toolchain Rust).
- Verificar el ABI antes de desplegar: `e_flags` debe ser `0x05000200`
  (`EF_ARM_ABI_FLOAT_SOFT`). Hard-float (`0x…400`) muere con SIGILL en el NAS.
- Se puede PROBAR el binario ARM en este PC sin NAS: qemu vía binfmt
  (`docker run --rm --privileged multiarch/qemu-user-static --reset -p yes`, una vez)
  y luego `docker run --rm -v <dir>:/m alpine:3 /m/lumen-mvm-armv7 …`.

## La PDB: tamaño del mapa y compactación (medido en el NAS, 7-dic-2026)

- **Los ficheros LMDB NO son portátiles entre 32 y 64 bits**: el tamaño de `pgno_t`
  forma parte del formato (en una PDB de 32 bits los bytes mágicos caen en el offset
  12; en 64 bits, en el 16). El binario x86_64 dice `MDB_INVALID: File is not an LMDB
  file` sobre la PDB del NAS. Para trabajar con ella en local: **binario i686**.
- **El mapa debe caber en el espacio de direcciones.** En 32 bits, `mapsize` de
  1400 MB con la PDB del NAS dejaba al proceso sin sitio y moría con
  `memory allocation of 1179648 bytes failed`. Desde `f373953` el default se deduce
  del fichero (2x su tamaño, mínimo 128 MB) cuando no hay `LUMEN_LMDB_MAPSIZE_MB`.
- **LMDB no devuelve páginas al sistema.** El nodo tenía 1.352 MiB de fichero con
  ~39 MiB de datos vivos: 7 nodos obsoletos por fila viva. Se recupera con
  `lmdb_compact <dir_pdb> <salida>` (`src/bin/lmdb_compact.rs`, usa
  `mdb_env_copy2` + `MDB_CP_COMPACT`): **1.352,6 MiB → 39,1 MiB (97,1 %)** en 26 s.
  Abre el origen en lectura/escritura a propósito, para poder ejecutar
  `clear_stale_readers` (si no, la tabla de lectores agotada aborta la copia).
- **`maxreaders`**: el default de LMDB (126) se agotó por slots de procesos muertos y
  dejó al nodo arrancando «sin-rutas» en silencio. Ahora 512 + limpieza al abrir.

## Despliegue SEGURO (regla aprendida a golpes)

**NUNCA reemplazar el binario en produccion sin ARRANCARLO antes.** El 24-sep-2026
un despliegue directo tumbo el nodo hasta restaurarlo del backup. Script con
guardarrail (sube como `.new`, prueba `21*2`, y solo entonces backup+reemplazo):
`~/AppData/Local/hermes/scripts/_v4_deploy_seguro.py`

## Instalación rápida

```bash
# Linux (PC / router / NAS con SSH):
scp lumen-mvm-<plataforma> usuario@host:/opt/mvm/    # + routines/ y mini-pdb.db
cd /opt/mvm && chmod +x lumen-mvm-<plataforma>
./lumen-mvm-<plataforma> -p mini-pdb.db -r routines -e 'W 21*2'   # → 42

# Móvil Android: ver deploy/movil/LEEME-MOVIL.txt (Termux)
```

## Notas por plataforma

- **ARMv7**: soft-float a propósito — cubre routers con y sin FPU. Kernel viejo (3.2) ya probado (NAS02);
  el shim de reloj se activa solo en linux+arm32.
- **MIPS**: tier-3 (nightly + build-std). Compilar SIEMPRE con **zig 0.14.1** — zig 0.15/0.16
  rompen el enlace en mips (símbolos internos libzigc/$c.malloc). Validar en hardware real cuando
  haya router MIPS en pruebas; si algo falla, avisar.
- **x86_64/i686**: para PCs; en i686 requiere Linux de 32 bits (o multilib).
- **aarch64**: el binario del móvil — ver `deploy/movil/LEEME-MOVIL.txt`.
