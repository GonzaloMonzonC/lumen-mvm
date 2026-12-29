# Manual del MVM

Generado desde el código por `tools/manual_mvm.py`. **No editar a mano.**

Cada entrada lleva el número de usos medido en las rutinas del repo, ejemplos literales del fuente con `fichero:línea`, y las frases de la documentación que la mencionan. Nada está redactado por un modelo: lo que no aparece en el repo, no está aquí.

## Índice

**Cobertura: 49 de 50 símbolos con semántica escrita.** Los demás solo tienen usos y ejemplos: se marcan con un aviso porque la explicación no existe en el repositorio, y inventarla sería peor que dejarla pendiente.

- [`$G`](#g) — intrinseca, 914 usos
- [`$L`](#l) — intrinseca, 270 usos
- [`$P`](#p) — intrinseca, 250 usos
- [`$E`](#e) — intrinseca, 250 usos
- [`$F`](#f) — intrinseca, 232 usos
- [`$C`](#c) — intrinseca, 208 usos
- [`$O`](#o) — intrinseca, 108 usos
- [`$TR`](#tr) — intrinseca, 74 usos
- [`$H`](#h) — intrinseca, 73 usos
- [`$S`](#s) — intrinseca, 52 usos
- [`$D`](#d) — intrinseca, 52 usos
- [`$A`](#a) — intrinseca, 7 usos
- [`$DEVICE("llm:call")`](#devicellmcall) — device, 102 usos
- [`$DEVICE("llm:probe")`](#devicellmprobe) — device, 15 usos
- [`$DEVICE("mcp:call")`](#devicemcpcall) — device, 15 usos
- [`$DEVICE("http:get")`](#devicehttpget) — device, 14 usos
- [`$DEVICE("llm:lat")`](#devicellmlat) — device, 8 usos
- [`$DEVICE("llm:fork")`](#devicellmfork) — device, 6 usos
- [`$DEVICE("llm:await")`](#devicellmawait) — device, 6 usos
- [`$DEVICE("http:post")`](#devicehttppost) — device, 5 usos
- [`$DEVICE("rag:query")`](#deviceragquery) — device, 3 usos
- [`$DEVICE("sys:top")`](#devicesystop) — device, 3 usos
- [`$DEVICE("ddp:pull")`](#deviceddppull) — device, 2 usos
- [`$DEVICE("rag:index:stats")`](#deviceragindexstats) — device, 2 usos
- [`$DEVICE("zroutines:save")`](#devicezroutinessave) — device, 2 usos
- [`$DEVICE("ssh:exec")`](#devicesshexec) — device, 2 usos
- [`$DEVICE("pdb:censo")`](#devicepdbcenso) — device, 1 usos
- [`$DEVICE("ddp:agent")`](#deviceddpagent) — device, 1 usos
- [`$DEVICE("ddp:cache")`](#deviceddpcache) — device, 1 usos
- [`$DEVICE("ddp:push")`](#deviceddppush) — device, 1 usos
- [`$DEVICE("ddp:health")`](#deviceddphealth) — device, 1 usos
- [`$DEVICE("llm:free")`](#devicellmfree) — device, 1 usos
- [`$DEVICE("rag:stats")`](#deviceragstats) — device, 1 usos
- [`$DEVICE("spawn:run")`](#devicespawnrun) — device, 1 usos
- [`$DEVICE("mcp:list")`](#devicemcplist) — device, 1 usos
- [`$DEVICE("mcp:ping")`](#devicemcpping) — device, 1 usos
- [`$DEVICE("mcp:tools")`](#devicemcptools) — device, 1 usos
- [`$DEVICE("mcp:run")`](#devicemcprun) — device, 1 usos
- [`$DEVICE("ext:call")`](#deviceextcall) — device, 0 usos
- [`$DEVICE("ext:info")`](#deviceextinfo) — device, 0 usos
- [`$DEVICE("ext:list")`](#deviceextlist) — device, 0 usos
- [`$DEVICE("file:leer")`](#devicefileleer) — device, 0 usos
- [`$DEVICE("json:del")`](#devicejsondel) — device, 0 usos
- [`$DEVICE("json:set")`](#devicejsonset) — device, 0 usos
- [`$DEVICE("pdb:json")`](#devicepdbjson) — device, 0 usos
- [`$DEVICE("pdb:jsonarr")`](#devicepdbjsonarr) — device, 0 usos
- [`$DEVICE("pdb:jsonv")`](#devicepdbjsonv) — device, 0 usos
- [`$DEVICE("py:call")`](#devicepycall) — device, 0 usos
- [`$DEVICE("py:status")`](#devicepystatus) — device, 0 usos
- [`$DEVICE("shell:exec")`](#deviceshellexec) — device, 0 usos

---

## `$G`

**Intrinseca del nodo** · 914 usos en las rutinas del repo.

**Qué hace.** Lee un global y devuelve un **valor por defecto** si no existe.

*`$G(^CONFIG("x"),0)`. 40 usos*

```m
%ADMIN.m:14  S R=R_"<title>panel · "_$G(^SYSINFO("nodo"))_"</title><style>"
%ADMIN.m:32  S R=R_"<h1>Panel del <b>foro</b></h1><p class=""s"">nodo <span class=""n"">"_$G(^SYSINFO("nodo"))_"</span> · lo que este nodo sirve</p>"
%ADMIN.m:39  S REDS=$G(^FORO("redes","_lista")),TODAS=""
```

> S q=$G(^HTTP($1,"req","query"))

## `$L`

**Intrinseca del nodo** · 270 usos en las rutinas del repo.

**Qué hace.** **Longitud**: de una cadena, o número de elementos de una lista.

*`$L(txt)` / `$L(lista,",")`*

```m
%ADMIN.m:40  F I=1:1:$L(REDS,",") S RED=$P(REDS,",",I) I RED'="" S V=$G(^FORO("red",RED,"salas","_lista")) F J=1:1:$L(V,",") S S=$P(V,",",J) I S'="" S TODAS=TODAS_
%ADMIN.m:42  F I=1:1:$L(TODAS,",") S V=$P(TODAS,",",I) I V'="" S S=$P(V,":",1),RED=$P(V,":",2),ULT=+$G(^FORO("sala",S,"ult")),N=N+1,R=R_"<div class=""r""><span cla
%ADMIN.m:48  F I=1:1:$L(V,",") S S=$P(V,",",I) I S'="" S R=R_"<div class=""r""><span class=""k""><span class=""n"">"_S_"</span></span><span class=""v"">%"_$G(^RUTA
```

## `$P`

**Intrinseca del nodo** · 250 usos en las rutinas del repo.

**Qué hace.** Devuelve un **trozo** entre separadores: `$P(h,",",2)`.

```m
%ADMIN.m:11  S AH=($P($H,",",1)-47117)*86400+$P($H,",",2)
%AG.m:38  I $P(V,P1,1)=V Q V
%AG.m:41  S tp=$P($P(V,P1,2),$C(34),1)
```

> I i>0 S horas=+$P($E(q,i,999),"&",1)

## `$E`

**Intrinseca del nodo** · 250 usos en las rutinas del repo.

**Qué hace.** **Extrae** una subcadena por posición: `$E(txt,1,9)`.

```m
%ARB.m:27  .. I $E(r,1,9)="LLM_ERROR" S lr=-1
%ARB.m:30  ... I lr=-1 W "  X ",id,": ",$E(r,1,60),!
%ARB.m:44  .. I $E(r,1,9)="LLM_ERROR" S lr=-1
```

> I i>0 S horas=+$P($E(q,i,999),"&",1)

## `$F`

**Intrinseca del nodo** · 232 usos en las rutinas del repo.

**Qué hace.** **Busca** una subcadena y devuelve su posición; `0` si no está.

*`I $F(T,"LMDB")>0`. 225 usos*

```m
%ARB.m:16  I $F(fase,"A")>0 D COLA^%ARB(root,max)
%ARB.m:17  I $F(fase,"A")>0 S ^ARBX("_ok")=0,^ARBX("_sk")=0
%ARB.m:18  I $F(fase,"A")>0 S na=+$G(^ARBX("_n")) F i=1:1:na D
```

> S horas=0,i=$F(q,"horas=")

## `$C`

**Intrinseca del nodo** · 208 usos en las rutinas del repo.

**Qué hace.** **Carácter** a partir de su código.

```m
%ADMIN.m:6  ; bloque, comillas con $C(34) o dobles, lineas cortas, todo inicializado.
%AG.m:37  S P1=$C(34)_"tipo"_$C(34)_":"_$C(34)
%AG.m:39  S P2=$C(34)_"mode"_$C(34)_":"_$C(34)
```

> Construir las cadenas con `$C(34)` en vez de comillas escapadas:

## `$O`

**Intrinseca del nodo** · 108 usos en las rutinas del repo.

**Qué hace.** Devuelve el **siguiente subíndice** de un global (o el anterior con `-1`).

*Recorrido: `S k=$O(^X(k)) Q:k=""`. 96 usos medidos*

```m
%ADMIN.m:35  F  S N=$O(^FORO("presencia",N)) Q:N=""  S T=+$G(^FORO("presencia",N,"ts")),K=+$G(^FORO("presencia",N,"ttl")) S:K<1 K=120 I T>0,AH-T<=K S H=H+1,R=R_"<d
%AG.m:8  F  S k=$O(^AGENTES("routing",k)) Q:k=""  D
%AG.m:15  F  S k=$O(^AGENTES("routing",k)) Q:k=""  D
```

> - `$O` en modo directo: **~15,5 ms/fila** en la NAS (1.000 filas = 15,5 s).

## `$TR`

**Intrinseca del nodo** · 74 usos en las rutinas del repo.

**Qué hace.** **Traduce** caracteres uno a uno (no subcadenas).

```m
%B4SEED.m:25  ; rompe el parser (pitfall #12), y usar "{}" como marca NO vale: $TR sustituye
%CONF.m:39  D T^%CONF("$TR(abc,b,-)",$TR("abc","b","-"),"a-c")
%FARO.m:44  S TX=$TR(TX,$C(92),"")
```

## `$H`

**Intrinseca del nodo** · 73 usos en las rutinas del repo.

**Qué hace.** **Fecha y hora** interna del sistema (horolog).

*`$P($H,",",2)` = segundos del día*

```m
%ADMIN.m:9  ; $H son DIAS desde 1840-12-31; los ts de ^FORO son epoch Unix (los escribe el
%DOCTOR.m:40  S ^DOCTOR("hora")=$H
%DOCTOR.m:43  S ^SALUD($H,"doctor")=VER_" | "_$E(RAZON,2,200)_" | "_LINEA
```

> - **`$H` no es epoch**: son días desde 1840-12-31, y los `ts` que escribe el…

## `$S`

**Intrinseca del nodo** · 52 usos en las rutinas del repo.

**Qué hace.** **Select**: devuelve el valor del primer par condición:valor que se cumpla.

```m
%ARB.m:92  . S C2=CAM_$S(CAM="":"",1:">")_k
%ARB.m:111  . S C2=CAM_$S(CAM="":"",1:">")_k
%FOROUI.m:25  I SID="",$$QP^%FOROUI("sala")'="" S SID=$$QP^%FOROUI("sala"),ACC=$S($G(^FORO("sala",SID,"clave_hash"))="":"1",1:"0")
```

## `$D`

**Intrinseca del nodo** · 52 usos en las rutinas del repo.

**Qué hace.** Dice si un nodo **existe**: `0` no existe, `1` existe sin descendientes, **`10` si tiene descendientes**.

*Comprobar `!= 0`, no `= 1` (bug real corregido el 8-dic-2026)*

```m
%B5SEED.m:25  I $D(^LCOG("b5","t",2,"q")) W "B5SEED: ya sembrada",! Q
%CANON.m:7  W "$D(1)=",$D(^T(1))," $D(""1"")=",$D(^T("1"))," val=",$G(^T(1)),!
%CANON.m:11  W "$D(14)=",$D(^T(14))," val=",$G(^T(14)),!
```

> `has_value`/`has_children` reales → **`$D` exacto** sin segunda llamada.

## `$A`

**Intrinseca del nodo** · 7 usos en las rutinas del repo.

**Qué hace.** **Código** numérico de un carácter.

```m
%JEV.m:50  S JY=0 F  S JY=JY+1 Q:JY>12  Q:$A($E(JV,1,1))>45
%LAPL.m:112  . S b=$A($E(s,i,i))
%ML.m:24  S j=0 F  S j=j+1 Q:j>12  Q:$A($E(v,1,1))>47
```

## `$DEVICE("llm:call")`

**Device del nodo** · 102 usos en las rutinas del repo.

**Qué hace.** Llama al modelo del nodo con un prompt. **Cede el turno**: la MVM reejecuta el programa.

*Por eso las rutinas que lo usan deben ser idempotentes*

```m
%ARB.m:25  .. S r=$DEVICE("llm:call",pr,"","deepseek","deepseek-flash")
%ARB.m:42  .. S r=$DEVICE("llm:call",pr,"","deepseek","deepseek-flash")
%DIAG.m:8  S r=$DEVICE("llm:call",pr,"","deepseek","deepseek-flash")
```

> `ddp:push`/`%DS`, `http:get` (LAN + Jina), `llm:call` y escala (2.000 filas +…

## `$DEVICE("llm:probe")`

**Device del nodo** · 15 usos en las rutinas del repo.

**Qué hace.** Comprueba un proveedor y modelo con un prompt mínimo, sin gastar una respuesta completa.

*Devuelve latencia y si responde*

```m
%B4SEED.m:21  ;   Ahora la sonda es: $DEVICE("llm:probe",PROV,MODELO,PROMPT,TOOLS_JSON)
%LEVAL.m:114  . . S b4=$DEVICE("llm:probe",m,"¿Qué hora es? Usa la herramienta get_time.")
%LV3.m:38  S r=$DEVICE("llm:probe",mod,"¿Qué hora es? Usa la herramienta get_time.")
```

## `$DEVICE("mcp:call")`

**Device del nodo** · 15 usos en las rutinas del repo.

**Qué hace.** Llama a una herramienta de otro nodo. **No firma**.

*Para ejecución remota usar `mcp:run`*

```m
%FORO.m:11  S RES=$DEVICE("mcp:call",FARO,TOOL,ARGS)
%FORO.m:35  S RES=$DEVICE("mcp:call",FARO,"foro_presencia",CUERPO)
COLAB1.m:12  S resp=$DEVICE("mcp:call","asus","llm_chat","{""prompt"":"""_preg_"""}")
```

> - La firma de flota en `mcp:call` está en implementación; hasta que esté, esa…

## `$DEVICE("http:get")`

**Device del nodo** · 14 usos en las rutinas del repo.

**Qué hace.** Petición HTTP GET con cabeceras; devuelve el cuerpo.

*10 usos*

```m
%FARO.m:41  S HD=$DEVICE("http:get",FARO_"/flota",TOK)
%FARO.m:62  S HD=$DEVICE("http:get",URL_"/health","")
%LATIDO.m:16  S R=$DEVICE("http:get",U_"/foro.json?desde="_C)
```

> `ddp:push`/`%DS`, `http:get` (LAN + Jina), `llm:call` y escala (2.000 filas +…

## `$DEVICE("llm:lat")`

**Device del nodo** · 8 usos en las rutinas del repo.

**Qué hace.** Latencia de la última llamada: `net_ms\

*total_ms`. `net` es **solo** el HTTP.*

```m
%LEVAL.m:9  ;   $DEVICE("llm:lat",id) → "net_ms|total_ms" (net = SOLO el HTTP, medido DESPUÉS del
%LEVAL.m:88  . . S ltb=$DEVICE("llm:lat",idb)
%LEVAL.m:103  . . S q2=$DEVICE("llm:lat",id2)
```

> **`llm:lat` — la latencia, desglosada.** En vez de «tardó 2,5 segundos», dice…

## `$DEVICE("llm:fork")`

**Device del nodo** · 6 usos en las rutinas del repo.

**Qué hace.** Lanza una llamada y devuelve un **id** en vez de esperar.

*Se recoge con `llm:await`*

```m
%LEVAL.m:86  . . S idb=$DEVICE("llm:fork","responde solo: ok","",prov,mm)
%LEVAL.m:98  . . S id2=$DEVICE("llm:fork","(a) 7*6= (b) en cinco palabras, qué es una ciudad de libros","",prov,mm)
%LEVAL.m:99  . . S id3=$DEVICE("llm:fork","¿Qué imprime exactamente este código Python: print('hola'[::-1])? Responde solo el resultado.","",prov,mm)
```

> **`llm:fork` + `ll

## `$DEVICE("llm:await")`

**Device del nodo** · 6 usos en las rutinas del repo.

**Qué hace.** Espera el resultado de un `llm:fork` por su id.

*Sin él, `fork` no sirve de nada*

```m
%LEVAL.m:87  . . S r1=$DEVICE("llm:await",idb)
%LEVAL.m:102  . . S r2=$DEVICE("llm:await",id2)
%LEVAL.m:104  . . S r3=$DEVICE("llm:await",id3)
```

> **`llm:fork` + `llm:await` — el LLM no bloquea.** El agente **lanza** la llamada y…

## `$DEVICE("http:post")`

**Device del nodo** · 5 usos en las rutinas del repo.

**Qué hace.** Petición HTTP POST con cuerpo JSON y cabeceras.

*4 usos*

```m
%FARO.m:29  S RES=$DEVICE("http:post",FARO_"/flota/registro",CUERPO,TOK)
%JEV.m:42  S JR=$DEVICE("http:post",JU,JBD,JHD)
%LAPL.m:178  S pr2=$DEVICE("http:post",ru,body,ph)
```

> - Las cabeceras de `http:post`/`http:get` van en **JSON**, no como una cadena…

## `$DEVICE("rag:query")`

**Device del nodo** · 3 usos en las rutinas del repo.

**Qué hace.** Busca en el corpus del nodo y devuelve los trozos con su `[id]`.

*Acepta umbral y modo diagnóstico*

```m
%RAG.m:12  S CTX=$DEVICE("rag:query",P,NSP,KK,FF,MS)
MCPRAG.m:12  S ^MCPOUT("a")=$DEVICE("rag:query",Q,"RAG",4,"",MS)
```

> (léxico top-N ∪ semántico top-M) en `rag:query`.

## `$DEVICE("sys:top")`

**Device del nodo** · 3 usos en las rutinas del repo.

**Qué hace.** Foto del proceso y del sistema (CPU, memoria, uptime) más globales del nodo.

*Es la fuente de `/health`*

```m
%SS.m:2  ; Fuentes: $DEVICE("sys:top") (proceso/OS) + globals del nodo.
%SS.m:4  S F=$DEVICE("sys:top")_";"
%WD.m:7  S F=$DEVICE("sys:top")_";"
```

> - **`sys:top`** (core, `host.rs`): `$DEVICE("sys:top")` → `pid/uptime_s/rss_kb/hwm_kb/…

## `$DEVICE("ddp:pull")`

**Device del nodo** · 2 usos en las rutinas del repo.

**Qué hace.** Trae los cambios de un espacio de nombres desde el hub DDP.

*El par se declara en `^CONFIG("mount",NS)`*

```m
%AG.m:34  W "  ",$DEVICE("ddp:pull","AGENTES"),!
%DS.m:11  W $DEVICE("ddp:pull",NS),!
```

> `$DEVICE("ddp:health"/"ddp:pull"/"ddp:push")` implementado en el host del core…

## `$DEVICE("rag:index:stats")`

**Device del nodo** · 2 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
%DOCTOR.m:12  ; Se lee de $DEVICE("rag:index:stats") — NO de "rag:stats": ese otro device
%DOCTOR.m:20  S F=$DEVICE("rag:index:stats")_";"
```

> W $DEVICE("rag:index:stats")

## `$DEVICE("zroutines:save")`

**Device del nodo** · 2 usos en las rutinas del repo.

**Qué hace.** Guarda las rutinas del nodo en un fichero.

*Es lo que permite llevarse el código*

```m
%SELF.m:58  S z=$DEVICE("zroutines:save",nom,nom)
%Z.m:19  W $DEVICE("zroutines:save",N,D),!
```

> `X` del código copiado a un global, en el hijo, sin `zroutines:save`).

## `$DEVICE("ssh:exec")`

**Device del nodo** · 2 usos en las rutinas del repo.

**Qué hace.** Ejecuta un comando en otra máquina por SSH.

*Credenciales fuera del corpus*

```m
%SH.m:4  W $DEVICE("ssh:exec",DEST,CMD),!
%SH.m:7  W $DEVICE("ssh:exec","localhost","uptime"),!
```

> `$DEVICE("ssh:exec","user@host","comando",[timeout_s])` spawnea el cliente…

## `$DEVICE("pdb:censo")`

**Device del nodo** · 1 usos en las rutinas del repo.

**Qué hace.** Censo de la base en solo agregados: espacios, claves, profundidad, bytes.

*Los espacios de sistema no publican sus claves*

```m
%AUDITA.m:9  S C=$DEVICE("pdb:censo"),ND=0,DR=0,OK=0
```

> ./lumen-mvm -p nodo.db --ro -e 'W $DEVICE("pdb:censo"),!'…

## `$DEVICE("ddp:agent")`

**Device del nodo** · 1 usos en las rutinas del repo.

**Qué hace.** Envía un mensaje a otro agente por DDP.

```m
%AV.m:8  W $DEVICE("ddp:agent",SLUG,MSG,"mvm-nas"),!
```

> `%AV` (voz prestada: `$DEVICE("ddp:agent")` → `POST /ddp/agent/chat` del hub…

## `$DEVICE("ddp:cache")`

**Device del nodo** · 1 usos en las rutinas del repo.

**Qué hace.** Estado de la caché DDP local.

```m
%DM.m:12  W "cache: ",$DEVICE("ddp:cache"),!
```

> `D ^%DM("NS",0)` desmonta. `$DEVICE("ddp:cache")` = stats; `...,"clear"` limpia.

## `$DEVICE("ddp:push")`

**Device del nodo** · 1 usos en las rutinas del repo.

**Qué hace.** Empuja los cambios de un espacio de nombres al hub.

```m
%DS.m:7  W $DEVICE("ddp:push",NS),!
```

> `$DEVICE("ddp:health"/"ddp:pull"/"ddp:push")` implementado en el host del core…

## `$DEVICE("ddp:health")`

**Device del nodo** · 1 usos en las rutinas del repo.

**Qué hace.** Estado del enlace DDP: alcanzable, versión, desfase.

```m
%DS.m:19  W "health: ",$DEVICE("ddp:health"),!
```

> `$DEVICE("ddp:health"/"ddp:pull"/"ddp:push")` implementado en el host del core…

## `$DEVICE("llm:free")`

**Device del nodo** · 1 usos en las rutinas del repo.

**Qué hace.** Pide a la cadena de modelos gratuitos una respuesta.

*Sin `OPENROUTER_API_KEY` la cadena falla*

```m
%LDISC.m:6  S l=$DEVICE("llm:free",u)
```

## `$DEVICE("rag:stats")`

**Device del nodo** · 1 usos en las rutinas del repo.

**Qué hace.** Cuántos documentos y caracteres tiene el corpus del nodo.

*`docs=N;chars=M`*

```m
%RAG.m:28  W "  ",$DEVICE("rag:stats"),!
```

> devuelve líneas `— [id] (s=…) texto`. `rag:stats` → `docs=N;chars=M`.

## `$DEVICE("spawn:run")`

**Device del nodo** · 1 usos en las rutinas del repo.

**Qué hace.** Ejecuta un comando o script en un **proceso hijo** con tope de tiempo; si cuelga, la salida empieza por `TIMEOUT`.

*Es el sandbox que ya usa ``%SELF` para probar código generado (18-sep)*

> 4. PRUEBA   en un PROCESO HIJO con tope de tiempo ($DEVICE("spawn:run"))

## `$DEVICE("mcp:list")`

**Device del nodo** · 1 usos en las rutinas del repo.

**Qué hace.** Lista los pares MCP registrados en `^SYS("MCP",…)`.

```m
MCPENTRENODOS.m:31  W "lista  : ",$DEVICE("mcp:list"),!
```

## `$DEVICE("mcp:ping")`

**Device del nodo** · 1 usos en las rutinas del repo.

**Qué hace.** Comprueba que un par responde.

```m
MCPENTRENODOS.m:34  W "ping   : ",$DEVICE("mcp:ping",par),!
```

## `$DEVICE("mcp:tools")`

**Device del nodo** · 1 usos en las rutinas del repo.

**Qué hace.** Lista las herramientas que expone un par.

```m
MCPENTRENODOS.m:35  W "tools  : ",$DEVICE("mcp:tools",par),!
```

## `$DEVICE("mcp:run")`

**Device del nodo** · 1 usos en las rutinas del repo.

**Qué hace.** Ejecuta una rutina `MCP*` en otro nodo con **firma** ed25519, `^FLOTA` y `seq` contra replay.

*Devolverá evidencia, no respuestas largas: cede el turno*

```m
MCPHOLA.m:2  ; La llama otro nodo con $DEVICE("mcp:run", "neferu", "MCPHOLA")
```

## `$DEVICE("ext:call")`

**Device del nodo** · 0 usos en las rutinas del repo.

**Qué hace.** Llama a una funcion de una **libreria nativa** C/C++: `$DEVICE("ext:call","lib:fun",args...)`.

*Allowlist `^CONFIG("ext_allow")`; sin ella, deshabilitado*

## `$DEVICE("ext:info")`

**Device del nodo** · 0 usos en las rutinas del repo.

**Qué hace.** Librerias nativas cargadas.

## `$DEVICE("ext:list")`

**Device del nodo** · 0 usos en las rutinas del repo.

**Qué hace.** Manifiesto de una libreria nativa (que funciones expone).

## `$DEVICE("file:leer")`

**Device del nodo** · 0 usos en las rutinas del repo.

**Qué hace.** Lee un fichero (`exists`, `size`, `leer`, `leer_json`, `escribir`, `append`, `borrar`, `listar`).

*El puente para pasar arrays grandes al device gpu*

## `$DEVICE("json:del")`

**Device del nodo** · 0 usos en las rutinas del repo.

**Qué hace.** Quita un campo de un JSON (lo deja en `null`).

## `$DEVICE("json:set")`

**Device del nodo** · 0 usos en las rutinas del repo.

**Qué hace.** Pone un campo en un JSON y devuelve el JSON nuevo; ruta con puntos/indices (`"a.b[2]"`).

*No crea arrays; el indice debe existir*

## `$DEVICE("pdb:json")`

**Device del nodo** · 0 usos en las rutinas del repo.

**Qué hace.** Lee un global y lo devuelve como JSON **escapado por Rust**. Con `"crudo"` al final, sin escapar.

*En M no hay forma de escapar bien (`$TR` es 1-a-1)*

## `$DEVICE("pdb:jsonarr")`

**Device del nodo** · 0 usos en las rutinas del repo.

**Qué hace.** Dump de `^NS(i,n)` como array JSON.

## `$DEVICE("pdb:jsonv")`

**Device del nodo** · 0 usos en las rutinas del repo.

**Qué hace.** Lee un global como valor JSON (num/bool) sin escapar.

## `$DEVICE("py:call")`

**Device del nodo** · 0 usos en las rutinas del repo.

**Qué hace.** Llama a un **Python caliente** por tarjeta (proceso reutilizado, LUMEN SHM): `$DEVICE("py:call",tarjeta,metodo,query,cuerpo,[timeout])`.

*El proceso se reutiliza (no arranca por peticion); tarjeta en `^CONFIG("py_call")`*

## `$DEVICE("py:status")`

**Device del nodo** · 0 usos en las rutinas del repo.

**Qué hace.** Estado de las tarjetas `py:call` (procesos vivos).

## `$DEVICE("shell:exec")`

**Device del nodo** · 0 usos en las rutinas del repo.

**Qué hace.** Ejecuta un **binario del sistema** (allowlist `^CONFIG("shell_allow")`), con timeout en segundos; el arg `@stdin` va por STDIN.

*1,32 s por llamada (arranca Python cada vez) -> usar `py:call` en caliente*

