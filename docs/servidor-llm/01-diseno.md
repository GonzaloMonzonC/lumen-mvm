# Diseño del servidor LLM

## Qué es

Un **gateway cognitivo**: recibe una conversación, decide qué modelo la atiende,
le inyecta el conocimiento del nodo, y devuelve una respuesta con las fuentes que
usó. Todo en el mismo binario que ejecuta las rutinas y guarda la base.

```
cliente ──HTTP──▶ gateway ──▶ ¿qué modelo? ──▶ ¿qué sé de esto? ──▶ modelo
                     │              │                    │
                     │        cadena de modelos    corpus del nodo (BM25)
                     │        (free → pago)
                     └── claves, roles, cuotas, métricas
```

## Las decisiones, y por qué

**1. Compatible con OpenAI, no un protocolo propio.**
Cualquier cliente existente sirve; no hay SDK que aprender. El coste de ser
compatible es cero y el de inventar un protocolo es alto.

**2. El modelo es reemplazable; el conocimiento no.**
El gateway elige el modelo por cadena y por configuración por nodo. Lo que
permanece es el corpus: si cambias de modelo, el nodo sigue sabiendo lo mismo y
citando lo mismo.

**3. Recuperación BM25, sin embeddings.**
Medido sobre el mismo banco: BM25 acertó **183 de 200** frente a **165** con
vectores — y no necesita servicio, ni modelo que cargar, ni un `qvec`
precalculado. Para corpus de miles de documentos es mejor y es más simple.

**4. La respuesta cita, o no se da.**
El contexto inyectado obliga al modelo a responder **desde el corpus** y a decir
`NO_CONSTA` si no hay nada. Un nodo sin esa regla suena igual de seguro cuando
inventa, y entonces no vale para nada.

**5. Sin autenticación, no se publica.**
El binario **se niega** a escuchar en una dirección no local si no hay token. Es
una decisión de diseño, no un aviso: la comprobación está en el arranque y el
proceso no levanta.

**6. Las cifras se derivan del estado, no se escriben a mano.**
`/health` calcula el modo (`free`, `ds`, `tom`) mirando qué hay configurado.
Antes era un literal y mentía en cuanto cambiaba el estado del nodo.

## El recorrido de una petición

```
POST /v1/chat/completions
  │
  ├─ 1. Auth          clave LUMEN o token legacy → identidad y rol
  ├─ 2. Cuota         ¿le queda presupuesto a esta clave?
  ├─ 3. Modelo        alias (lumen-auto, lumen-free…) → modelo real de la cadena
  ├─ 4. Corpus        rag:query sobre ^RAG con el scope del nodo
  │                   → trozos con id; si no hay, contexto vacío
  ├─ 5. Prompt        el contexto entra en el mensaje de sistema, con la orden
  │                   de citar y de decir NO_CONSTA
  ├─ 6. Modelo        llamada HTTP al proveedor elegido
  └─ 7. Salida        respuesta + uso (prompt_tokens, completion_tokens) + métricas
```

El paso 4 es el que cambia el comportamiento. Medido en producción: sin él,
`prompt_tokens` = 21 y el modelo improvisa; con él, 351 y cita.

## Qué NO es

- **No es un proxy transparente**: altera el prompt a propósito.
- **No es un router de modelos puro**: el corpus y las citas son la mitad del
  producto.
- **No es multi-tenant de verdad**: las claves separan cuotas y métricas; los
  datos del nodo son del nodo.

## Piezas que lo rodean

| Pieza | Papel |
|---|---|
| `^RAG` | el corpus: documentos, trozos y su ruta de origen |
| `^LLMKEY` | las claves de proveedor, por nodo |
| `^CONFIG` | alias, cadena de modelos, umbrales, URL pública |
| `^FLOTA` | las claves públicas de los nodos en los que se confía |
| `/mcp` | la puerta para que otro nodo use estas capacidades |
