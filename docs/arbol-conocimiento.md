# Árbol de conocimiento desde internet — explicado en términos llanos

> 18-sep-2026 · Cadences Lab · flota MVM (`lumen-mvm`)
> Nodos: desarrollo y producción — misma rutina para todos.
> Estado: desplegado y verificado en toda la flota sobre datos reales de Wikipedia
> (carreras completas en verde en los 3 nodos). Re-ejecución segura: salta lo hecho
> y completa solo lo que falte.

## Contexto: una flota, no una máquina

Varias máquinas MVM — el nodo público, el privado y la máquina de taller donde se
desarrolla — cada una con su intérprete M y su propia base de datos. Lo que se prueba
en taller vale para todas: misma rutina, mismo despliegue en cualquier nodo.

## La capacidad

Que la máquina pueda salir sola a internet, traer datos nuevos a una base de test y
digerirlos de punta a punta: texto bruto → conocimiento → huellas de significado.

## Lo que hace, paso a paso

1. **Buscar.** Con dos preguntas («Biblioteca de Alejandría», «Faro de Alejandría»)
   consulta Wikipedia, elige los artículos relevantes y archiva cada texto en un árbol
   dentro de su base de datos: pregunta → artículo → texto.
   *(Detalle que costó cazar: pide los textos por número interno de artículo, no por
   título — así acentos y apóstrofes no rompen la descarga.)*
   → **7 artículos reales en 3,2 s.**

2. **Subrayar.** Recorre el árbol hoja a hoja y un modelo ligero (DeepSeek flash)
   extrae lo esencial de cada artículo en 1-2 frases.
   → **7 fichas de conocimiento.**

3. **Sintetizar.** Junta los textos por zonas y escribe un resumen por zona + un
   resumen global con 3 conclusiones que conectan las piezas (hiló, por ejemplo, que
   «alminar» viene del árabe *minar* = «faro»).
   → **7 resúmenes de zona + 1 global, el árbol entero digerido en ~25 s.**

4. **Medir el significado.** Convierte cada texto en una huella de 384 números, con un
   modelo que corre dentro de la propia máquina — sin APIs ni coste.
   → **17 huellas** que permiten buscar por significado («¿qué tengo sobre
   faros?») aunque no coincidan las palabras.

> **Dos formas de buscar, y no compiten.** El árbol usa **vectores** para navegar
> por significado dentro de sí mismo. El corpus del nodo (`^RAG`) usa **BM25**:
> medido sobre el mismo banco de preguntas, BM25 acertó 183 de 200 frente a 165 de
> los vectores, y no necesita cargar un modelo ni precalcular la consulta. Los
> vectores siguen teniendo sentido para explorar un tema; para responder con citas
> sobre un corpus grande, gana BM25. Ver
> [`servidor-llm/04-memoria-rag.md`](servidor-llm/04-memoria-rag.md).

## Batería de pruebas (18-sep): verde en toda la flota

- Estructura del árbol ✓ (7 artículos, 2 consultas)
- Digestión completa ✓ (7 hojas → 7 zonas + global, ~25 s en taller)
- Huellas ✓ (17 vectores de 384d: 7 artículos + 10 zonas)
- **Re-ejecución segura ✓** — relanzar no duplica y completa solo lo que falte
  (probado borrando zonas a mano: solo se re-sintetizaron esas); un fallo puntual
  del proveedor LLM ya no corta el resto de zonas.
- Flota completa ✓ — **15/15 claves** por nodo (7 fichas + 7 zonas + 1 global);
  digestión ~33 s en nodos.

## Lo que significa

La máquina puede absorber conocimiento de internet por sí sola: buscarlo, digerirlo de
abajo arriba (artículo → zona → conjunto) y archivarlo con su mapa de significados.
Cualquier otro tema es cambiar 2 preguntas; y al ser mejora de flota, la misma rutina
vale para cualquier nodo.

## Siguiente paso

Probar con más temas (cualquier asunto = cambiar 2 preguntas) y engancharlo al RAG
de la flota: las fichas ya están listas para indexar.

---

## Por dentro (técnico)

- `%NET` — trae: búsqueda + extractos de Wikipedia (extractos por `pageids`, ASCII puro)
  → global `^NET(q,t,"texto")`.
- `%ARB` — digiere en 3 fases: hojas → `^KNO` · segmentos por rama → `^EBTXT` ·
  síntesis de ramas + GLOBAL → `^KNO("[RAMA]…")` y `^KNO("*")`.
- `%ARB` v2.2 — re-ejecución segura: saltos por flags + condicionales simples; un fallo
  LLM puntual no corta el resto de ramas. Dos trampas del intérprete M-Light cazadas
  con la batería `%PRB2` y documentadas en la guía del REPL (limitaciones conocidas).
- Puente de vectores — `_arb_embed.py` (fastembed MiniLM-L6, 384d) → `ebvec_load.m`
  → `^EBVEC`.
- Commits: `1ae30c2` (`%NET` v3 + sonda `%RC`) · `0c7b3c6` (este doc) · `c64b52e`
  (`%ARB` v2.2 + batería `%PRB2`) · `0d7157e` (mejoras de flota integradas al repo).
