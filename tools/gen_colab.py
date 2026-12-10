#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Genera examples/colab/lumen_quickstart.ipynb — «empieza aquí» de lumen-mvm.

Reglas del cuaderno (política de la casa):
  - CERO claves y CERO coste: la recuperación con citas no necesita ningún modelo.
  - Cada celda imprime algo REAL; se puede ejecutar de arriba abajo sin editar nada.
  - Se enseña también la NEGATIVA (pregunta fuera del corpus, clave falsa).
  - El LLM es una celda final OPCIONAL con la clave del visitante.

Generar:  python tools/gen_colab.py
"""
import json
import pathlib

MD = "markdown"
CODE = "code"


def md(texto):
    return {"cell_type": MD, "metadata": {}, "source": texto.strip("\n").splitlines(True)}


def code(texto):
    return {"cell_type": CODE, "metadata": {}, "execution_count": None,
            "outputs": [], "source": texto.strip("\n").splitlines(True)}


CELDAS = [
    md("""
# LUMEN en 5 minutos

Un nodo LUMEN es **un binario** que convierte cualquier máquina en algo que:

- guarda su propio conocimiento en una base jerárquica,
- responde **citando** el documento de donde lo saca,
- y cuando no lo sabe, lo dice.

En este cuaderno vas a levantar uno, darle conocimiento y hablarle. **No hace falta ninguna
clave de API ni pagar nada**: la recuperación con citas funciona sin ningún modelo de lenguaje.

**Índice**

1. Descargar el nodo
2. Arrancarlo
3. Darle conocimiento (los documentos del propio proyecto)
4. Preguntarle — y ver qué hace cuando no sabe
5. Mirar dentro sin poder tocarlo
6. Dos nodos que se hablan
7. *(opcional)* conectarle un modelo
"""),
    md("""
## 1. Descargar el nodo

Un nodo es **un fichero estático de ~7 MB**. No necesita Python, ni base de datos, ni nada
instalado. En esta celda se descarga; si no hubiera binario publicado, se compila (tarda).
"""),
    code("""
import os, pathlib, subprocess, sys, urllib.request

BIN = pathlib.Path("/content/lumen-mvm")
URL = ("https://github.com/GonzaloMonzonC/lumen-mvm/releases/latest/download/"
       "lumen-mvm-x86_64-linux-musl")

if not BIN.exists():
    try:
        urllib.request.urlretrieve(URL, BIN)
        print("binario descargado")
    except Exception as e:
        print("sin binario publicado; compilando (10-20 min)…")
        subprocess.run("curl -sSf https://sh.rustup.rs | sh -s -- -y", shell=True, check=True)
        os.environ["PATH"] += ":/root/.cargo/bin"
        subprocess.run("git clone --depth 1 https://github.com/GonzaloMonzonC/lumen-mvm /content/src",
                       shell=True, check=True)
        subprocess.run("cargo build --release --bin lumen-mvm", shell=True, check=True,
                       cwd="/content/src")
        BIN = pathlib.Path("/content/src/target/release/lumen-mvm")

BIN.chmod(0o755)
print("tamaño:", round(BIN.stat().st_size / 1e6, 1), "MB")
"""),
    md("""
## 2. Arrancarlo

`--bind 127.0.0.1` lo deja solo local. Si intentaras abrirlo a la red **sin token**, el
binario se negaría a arrancar: es una comprobación, no un aviso.

`/health` es la primera pregunta que hay que hacerle a un nodo.
"""),
    code("""
import json, subprocess, time, urllib.request

