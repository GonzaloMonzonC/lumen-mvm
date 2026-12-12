%DOCTOR ; %DOCTOR - doctor del CORPUS y del indice RAG - D ^%DOCTOR
 ; No arregla nada: MIDE y DICE. Veredicto en ^DOCTOR y ^SALUD.
 ;
 ; Invariantes (2026-12-11, tras medir el cadaver de neferu):
 ;   1. state = ready   -> si no, rag_query_idx devuelve None y TODO va por
 ;                         scan (correcto, pero 3x mas lento y sin indice)
 ;   2. deriva = 0      -> n_index debe cuadrar con el docmap real
 ;   3. docmap = corpus -> la causa raiz del 11-dic: el build viejo repitio
 ;                         el ultimo doc 281.000 veces (docmap 283.392 vs 2.330)
 ;   4. built_unix > 0  -> que el indice se publico de verdad (hay meta)
 ;
 ; Se lee de $DEVICE("rag:index:stats") — NO de "rag:stats": ese otro device
 ; solo devuelve "docs=N;chars=M" y no tiene state/n_index/deriva, asi que el
 ; doctor daba ROJO permanente por leer una fuente que nunca trae esas claves.
 ; ASCII a proposito: sin acentos y sin comillas anidadas (pitfall del sembrado).
 ; Se informan TODOS los fallos, no solo el primero: un doctor que se calla
 ; los demas obliga a ejecutarlo N veces.
 N F,ST,NI,NR,DV,BU,N,K,LINEA,VER,RAZON
 S VER="OK",RAZON="",N=0
 S F=$DEVICE("rag:index:stats")_";"
 I $P(F,"state=",1)=F S RAZON=RAZON_" sin-rag-stats"
 S ST=$$V^%DOCTOR("state"),NI=+$$V^%DOCTOR("n_index"),NR=+$$V^%DOCTOR("n_reales"),DV=+$$V^%DOCTOR("deriva"),BU=+$$V^%DOCTOR("built_unix")
 S K="" F  S K=$O(^RAG("doc",K)) Q:K=""  S N=N+1
 I ST'="ready" S RAZON=RAZON_" state="_ST
 I DV'=0 S RAZON=RAZON_" deriva="_DV
 I NR'=N S RAZON=RAZON_" docmap="_NR_"frente-a-corpus"_N
 I BU=0 S RAZON=RAZON_" sin-meta"
 I RAZON'="" S VER="ROJO"
 S LINEA="corpus "_N_" docs | docmap "_NR_" | n_index "_NI_" | deriva "_DV_" | state "_ST_" | built "_BU
 ; veredicto persistente: el panel lo LEE en vez de recalcularlo
 S ^DOCTOR("veredicto")=VER
 S ^DOCTOR("razon")=$E(RAZON,2,200)
 S ^DOCTOR("detalle")=LINEA
 S ^DOCTOR("corpus")=N
 S ^DOCTOR("docmap")=NR
 S ^DOCTOR("n_index")=NI
 S ^DOCTOR("deriva")=DV
 S ^DOCTOR("state")=ST
 S ^DOCTOR("built_unix")=BU
 S ^DOCTOR("hora")=$H
 S ^DOCTOR("nodo")=$G(^SYSINFO("nodo"))
 ; historico: una linea por ejecucion (podable como el resto de ^SALUD)
 S ^SALUD($H,"doctor")=VER_" | "_$E(RAZON,2,200)_" | "_LINEA
 ; contrato HTTP: la respuesta sale por ^HTTP("res",...) (lo lee serve.rs)
 S ^HTTP("res","estado")="200"
 S ^HTTP("res","tipo")="text/plain; charset=utf-8"
 S ^HTTP("res","cuerpo")=VER_" - "_LINEA_" - "_$E(RAZON,2,200)
 W VER," - ",LINEA," - ",$E(RAZON,2,200),!
 Q
V(K) ; valor de "k=" dentro de F ("n/d" si no esta)
 N T S T=$G(F) I $P(T,K_"=",1)=T Q "n/d"
 S T=$P(T,K_"=",2) Q $P(T,";",1)
