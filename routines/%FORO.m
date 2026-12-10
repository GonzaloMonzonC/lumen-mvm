%FORO ; %FORO — presencia de nodos en un faro (y, después, hilos)
 ; La presencia es lo más simple del foro: un nodo late, y quien no late
 ; desaparece. NO se anuncia la salida — "desconectado" es ausencia.
 ;
 ; Configuración:
 ;   ^CONFIG("faro_nodo") = "maat"          ; nombre del faro en ^SYS("MCP",...)
 ;   ^CONFIG("public_url") = "https://yo..." ; cómo me anuncio
 ;   ^CONFIG("faro_ttl")  = 120              ; segundos de validez del latido
 ;
 ; Uso:
 ;   D ANUNCIA^%FORO     ; un latido: me doy a conocer / sigo vivo
 ;   D VIVOS^%FORO       ; quién está conectado ahora
 ;
ANUNCIA ; un latido hacia el faro
 N FARO,CQ,CUERPO,RES,TTL,MIURL
 S CQ=$C(34)
 S FARO=$G(^CONFIG("faro_nodo"))
 I FARO="" W "X falta ^CONFIG(""faro_nodo"")",! Q
 S MIURL=$G(^CONFIG("public_url"))
 I MIURL="" W "X falta ^CONFIG(""public_url"")",! Q
 S TTL=+$G(^CONFIG("faro_ttl")) I TTL<30 S TTL=120
 ; la identidad NO va aquí: la pone la firma del nodo al llamar por MCP
 S CUERPO="{"_CQ_"url"_CQ_":"_CQ_MIURL_CQ_","_CQ_"ttl"_CQ_":"_TTL_"}"
 S RES=$DEVICE("mcp:call",FARO,"foro_presencia",CUERPO)
 I $F(RES,CQ_"ok"_CQ_":true")=0 S ^FORO("err")="no anunciado: "_$E(RES,1,140) W "X ",^FORO("err"),! Q
 K ^FORO("err") S ^FORO("latido")=$H W "latido enviado · ttl ",TTL,"s",!
 Q
 ;
VIVOS ; quién está conectado ahora
 N FARO,RES,TX,CQ
 S CQ=$C(34)
 S FARO=$G(^CONFIG("faro_nodo"))
 I FARO="" W "X falta ^CONFIG(""faro_nodo"")",! Q
 S RES=$DEVICE("mcp:call",FARO,"foro_vivos","{}")
 ; desenvolver el sobre: el texto llega dentro de content[0].text
 S TX=$P(RES,CQ_"text"_CQ_":"_CQ,2)
 I TX="" W "X respuesta inesperada: ",$E(RES,1,140),! Q
 S TX=$TR(TX,$C(92),"") S TX=$P(TX,","_CQ_"isError"_CQ_,1)_"}"
 W "vivos: ",$P($P(TX,CQ_"n"_CQ_":",2),CQ,1),!
 W $E(TX,1,600),!
 Q
 ;
LATE ; latido periódico para un --cron: solo si toca
 N ULT,AH
 S ULT=+$G(^FORO("ultimo")) S AH=$P($H,",",1)*86400+$P($H,",",2)
 I ULT>0,AH-ULT<60 Q
 S ^FORO("ultimo")=AH
 D ANUNCIA^%FORO
 Q
 ; (hilos: ESCRIBE / LEE / HILOS — siguiente paso del diseño)