pathlib.Path("/content/rutinas").mkdir(exist_ok=True)
nodo = subprocess.Popen(
    [str(BIN), "-p", "/content/nodo.db", "-r", "/content/rutinas",
     "--serve", "--bind", "127.0.0.1", "--port", "8142"],
    stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

def health(puerto=8142, intentos=30):
    for _ in range(intentos):
        try:
            return json.loads(urllib.request.urlopen(
                f"http://127.0.0.1:{puerto}/health", timeout=2).read())
        except Exception:
            time.sleep(1)
    return {}

h = health()
print(json.dumps(h, indent=2, ensure_ascii=False))
"""),
    md("""
Fíjate en dos cosas:

- **`nodo`**: el nodo se nombra solo, a partir de la máquina.
- **`clave_pub`**: su identidad. Es pública, y es lo que permite que otro nodo verifique
  quién responde detrás de una URL. Una URL no es un nodo; una clave sí.
"""),
    md("""
## 3. Darle conocimiento

Un nodo sin corpus contesta de memoria — y entonces no vale para nada. Vamos a indexar
**la documentación de este mismo proyecto** y cargarla en su base.

El indexador trocea por tipo (código y prosa), mete el título de la sección dentro de cada
trozo y deja una huella `sha256` para saber si el corpus está al día.
"""),
    code("""
import subprocess

if not pathlib.Path("/content/src").exists():
    subprocess.run("git clone --depth 1 https://github.com/GonzaloMonzonC/lumen-mvm /content/src",
                   shell=True, check=True)

print(subprocess.run([sys.executable, "/content/src/tools/indexar_repo.py",
                      "--repo", "/content/src", "--incluir", "docs", "--perfiles", "prosa",
                      "--corpus", "/content/corpus.m",
                      "--manifiesto", "/content/manifiesto.json"],
                     capture_output=True, text=True).stdout)

subprocess.run([str(BIN), "-p", "/content/nodo.db", "/content/corpus.m"],
               capture_output=True)
print(subprocess.run([str(BIN), "-p", "/content/nodo.db", "-e",
                      'W $DEVICE("rag:stats"),!'],
                     capture_output=True, text=True).stdout.strip())
"""),
    md("""
## 4. Preguntarle

La respuesta trae **el trozo y su origen** (`ruta#n`), no solo texto. Y con el umbral del
nodo: si nada llega al mínimo, la respuesta es vacía — que es una respuesta legítima.
"""),
    code("""
def pregunta(texto, k=3, umbral=""):
    m = 'S R=$DEVICE("rag:query","' + texto.replace('"', "'") + f'",{k},"{umbral}",0) W R,!'
    r = subprocess.run([str(BIN), "-p", "/content/nodo.db", "-e", m],
                       capture_output=True, text=True)
    return r.stdout.strip()

print("== ¿qué hace --ro?")
print(pregunta("que hace el flag ro solo lectura")[:600])
print()
print("== algo que NO está en este corpus")
print(repr(pregunta("cual es la capital de Mongolia")))
"""),
    md("""
La segunda respuesta es lo importante: **no inventa**. Un nodo que acierta mucho y contesta
las que no sabe es peor que uno que acierta algo menos y calla el resto.

## 5. Mirar dentro sin poder tocarlo

`pdb:censo` resume la forma de la base **sin valores** (ni claves de sistema). Y `--ro` abre
la base en solo lectura: es lo que permite auditar sin riesgo y probar código sin instalarlo.
"""),
    code("""
print(subprocess.run([str(BIN), "-p", "/content/nodo.db", "--ro", "-e",
                      'W $DEVICE("pdb:censo"),!'],
                     capture_output=True, text=True).stdout.strip()[:800])
"""),
    md("""
## 6. Dos nodos que se hablan

Levantamos un segundo nodo y registramos su URL **verificando su clave**. El registro solo
se acepta si la clave está en `^FLOTA` del primero.

> El nodo bloquea direcciones privadas por defecto (no puede servir de puente a una red
> interna). Aquí abrimos `127.0.0.1` a propósito, para poder demostrarlo en un solo cuaderno.
"""),
    code("""
import subprocess, time, json, urllib.request

pathlib.Path("/content/rutinas_b").mkdir(exist_ok=True)
nodo_b = subprocess.Popen(
    [str(BIN), "-p", "/content/nodo_b.db", "-r", "/content/rutinas_b",
     "--serve", "--bind", "127.0.0.1", "--port", "8143"],
    stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
hb = health(8143)
print("nodo B:", hb.get("nodo"), "· clave:", hb.get("clave_pub", "")[:16], "…")

def m(codigo):
    r = subprocess.run([str(BIN), "-p", "/content/nodo.db", "-e", codigo],
                       capture_output=True, text=True)
    return (r.stdout + r.stderr).strip()

print(m('S ^CONFIG("http_allow")="127.0.0.1"'))
print(m('S ^FLOTA("%s","clave")="%s"' % (hb["nodo"], hb["clave_pub"])))
print(m('S ^PEER("url")="http://127.0.0.1:8143" D REGISTRA^%PEER'))
print()
print("== y con una clave falsa:")
print(m('S ^FLOTA("intruso","clave")="00" D REGISTRA^%PEER'))
"""),
    md("""
La primera línea dice *registrado*; la segunda, que **la clave no coincide**. Esa negativa es
la mitad del sistema: sin ella, cualquiera con una URL sería «un nodo».

## 7. Lo que acabas de hacer

- Un nodo **es un fichero**: no instalaste nada.
- Le diste conocimiento y **cita** lo que sabe.
- Cuando no lo sabe, **lo dice**.
- Puedes mirar su base **sin poder cambiarla**.
- Y dos nodos se reconocen por **clave**, no por dirección.

**Sigue por aquí:**

- [`empezar.md`](https://github.com/GonzaloMonzonC/lumen-mvm/blob/main/docs/empezar.md) — la guía completa, paso a paso
- [La documentación en web](https://lumen-mvm.pages.dev) — el sistema entero explicado
- [`examples/expertos/`](https://github.com/GonzaloMonzonC/lumen-mvm/tree/main/examples/expertos) — cuatro nodos expertos con corpus distintos
"""),
    md("""
## 8. *(opcional)* Conectarle un modelo

Hasta aquí todo funcionó **sin ningún modelo**. Si quieres que además redacte la respuesta con
el corpus dentro, dale una clave gratuita (por ejemplo de OpenRouter, modelos `:free`).

Fíjate en `prompt_tokens`: sin corpus son ~21; con el corpus inyectado, ~350. **Eso es el
conocimiento viajando en la petición** — el coste de que responda con fundamento.
"""),
    code("""
import json, urllib.request, getpass

clave = getpass.getpass("Pega tu clave (o pulsa Enter para omitir): ").strip()
if not clave:
    print("omitido — el cuaderno ya estaba completo sin modelo")
else:
    cuerpo = json.dumps({"model": "lumen-auto",
                         "messages": [{"role": "user", "content": "¿qué hace --ro?"}]}).encode()
    req = urllib.request.Request("http://127.0.0.1:8142/v1/chat/completions", data=cuerpo,
                                 headers={"Content-Type": "application/json",
                                          "Authorization": "Bearer " + clave})
    try:
        r = json.loads(urllib.request.urlopen(req, timeout=120).read())
        print(r["choices"][0]["message"]["content"][:800])
        print("\\nprompt_tokens:", r.get("usage", {}).get("prompt_tokens"))
    except Exception as e:
        print("el gateway respondió:", e)
"""),
]


def main() -> int:
    nb = {
        "cells": CELDAS,
        "metadata": {
            "kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
            "language_info": {"name": "python"},
            "colab": {"provenance": [], "toc_visible": True},
        },
        "nbformat": 4, "nbformat_minor": 0,
    }
    destino = pathlib.Path("examples/colab/lumen_quickstart.ipynb")
    destino.parent.mkdir(parents=True, exist_ok=True)
    destino.write_text(json.dumps(nb, ensure_ascii=False, indent=1), encoding="utf-8")

    # validar sintaxis de cada celda de código
    for i, c in enumerate(CELDAS):
        if c["cell_type"] == CODE:
            compile("".join(c["source"]), f"celda_{i}", "exec")
    print("cuaderno: %d celdas (%d de código) -> %s" % (
        len(CELDAS), sum(1 for c in CELDAS if c["cell_type"] == CODE), destino))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
