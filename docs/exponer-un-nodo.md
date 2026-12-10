# Exponer un nodo fuera de la LAN

**Qué se puede publicar, qué no, y las dos trampas que cuestan una tarde.**

---

## 1. Por defecto, el nodo es de la LAN

`--serve` escucha en el puerto que le digas. En la práctica:

```bash
# solo local (lo normal mientras se prueba)
./lumen-mvm -p pdb.db -r routines --serve --bind 127.0.0.1 --port 8140

# a la LAN: exige token, o el binario NO arranca
S ^CONFIG("llm_tokens")="usuario:token"
./lumen-mvm -p pdb.db -r routines --serve --bind 0.0.0.0 --port 8140
```

`--bind 0.0.0.0` abre el puerto a la red local; **no** lo publica en internet.
Y sin token no arranca: es una comprobación del binario, no una recomendación.

| Puerto | Qué sirve | ¿A internet? |
|---|---|---|
| `:8140/v1/*` | gateway compatible con OpenAI | **no** sin TLS y tokens |
| `:8140/mcp` | servidor MCP del nodo | **no** sin TLS y tokens |
| `:8140/health` | estado | abierto a propósito: no dice nada sensible |

`/health` devuelve `nodo`, `modo`, `rutas`, `rag_scope`, `clave_pub` y
`public_url`. Sirve para saber si el nodo está vivo y para que otro nodo verifique
su identidad; **nunca** para autenticar a un cliente.

---

## 2. Si de verdad hay que salir, hay tres condiciones

1. **TLS delante.** Un túnel con certificado o un proxy inverso. Un `:8140` en
   claro en internet es un gateway LLM abierto en tu nombre.
2. **Tokens repartidos**, uno por cliente. El nodo los lee de
   `^CONFIG("llm_tokens")` (formato `usuario:token`, coma-separado para varios).
3. **Cuotas o límites**, si el nodo consume modelos de pago. Sin ellos, tu clave
   paga el tráfico de cualquiera que tenga un token.

---

## 2 bis. La forma de salir que no requiere abrir puertos

Un nodo detrás de NAT no puede recibir conexiones, pero **sí puede salir**. Un
túnel de salida le da una URL HTTPS estable y el registro entre nodos funciona
igual, sin tocar el router:

```bash
cloudflared tunnel --url http://127.0.0.1:8140
# → https://algo.trycloudflare.com   (para probar; en producción, túnel con nombre)
```

Desde otro nodo: `%PEER` verifica la clave y registra la URL. Y si hay varios
nodos, un **faro** hace de directorio (ver
[`servidor-llm/05-flota-mcp.md`](servidor-llm/05-flota-mcp.md)).

Ventaja sobre abrir el puerto: **no hay puerto abierto**, la conexión sale del
nodo, y revocar el acceso es borrar el túnel.

---

## 3. Trampa 1 — el token se lee AL ARRANCAR

El `--serve` lee `^CONFIG("llm_tokens")` **al arrancar**, no en cada petición. Si
cambias el token en la PDB y no reinicias, el nodo sigue con el viejo en memoria
y responde **401 con el token correcto**. No es un bug de autenticación: es que
el proceso no se ha enterado.

Síntoma exacto:

```
GET /v1/models  con el token que acabas de escribir  ->  401
```

Comprobación antes de tocar nada: reinicia el `--serve` y vuelve a probar.

---

## 4. Trampa 2 — un bridge que ejecuta M es ejecución remota

Es tentador poner delante del nodo una pequeña API que reciba código M y lo
ejecute (`POST /run {"cmd": "..."}`). Funciona, y es comodísimo para operar un
aparato viejo sin SSH.

Y es **ejecución remota de código**, con todas las consecuencias:

- clave **propia** para ese bridge, distinta de la del LLM;
- **nunca** expuesto sin TLS;
- el proceso que ejecuta M tiene el mismo poder que quien tenga la clave: si el
  nodo puede escribir ficheros o lanzar procesos, el bridge también.

Si no necesitas ejecutar M desde fuera, **no publiques esa ruta**. El servidor
MCP del nodo (`/mcp`) ya expone herramientas acotadas y con lista blanca de
rutinas, que es una superficie mucho menor.

---

## 5. Comprobarlo sin gastar nada

```bash
# ¿está vivo el nodo?  (no requiere auth)
curl -s http://10.0.0.10:8140/health

# ¿está la auth puesta?  (cuerpo vacío -> 401 si SÍ está)
curl -s -X POST http://10.0.0.10:8140/v1/chat/completions -d '{}'

# con token
curl -s http://10.0.0.10:8140/v1/models -H "Authorization: Bearer <token>"
```

Las direcciones `10.0.0.x` son de ejemplo (`RFC 1918`). Sustitúyelas por las de
tu red.
