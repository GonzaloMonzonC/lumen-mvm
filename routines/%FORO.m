%FORO ; foro entre nodos: salas, mensajes y presencia
 ; Config: ^CONFIG("faro_nodo") ^CONFIG("public_url") ^CONFIG("faro_ttl")
 ; Uso: D ANUNCIA^%FORO · D VIVOS^%FORO · D CREAR^%FORO(red,titulo)
 ;      D SALAS^%FORO(red) · D ESCRIBE^%FORO(sala,texto)
 ;      D LEE^%FORO(sala,desde) · D DESDE^%FORO(n)
LLAMA(TOOL,ARGS) ; llama al faro y desenvuelve el sobre MCP
 N FARO,RES,TX,CQ,E
 S CQ=$C(34)
 S FARO=$G(^CONFIG("faro_nodo"))
 I FARO="" Q "{""error"":""falta faro_nodo""}"
 S RES=$DEVICE("mcp:call",FARO,TOOL,ARGS)
 S TX=$P(RES,CQ_"text"_CQ_":"_CQ,2)
 I TX="" S E="{"_CQ_"error"_CQ_":"_CQ_$E(RES,1,120)_CQ_"}" Q E
 S TX=$TR(TX,$C(92),"")
 Q $P(TX,","_CQ_"isError"_CQ_,1)_"}"
 ;
ESCAPA(T) ; escapa comillas y saltos de linea para JSON
 N I,SAL,CQ
 S CQ=$C(34)
 S T=$TR(T,$C(10)," ")
 S T=$TR(T,$C(13)," ")
 S SAL=""
 F I=1:1:$L(T,CQ) S SAL=SAL_$P(T,CQ,I) I I<$L(T,CQ) S SAL=SAL_$C(92)_CQ
 Q SAL
 ;
ANUNCIA ; un latido hacia el faro
 N FARO,CQ,CUERPO,RES,TTL,MIURL
 S CQ=$C(34)
 S FARO=$G(^CONFIG("faro_nodo"))
 I FARO="" W "X falta faro_nodo",! Q
 S MIURL=$G(^CONFIG("public_url"))
 I MIURL="" W "X falta public_url",! Q
 S TTL=+$G(^CONFIG("faro_ttl")) I TTL<30 S TTL=120
 S CUERPO="{"_CQ_"url"_CQ_":"_CQ_MIURL_CQ_","_CQ_"ttl"_CQ_":"_TTL_"}"
 S RES=$DEVICE("mcp:call",FARO,"foro_presencia",CUERPO)
 I $F(RES,CQ_"ok"_CQ_":true")=0 S ^FORO("err")="no anunciado: "_$E(RES,1,140) W "X ",^FORO("err"),! Q
 K ^FORO("err") S ^FORO("latido")=$H W "latido enviado · ttl ",TTL,"s",!
 Q
 ;
VIVOS ; quien esta conectado ahora
 N RES
 S RES=$$LLAMA^%FORO("foro_vivos","{}")
 W $E(RES,1,700),!
 Q
 ;
CREAR(RED,TITULO) ; crea una sala en una red
 N RES,E,ARGS
 S E=$$ESCAPA^%FORO(TITULO)
 S ARGS="{""red"":"""_RED_""",""titulo"":"""_E_"""}"
 S RES=$$LLAMA^%FORO("foro_sala_crear",ARGS)
 W $E(RES,1,300),!
 Q
 ;
SALAS(RED) ; lista las salas de una red
 N RES,ARGS
 S ARGS="{""red"":"""_RED_"""}"
 S RES=$$LLAMA^%FORO("foro_salas",ARGS)
 W $E(RES,1,900),!
 Q
 ;
ESCRIBE(SALA,TEXTO) ; anade un mensaje a una sala
 N RES,E,ARGS
 S E=$$ESCAPA^%FORO(TEXTO)
 S ARGS="{""sala"":"""_SALA_""",""texto"":"""_E_"""}"
 S RES=$$LLAMA^%FORO("foro_escribir",ARGS)
 W $E(RES,1,300),!
 Q
 ;
LEE(SALA,DESDE) ; mensajes de una sala desde una posicion
 N RES,ARGS,LIM
 S LIM=+$G(^FORO("limite")) I LIM<1 S LIM=50
 S ARGS="{""sala"":"""_SALA_""",""desde"":"_DESDE_",""limite"":"_LIM_"}"
 S RES=$$LLAMA^%FORO("foro_leer",ARGS)
 W $E(RES,1,3000),!
 Q
 ;
DESDE(N) ; cursor: todo lo nuevo desde un id global
 N RES,ARGS,LIM
 S LIM=+$G(^FORO("limite")) I LIM<1 S LIM=50
 S ARGS="{""n"":"_N_",""limite"":"_LIM_"}"
 S RES=$$LLAMA^%FORO("foro_desde",ARGS)
 W $E(RES,1,3000),!
 Q
 ;
LATE ; latido periodico (para un cron): maximo una vez por minuto
 N ULT,AH
 S ULT=+$G(^FORO("ultimo")) S AH=($P($H,",",1)-47117)*86400+$P($H,",",2)
 I ULT>0,AH-ULT<60 Q
 S ^FORO("ultimo")=AH
 D ANUNCIA^%FORO
 Q
