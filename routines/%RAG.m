%RAG(P,NS,K,F) ; %RAG · RAG del nodo — recupera de ^RAG (TF-IDF) y responde con %MR (gratis)
 ; uso: D ^%RAG("pregunta") [,""NS"",k,""FILTRO""] · stats: D ^%RAG("stats") · indexar: D RAGIDX^%RAG("CRONICA")
 ;      FILTRO = prefijo(s) de id separados por | (p.ej. ""V10-LA-MAQUINA|V9-2"") — alcance por libro
 I $G(P)="" D USO^%RAG Q
 I P="stats" D STATS^%RAG Q
 S NSP=$G(NS,"RAG"),KK=$G(K,4),FF=$G(F,"")
 S CTX=$DEVICE("rag:query",P,NSP,KK,FF)
 I $G(CTX)="" W "RAG: sin coincidencias en ^",NSP," (¿indexado? D RAGIDX^%RAG(""CRONICA""))",! Q
 W "· RAG: contexto de ^",NSP," (",$L(CTX)," chars)",!
 S QQ=P_". Responde breve (1-3 frases) usando SOLO este contexto recuperado del nodo; cita [id] entre corchetes, sin copiar el contexto tal cual. Si la respuesta no está en el contexto, dilo: "_CTX
 S ^QUIET("mr")=1 D ^%MR(QQ) K ^QUIET("mr")
 W "⏺ ",$G(^ROUTER("ultima","texto")),!
 W "  · via ",$G(^ROUTER("ultima","via"))," · fuentes ^",NSP,!
 Q
USO
 W "uso: D ^%RAG(""pregunta"") — recupera de ^RAG (TF-IDF) y responde con %MR",!
 W "     D ^%RAG(""stats"") · D RAGIDX^%RAG(""CRONICA"") — indexa la crónica del nodo",!
 W "     corpus: ^RAG(""doc"",id,""texto"") — se sincroniza por DDP: D ^%DS(""RAG"",""U"")",!
 Q
STATS
 S N=0,KK="" F  S KK=$O(^RAG("doc",KK)) Q:KK=""  S N=N+1
 W "RAG ^RAG: ",N," doc(s)",!
 W "  ",$DEVICE("rag:stats"),!
 Q
RAGIDX(NS) ; indexa una fuente del nodo → ^RAG("doc",fuente:id)
 S NS=$G(NS,"CRONICA")
 I NS'="CRONICA" W "RAGIDX: fuente desconocida ",NS," (v1: solo CRONICA)",! Q
 TS
 S N=0,KK="" F  S KK=$O(^CRONICA(KK)) Q:KK=""  D IDXCR^%RAG
 TC
 W "RAGIDX CRONICA: ",N," doc(s) → ^RAG(""doc"")",!
 Q
IDXCR ; un registro de ^CRONICA → documento del RAG
 S T=$G(^CRONICA(KK,"texto"))
 I T="" Q
 S DIR="CRONICA:"_KK
 S ^RAG("doc",DIR,"texto")=T
 S ^RAG("doc",DIR,"fuente")="CRONICA"
 S ^RAG("doc",DIR,"ts")=KK
 S N=N+1
 Q
