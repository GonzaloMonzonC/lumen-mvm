# Embeddings dentro del nodo (`$DEVICE("vec:*")`)

Fecha: 12-dic-2026. Nodo: asus (192.168.1.20:8142).

## Por qué

El RAG del motor es **léxico** (TF-IDF sobre `^RAG`). Medido con un banco de 70
preguntas parafraseadas, acierta el **14,3% a k=5**; con las 30 preguntas escritas
con el vocabulario de los documentos, el 86,2%. La diferencia no es el umbral ni
el `k`: es que no hay representación del significado.

## Contrato

```
$DEVICE("vec:info")           -> "1;modelo=…;dim=384;carga_ms=…"  |  "0;reason=…"
$DEVICE("vec:embed", texto)   -> "[0.012,-0.003,…]"  (384 floats, mean pooling + L2)
$DEVICE("vec:cos", v1, v2)    -> "0.5341"            (la cuenta la hace el motor)
$DEVICE("vec:stats")          -> "1;llamadas=33;mediana_ms=45.3;p95_ms=57.2;…"
```

Sin modelo en disco responde `"0;reason=…"` y la rutina M sigue por su camino
léxico. **La ausencia de embeddings no puede romper el RAG.** El `Err` se reserva
a uso incorrecto (texto vacío, JSON inválido, dimensiones distintas).

## Medido (no estimado)

| | Windows i7-10510U (local) | Asus |
|---|---|---|
| carga del modelo | 1.549 ms | **5.148 ms** |
| `vec:embed` mediana | 8,1-8,5 ms | **45,3 ms** (p95 57,2) |
| referencia Python (mismo modelo) | 9,0 ms | — |
| modelo en disco | 235 MB (`model_optimized.onnx`, int8) | idem |

45 ms por consulta es ~1% de los ~4 s que tarda una respuesta del nodo.

## Despliegue: los cuatro tropiezos, para no repetirlos

1. **`ort 2.0.0-rc.10` exige onnxruntime 1.22.x.** Con la 1.20.1 que trae el
   wheel de Python aborta al arrancar:
   `expected GetVersionString to return '1.22.x', but got '1.20.1'`.
   Usar la release oficial `onnxruntime-win-x64-1.22.0.zip` → `lib/onnxruntime.dll`.
2. **La DLL necesita el runtime de C++ junto a ella.** Este Asus NO tiene
   `vcruntime140_1.dll` ni `msvcp140_1.dll` en `System32` (solo las variantes de
   .NET). Sin ellas, `LoadLibraryExW` devuelve **err=126** y `ort` solo dice
   "failed". Copiar las cuatro a `C:\LUMEN\`: `msvcp140.dll`, `msvcp140_1.dll`,
   `vcruntime140.dll`, `vcruntime140_1.dll`.
3. **`C:\LUMEN` tiene que estar en el `PATH`** del proceso, o Windows no busca
   esas dependencias en el directorio de la DLL.
4. **`ORT_DYLIB_PATH`** apunta a la DLL: `ort` usa `load-dynamic`, así que el exe
   arranca aunque no haya onnxruntime, y solo falla al usar `vec:*`.

Todo eso vive en `C:\LUMEN\nodo_lmdb.bat` (PATH, ORT_DYLIB_PATH, modelo y
tokenizer). Si se arranca el nodo por otra vía, `vec:*` responde `0`.

## Ficheros en el nodo

```
C:\LUMEN\onnxruntime.dll          12,4 MB   (v1.22.0 oficial)
C:\LUMEN\msvcp140.dll  etc.         ~1 MB   (runtime C++)
C:\LUMEN\modelos\embed.onnx       235 MB    (paraphrase-multilingual-MiniLM-L12, int8)
C:\LUMEN\modelos\tokenizer.json    17 MB
```

Verificación rápida: `powershell -File C:\LUMEN\ps_emb.ps1` (rutina `ZZEMB`).

## Lo que NO está hecho

- Los 25.227 trozos **no** tienen vector todavía: se generan en una pasada de
  ~30 min (70 ms/trozo en local; en el Asus ~45 ms → ~19 min) y se guardan en
  `^RAG("doc",<id>,"vec")`.
- La consulta del nodo sigue siendo léxica: falta el híbrido
  (léxico top-N ∪ semántico top-M) en `rag:query`.
- Sin medir el salto sobre el banco de 70. Ése es el número que decide si el
  trabajo se queda.
