# Manual del MVM

Generado desde el código por `tools/manual_mvm.py`. **No editar a mano.**

Cada entrada lleva el número de usos medido en las rutinas del repo, ejemplos literales del fuente con `fichero:línea`, y las frases de la documentación que la mencionan. Nada está redactado por un modelo: lo que no aparece en el repo, no está aquí.

## Índice

**Cobertura: 15 de 39 símbolos con semántica escrita.** Los demás solo tienen usos y ejemplos: se marcan con un aviso porque la explicación no existe en el repositorio, y inventarla sería peor que dejarla pendiente.

- [`$G`](#g) — intrinseca, 819 usos
- [`$L`](#l) — intrinseca, 246 usos
- [`$E`](#e) — intrinseca, 227 usos
- [`$F`](#f) — intrinseca, 225 usos
- [`$P`](#p) — intrinseca, 192 usos
- [`$C`](#c) — intrinseca, 183 usos
- [`$O`](#o) — intrinseca, 96 usos
- [`$TR`](#tr) — intrinseca, 66 usos
- [`$H`](#h) — intrinseca, 57 usos
- [`$D`](#d) — intrinseca, 40 usos
- [`$S`](#s) — intrinseca, 38 usos
- [`$V`](#v) — intrinseca, 17 usos
- [`$A`](#a) — intrinseca, 7 usos
- [`$EXT`](#ext) — intrinseca, 2 usos
- [`$DEVICE("llm:call")`](#devicellmcall) — device, 102 usos
- [`$DEVICE("llm:probe")`](#devicellmprobe) — device, 15 usos
- [`$DEVICE("mcp:call")`](#devicemcpcall) — device, 13 usos
- [`$DEVICE("http:get")`](#devicehttpget) — device, 10 usos
- [`$DEVICE("llm:lat")`](#devicellmlat) — device, 8 usos
- [`$DEVICE("llm:fork")`](#devicellmfork) — device, 6 usos
- [`$DEVICE("llm:await")`](#devicellmawait) — device, 6 usos
- [`$DEVICE("http:post")`](#devicehttppost) — device, 4 usos
- [`$DEVICE("rag:query")`](#deviceragquery) — device, 3 usos
- [`$DEVICE("sys:top")`](#devicesystop) — device, 3 usos
- [`$DEVICE("ddp:pull")`](#deviceddppull) — device, 2 usos
- [`$DEVICE("zroutines:save")`](#devicezroutinessave) — device, 2 usos
- [`$DEVICE("ssh:exec")`](#devicesshexec) — device, 2 usos
- [`$DEVICE("ddp:agent")`](#deviceddpagent) — device, 1 usos
- [`$DEVICE("ddp:cache")`](#deviceddpcache) — device, 1 usos
- [`$DEVICE("ddp:push")`](#deviceddppush) — device, 1 usos
- [`$DEVICE("ddp:health")`](#deviceddphealth) — device, 1 usos
- [`$DEVICE("llm:")`](#devicellm) — device, 1 usos
- [`$DEVICE("llm:free")`](#devicellmfree) — device, 1 usos
- [`$DEVICE("rag:stats")`](#deviceragstats) — device, 1 usos
- [`$DEVICE("spawn:run")`](#devicespawnrun) — device, 1 usos
- [`$DEVICE("mcp:list")`](#devicemcplist) — device, 1 usos
- [`$DEVICE("mcp:ping")`](#devicemcpping) — device, 1 usos
- [`$DEVICE("mcp:tools")`](#devicemcptools) — device, 1 usos
- [`$DEVICE("mcp:run")`](#devicemcprun) — device, 1 usos

---

## `$G`

**Intrinseca del nodo** · 819 usos en las rutinas del repo.

**Qué hace.** Lee un global y devuelve un **valor por defecto** si no existe.

*`$G(^CONFIG("x"),0)`. 40 usos*

```m
%AG.m:2  I $G(NS)="R" D REFRESCA^%AG Q
%AG.m:5  W "===== AGENTES — ",$G(^SYSINFO("nodo"))," =====",!
%AG.m:9  . S v=$G(^AGENTES("routing",k))
```

> - **Refs DDP (montajes)**: `^CONFIG("mount",NS)=NS_remoto` → `$G/$O/$D` del ns se / - **Verificado end-to-end (x86↔hub)**: `$G("niche_4","name")` = «Consola MVM»

## `$L`

**Intrinseca del nodo** · 246 usos en las rutinas del repo.

**Qué hace.** **Longitud**: de una cadena, o número de elementos de una lista.

*`$L(txt)` / `$L(lista,",")`*

```m
%ARB.m:26  .. S lr=$L(r)
%ARB.m:43  .. S lr=$L(r)
%ARB.m:94  . I $E(R,$L(R))=")" S RC=$E(R,1,$L(R)-1)_","_$C(34)_k_$C(34)_")"
```

> - **Quircs M-Light cazados** (para futuras rutinas): `$L(str,",")` devuelve / - [`$L`](#l) — intrinseca, 246 usos

## `$E`

**Intrinseca del nodo** · 227 usos en las rutinas del repo.

**Qué hace.** **Extrae** una subcadena por posición: `$E(txt,1,9)`.

*227 usos*

```m
%ARB.m:27  .. I $E(r,1,9)="LLM_ERROR" S lr=-1
%ARB.m:30  ... I lr=-1 W "  X ",id,": ",$E(r,1,60),!
%ARB.m:31  .. I lr>=5 S ^KNO(id)=r,^ARBX("_ok")=+$G(^ARBX("_ok"))+1 W "  + ",id," = ",$E(r,1,64),!
```

> - [`$E`](#e) — intrinseca, 227 usos / %ARB.m:94  . I $E(R,$L(R))=")" S RC=$E(R,1,$L(R)-1)_","_$C(34)_k_$C(34)_")"

## `$F`

**Intrinseca del nodo** · 225 usos en las rutinas del repo.

**Qué hace.** **Busca** una subcadena y devuelve su posición; `0` si no está.

*`I $F(T,"LMDB")>0`. 225 usos*

```m
%ARB.m:16  I $F(fase,"A")>0 D COLA^%ARB(root,max)
%ARB.m:17  I $F(fase,"A")>0 S ^ARBX("_ok")=0,^ARBX("_sk")=0
%ARB.m:18  I $F(fase,"A")>0 S na=+$G(^ARBX("_n")) F i=1:1:na D
```

> - [`$F`](#f) — intrinseca, 225 usos / *`I $F(T,"LMDB")>0`. 225 usos*

## `$P`

**Intrinseca del nodo** · 192 usos en las rutinas del repo.

**Qué hace.** Devuelve un **trozo** entre separadores: `$P(h,",",2)`.

*192 usos*

```m
%AG.m:38  I $P(V,P1,1)=V Q V
%AG.m:41  S tp=$P($P(V,P1,2),$C(34),1)
%AG.m:41  S tp=$P($P(V,P1,2),$C(34),1)
```

> longitud, no piezas; `$P` fuera de rango **repite** la última pieza (no / DDP, router y agentes. **Quirk cazado**: `$P` de M-Light devuelve el string ENTERO

## `$C`

**Intrinseca del nodo** · 183 usos en las rutinas del repo.

**Qué hace.** **Carácter** a partir de su código.

*183 usos*

```m
%AG.m:37  S P1=$C(34)_"tipo"_$C(34)_":"_$C(34)
%AG.m:37  S P1=$C(34)_"tipo"_$C(34)_":"_$C(34)
%AG.m:37  S P1=$C(34)_"tipo"_$C(34)_":"_$C(34)
```

> - [`$C`](#c) — intrinseca, 183 usos / %AG.m:41  S tp=$P($P(V,P1,2),$C(34),1)

## `$O`

**Intrinseca del nodo** · 96 usos en las rutinas del repo.

**Qué hace.** Devuelve el **siguiente subíndice** de un global (o el anterior con `-1`).

*Recorrido: `S k=$O(^X(k)) Q:k=""`. 96 usos medidos*

```m
%AG.m:8  F  S k=$O(^AGENTES("routing",k)) Q:k=""  D
%AG.m:15  F  S k=$O(^AGENTES("routing",k)) Q:k=""  D
%ARB.m:49  I $F(fase,"C")>0 S k="",c=0,kl="" F  S k=$O(^KNO(k)) Q:k=""  D
```

> - `$O` en modo directo: **~15,5 ms/fila** en la NAS (1.000 filas = 15,5 s). / - **Refs DDP (montajes)**: `^CONFIG("mount",NS)=NS_remoto` → `$G/$O/$D` del ns se

## `$TR`

**Intrinseca del nodo** · 66 usos en las rutinas del repo.

**Qué hace.** **Traduce** caracteres uno a uno (no subcadenas).

*66 usos*

```m
%B4SEED.m:25  ; rompe el parser (pitfall #12), y usar "{}" como marca NO vale: $TR sustituye
%CONF.m:39  D T^%CONF("$TR(abc,b,-)",$TR("abc","b","-"),"a-c")
%CONF.m:39  D T^%CONF("$TR(abc,b,-)",$TR("abc","b","-"),"a-c")
```

> - [`$TR`](#tr) — intrinseca, 66 usos / > - [`$F`](#f) — intrinseca, 225 usos / > - **Quircs M-Light cazados** (para futuras rutinas): `$L(str,",")`

## `$H`

**Intrinseca del nodo** · 57 usos en las rutinas del repo.

**Qué hace.** **Fecha y hora** interna del sistema (horolog).

*`$P($H,",",2)` = segundos del día*

```m
%F4.m:28  S ^PERSONALITY(P,"creado")=$H
%F5.m:49  S ^PERSONALITY(P,"creado")=$H
%HB.m:3  S ^TNODO("corazon","latido")=$H
```

> - [`$H`](#h) — intrinseca, 57 usos / *`$P($H,",",2)` = segundos del día*

## `$D`

**Intrinseca del nodo** · 40 usos en las rutinas del repo.

**Qué hace.** Dice si un nodo **existe**: `0` no existe, `1` existe sin descendientes, **`10` si tiene descendientes**.

*Comprobar `!= 0`, no `= 1` (bug real corregido el 8-dic-2026)*

```m
%B5SEED.m:25  I $D(^LCOG("b5","t",2,"q")) W "B5SEED: ya sembrada",! Q
%CONF.m:26  ; ---------- $G / $D ----------
%CONF.m:32  D T^%CONF("$D(nx)=0",$D(^ZZT(9)),0)
```

> - **Refs DDP (montajes)**: `^CONFIG("mount",NS)=NS_remoto` → `$G/$O/$D` del ns se / nada a la PDB local. `%DM` + `$DEVICE("ddp:cache")`. `$D` exacto (10/11) con

## `$S`

**Intrinseca del nodo** · 38 usos en las rutinas del repo.

**Qué hace.** **Select**: devuelve el valor del primer par condición:valor que se cumpla.

*38 usos*

```m
%ARB.m:92  . S C2=CAM_$S(CAM="":"",1:">")_k
%ARB.m:111  . S C2=CAM_$S(CAM="":"",1:">")_k
%JEV.m:27  F  S JJY=JJY+1 Q:JJY>JNP  S JPC=$P(JSTA,JBS,JJY),JJN=$S(JJY>1:JJN_JBS_JBS_JPC,1:JPC)
```

> - [`$S`](#s) — intrinseca, 38 usos / > - [`$F`](#f) — intrinseca, 225 usos / > - **Quircs M-Light cazados** (para futuras rutinas): `$L(str,",")` devuelve / - ~70% de la sintaxis MSM

## `$V`

**Intrinseca del nodo** · 17 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
%SS.m:9  W "  pid ....... ",$$V^%SS("pid"),"   uptime: ",$$V^%SS("uptime_s")," s",!
%SS.m:9  W "  pid ....... ",$$V^%SS("pid"),"   uptime: ",$$V^%SS("uptime_s")," s",!
%SS.m:10  W "  RSS ....... ",$$V^%SS("rss_kb")," KB   pico: ",$$V^%SS("hwm_kb")," KB (",$G(^SYSINFO("pico_mb")),")",!
```

> - [`$V`](#v) — intrinseca, 17 usos / > - [`$V`](#v) — intrinseca, 17 usos

## `$A`

**Intrinseca del nodo** · 7 usos en las rutinas del repo.

**Qué hace.** **Código** numérico de un carácter.

*7 usos*

```m
%JEV.m:50  S JY=0 F  S JY=JY+1 Q:JY>12  Q:$A($E(JV,1,1))>45
%JEV.m:53  . S JZ=$E(JV,1,1),JAC=$A(JZ)
%LAPL.m:112  . S b=$A($E(s,i,i))
```

> - [`$A`](#a) — intrinseca, 7 usos / %JEV.m:50  S JY=0 F  S JY=JY+1 Q:JY>12  Q:$A($E(JV,1,1))>45

## `$EXT`

**Intrinseca del nodo** · 2 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
%AG.m:29  W "  ",k,"  ->  ",$$EXT^%AG(v),!
%NA.m:42  W "ya existe '",SLUG,"' en el ecosistema (",$$EXT^%AG(ex),") — elige otro slug",!
```

> - [`$EXT`](#ext) — intrinseca, 2 usos / > - [`$EXT`](#ext) — intrinseca, 2 usos

## `$DEVICE("llm:call")`

**Device del nodo** · 102 usos en las rutinas del repo.

**Qué hace.** Llama al modelo del nodo con un prompt. **Cede el turno**: la MVM reejecuta el programa.

*Por eso las rutinas que lo usan deben ser idempotentes*

```m
%ARB.m:25  .. S r=$DEVICE("llm:call",pr,"","deepseek","deepseek-flash")
%ARB.m:42  .. S r=$DEVICE("llm:call",pr,"","deepseek","deepseek-flash")
%ARB.m:55  I $F(fase,"C")>0 S pr="Conocimientos extraidos de un arbol (hojas y ramas):"_kl_$C(10)_$C(10)_"Sintetiza el CONOCIMIENTO GLOBAL del arbol en un parraf
```

> `ddp:push`/`%DS`, `http:get` (LAN + Jina), `llm:ca

## `$DEVICE("llm:probe")`

**Device del nodo** · 15 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
%B4SEED.m:21  ;   Ahora la sonda es: $DEVICE("llm:probe",PROV,MODELO,PROMPT,TOOLS_JSON)
%LEVAL.m:31  I skip=0 S b4=$DEVICE("llm:probe",$G(B),"¿Qué hora es? Usa la herramienta get_time.") W "B4: [",$E(b4,1,80),"]",!
%LEVAL.m:114  . . S b4=$DEVICE("llm:probe",m,"¿Qué hora es? Usa la herramienta get_time.")
```

> - [`$DEVICE("llm:probe")`](#devicellmprobe) — devi

## `$DEVICE("mcp:call")`

**Device del nodo** · 13 usos en las rutinas del repo.

**Qué hace.** Llama a una herramienta de otro nodo. **No firma**.

*Para ejecución remota usar `mcp:run`*

```m
COLAB1.m:12  S resp=$DEVICE("mcp:call","asus","llm_chat","{""prompt"":"""_preg_"""}")
COLAB1.m:16  S resu=$DEVICE("mcp:call","neferu","llm_chat","{""prompt"":"""_preg_"""}")
COLAB1.m:21  S fin=$DEVICE("mcp:call","neferu","llm_chat","{""prompt"":"""_sint_"""}")
```

> - [`$DEVICE("mcp:call")`](#devicemcpcall) — device, 13 usos / COLAB1.m:12  S resp=$DEVICE("mcp:c

## `$DEVICE("http:get")`

**Device del nodo** · 10 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
%ME.m:12  S r=$DEVICE("http:get",u,hdr)
%ML.m:16  S r=$DEVICE("http:get",u,hdr)
%NET.m:31  . S r=$DEVICE("http:get",u,hdr)
```

> `ddp:push`/`%DS`, `http:get` (LAN + Jina), `llm:call` y escala (2.000 filas + / `$DEVICE("http:get", url)` con minreq+rustls: HTTPS a internet OK en ARMv7

## `$DEVICE("llm:lat")`

**Device del nodo** · 8 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
%LEVAL.m:9  ;   $DEVICE("llm:lat",id) → "net_ms|total_ms" (net = SOLO el HTTP, medido DESPUÉS del
%LEVAL.m:88  . . S ltb=$DEVICE("llm:lat",idb)
%LEVAL.m:103  . . S q2=$DEVICE("llm:lat",id2)
```

> **`llm:lat` — la latencia, desglosada.** En vez de «tardó 2,5 segundos», dice / - [`$DEVICE("llm:lat")`](#devicellmlat) — device, 8 usos

## `$DEVICE("llm:fork")`

**Device del nodo** · 6 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
%LEVAL.m:86  . . S idb=$DEVICE("llm:fork","responde solo: ok","",prov,mm)
%LEVAL.m:98  . . S id2=$DEVICE("llm:fork","(a) 7*6= (b) en cinco palabras, qué es una ciudad de libros","",prov,mm)
%LEVAL.m:99  . . S id3=$DEVICE("llm:fork","¿Qué imprime exactamente este código Python: print('hola'[::-1])? Responde solo el resultado.","",prov,mm)
```

> **`llm:fork` + `ll

## `$DEVICE("llm:await")`

**Device del nodo** · 6 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
%LEVAL.m:87  . . S r1=$DEVICE("llm:await",idb)
%LEVAL.m:102  . . S r2=$DEVICE("llm:await",id2)
%LEVAL.m:104  . . S r3=$DEVICE("llm:await",id3)
```

> **`llm:fork` + `llm:await` — el LLM no bloquea.** El agente **lanza** la llamada y / asíncrono del core (`llm:fork`/`llm:await`/`llm:chain`); el REPL/one-shot

## `$DEVICE("http:post")`

**Device del nodo** · 4 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
%JEV.m:42  S JR=$DEVICE("http:post",JU,JBD,JHD)
%LAPL.m:178  S pr2=$DEVICE("http:post",ru,body,ph)
%LJV.m:52  S LR=$DEVICE("http:post",LU,LBD,LHD)
```

> - [`$DEVICE("http:post")`](#devicehttppost) — device, 4 usos / %JEV.m:42  S JR=$DEVICE("http:post",JU,JBD,JHD)

## `$DEVICE("rag:query")`

**Device del nodo** · 3 usos en las rutinas del repo.

**Qué hace.** Busca en el corpus del nodo y devuelve los trozos con su `[id]`.

*Acepta umbral y modo diagnóstico*

```m
%RAG.m:12  S CTX=$DEVICE("rag:query",P,NSP,KK,FF,MS)
%RAG.m:13  I $G(CTX)="" S DG=$DEVICE("rag:query",P,NSP,KK,FF,MS,"1") W "RAG: sin resultados · ",DG," · si el dato existe, baja ^CONFIG(""rag_min_score"")",! Q
MCPRAG.m:12  S ^MCPOUT("a")=$DEVICE("rag:query",Q,"RAG",4,"",MS)
```

> - **Core** (`host.rs`): `$DEVICE("rag:query","pregunta",[ns],[k])` — lee / 1. **

## `$DEVICE("sys:top")`

**Device del nodo** · 3 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
%SS.m:2  ; Fuentes: $DEVICE("sys:top") (proceso/OS) + globals del nodo.
%SS.m:4  S F=$DEVICE("sys:top")_";"
%WD.m:7  S F=$DEVICE("sys:top")_";"
```

> - **`sys:top`** (core, `host.rs`): `$DEVICE("sys:top")` → `pid/uptime_s/rss_kb/hwm_kb/ / threads, fds — vía `$DEVICE("sys:top")`, que lee `/proc` en Linux), sistema (RAM

## `$DEVICE("ddp:pull")`

**Device del nodo** · 2 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
%AG.m:34  W "  ",$DEVICE("ddp:pull","AGENTES"),!
%DS.m:11  W $DEVICE("ddp:pull",NS),!
```

> `$DEVICE("ddp:health"/"ddp:pull"/"ddp:push")` implementado en el host del core / `D ^%AG("R")` → `ddp:pull` y refresca), `%NA` (crear agente nativo — identidad

## `$DEVICE("zroutines:save")`

**Device del nodo** · 2 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
%SELF.m:50  S z=$DEVICE("zroutines:save",nom,nom)
%Z.m:19  W $DEVICE("zroutines:save",N,D),!
```

> - [`$DEVICE("zroutines:save")`](#devicezroutinessave) — device, 2 usos / %SELF.m:50  S z=$DEVICE("zroutines:save",nom,nom)

## `$DEVICE("ssh:exec")`

**Device del nodo** · 2 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
%SH.m:4  W $DEVICE("ssh:exec",DEST,CMD),!
%SH.m:7  W $DEVICE("ssh:exec","localhost","uptime"),!
```

> `$DEVICE("ssh:exec","user@host","comando",[timeout_s])` spawnea el cliente / - [`$DEVICE("ssh:exec")`](#devicesshexec) — device, 2 usos

## `$DEVICE("ddp:agent")`

**Device del nodo** · 1 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
%AV.m:8  W $DEVICE("ddp:agent",SLUG,MSG,"mvm-nas"),!
```

> `%AV` (voz prestada: `$DEVICE("ddp:agent")` → `POST /ddp/agent/chat` del hub / - **Core** (`lumen-m-light`): acción `ddp:agent` en `host.rs` + timeout de lectura

## `$DEVICE("ddp:cache")`

**Device del nodo** · 1 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
%DM.m:12  W "cache: ",$DEVICE("ddp:cache"),!
```

> nada a la PDB local. `%DM` + `$DEVICE("ddp:cache")`. `$D` exacto (10/11) con / `D ^%DM("NS",0)` desmonta. `$DEVICE("ddp:cache")` = stats; `...,"clear"` limpia.

## `$DEVICE("ddp:push")`

**Device del nodo** · 1 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
%DS.m:7  W $DEVICE("ddp:push",NS),!
```

> `$DEVICE("ddp:health"/"ddp:pull"/"ddp:push")` implementado en el host del core / `ddp:push`/`%DS`, `http:get` (LAN + Jina), `llm:call` y escala (2.000 filas +

## `$DEVICE("ddp:health")`

**Device del nodo** · 1 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
%DS.m:19  W "health: ",$DEVICE("ddp:health"),!
```

> `$DEVICE("ddp:health"/"ddp:pull"/"ddp:push")` implementado en el host del core / `$DEVICE("ddp:health")`

## `$DEVICE("llm:")`

**Device del nodo** · 1 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
%LCHK.m:12  N F S F=$DEVICE("llm:"_"free","")
```

> - [`$DEVICE("llm:")`](#devicellm) — device, 1 usos / %LCHK.m:12  N F S F=$DEVICE("llm:"_"free","")

## `$DEVICE("llm:free")`

**Device del nodo** · 1 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
%LDISC.m:6  S l=$DEVICE("llm:free",u)
```

> - [`$DEVICE("llm:free")`](#devicellmfree) — device, 1 usos / %LDISC.m:6  S l=$DEVICE("llm:free",u)

## `$DEVICE("rag:stats")`

**Device del nodo** · 1 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
%RAG.m:28  W "  ",$DEVICE("rag:stats"),!
```

> devuelve líneas `— [id] (s=…) texto`. `rag:stats` → `docs=N;chars=M`. / - [`$DEVICE("rag:stats")`](#deviceragstats) — device, 1 usos

## `$DEVICE("spawn:run")`

**Device del nodo** · 1 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
%SELF.m:61  S so=$DEVICE("spawn:run",chk,$G(^SELF("timeout")))
```

> - [`$DEVICE("spawn:run")`](#devicespawnrun) — device, 1 usos / %SELF.m:61  S so=$DEVICE("spawn:run",chk,$G(^SELF("timeout")))

## `$DEVICE("mcp:list")`

**Device del nodo** · 1 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
MCPENTRENODOS.m:31  W "lista  : ",$DEVICE("mcp:list"),!
```

> - [`$DEVICE("mcp:list")`](#devicemcplist) — device, 1 usos / MCPENTRENODOS.m:31  W "lista  : ",$DEVICE("mcp:list"),!

## `$DEVICE("mcp:ping")`

**Device del nodo** · 1 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
MCPENTRENODOS.m:34  W "ping   : ",$DEVICE("mcp:ping",par),!
```

> - [`$DEVICE("mcp:ping")`](#devicemcpping) — device, 1 usos / MCPENTRENODOS.m:34  W "ping   : ",$DEVICE("mcp:ping",par),!

## `$DEVICE("mcp:tools")`

**Device del nodo** · 1 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
MCPENTRENODOS.m:35  W "tools  : ",$DEVICE("mcp:tools",par),!
```

> - [`$DEVICE("mcp:tools")`](#devicemcptools) — device, 1 usos / MCPENTRENODOS.m:35  W "tools  : ",$DEVICE("mcp:tools",par),!

## `$DEVICE("mcp:run")`

**Device del nodo** · 1 usos en las rutinas del repo.

⚠ **Sin descripción en el repositorio.** Solo se conocen sus usos y ejemplos. Para documentarlo, añade una fila a `docs/manual/semantica.md`.

```m
MCPHOLA.m:2  ; La llama otro nodo con $DEVICE("mcp:run", "neferu", "MCPHOLA")
```

> - [`$DEVICE("mcp:run")`](#devicemcprun) — device, 1 usos / *Para ejecución remota usar `mcp:run`*

