%PEER ; %PEER — registrar un par por URL, verificando su CLAVE (ADR-005)
 ; Una URL nueva no es un nodo nuevo. Esta rutina es la que lo hace cumplir:
 ; pregunta a /health quién responde, y solo registra si la clave publica que
 ; declara esta en ^FLOTA. Sin clave, no se registra: nada de confianza por
 ; defecto.
 ;
 ; Uso:
 ;   S ^PEER("url")="http://127.0.0.1:8160"    (URL base, sin /mcp)
 ;   D REGISTRA^%PEER
 ;
 ; Deja: ^SYS("MCP",<nodo>,"url")="<url>/mcp"   y  ^PEER("ultimo")=<nodo>
 ;       ^PEER("err") con el motivo si no se registra
 ;
REGISTRA ; consulta /health y registra solo si la clave cuadra con ^FLOTA
 N U,H,Q,N,K,E
 S U=$G(^PEER("url")) I U="" S ^PEER("err")="falta ^PEER(""url"")" Q
 S Q=$C(34)
 S H=$DEVICE("http:get",U_"/health","")
 ; http:get devuelve un SOBRE: {"status":200,"ok":true,"body":"<cuerpo>"}
 ; (medido 9-dic). Hay que desenvolver para leer el /health de verdad.
 I $F(H,Q_"body"_Q_":")>0 S H=$P($P(H,Q_"body"_Q_":",2),Q_"status"$Q,1)
 I $F(H,"\\"")>0 S H=$TR(H,"\\","")
 ; el device devuelve "" o un texto de error si no hay respuesta
 I $E(H,1,7)="http: e" S ^PEER("err")="no responde: "_$E(H,1,90) W "X ",^PEER("err"),! Q
 I $L(H)<10 S ^PEER("err")="respuesta vacia de "_U W "X ",^PEER("err"),! Q
 S N=$P($P(H,Q_"nodo"_Q_":"_Q,2),Q,1)
 S K=$P($P(H,Q_"clave_pub"_Q_":"_Q,2),Q,1)
 I N="" S ^PEER("err")="el par no dice su nombre" W "X ",^PEER("err"),! Q
 I K="" S ^PEER("err")=N_" no publica clave publica: NO se registra" W "X ",^PEER("err"),! Q
 I '$D(^FLOTA(N,"clave")) S ^PEER("err")=N_" no esta en ^FLOTA: NO se registra" W "X ",^PEER("err"),! Q
 I $G(^FLOTA(N,"clave"))'=K S ^PEER("err")="la clave de "_N_" NO coincide con ^FLOTA: NO se registra" W "X ",^PEER("err"),! Q
 S ^SYS("MCP",N,"url")=U_"/mcp"
 S ^PEER("ultimo")=N K ^PEER("err")
 W "registrado ",N," -> ",U_"/mcp",!
 Q
 ;
VER ; muestra que pares hay registrados y con que URL
 N P S P="" F  S P=$O(^SYS("MCP",P)) Q:P=""  W "  ",P," -> ",$G(^SYS("MCP",P,"url")),!
 Q
