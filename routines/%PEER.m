%PEER ; %PEER — registrar un par por URL, verificando su CLAVE (ADR-005)
 ; Una URL nueva no es un nodo nuevo. Esta rutina lo hace cumplir: pregunta a
 ; /health quién responde y solo registra si la clave pública que declara está
 ; en ^FLOTA. Sin clave, no se registra: nada de confianza por defecto.
 ;
 ; Uso:
 ;   S ^PEER("url")="https://nodo.ejemplo"     (URL base, sin /mcp)
 ;   D REGISTRA^%PEER
 ;
 ; Deja ^SYS("MCP",<nodo>,"url")="<url>/mcp" y ^PEER("ultimo")=<nodo>;
 ; si no registra, ^PEER("err") dice por qué.
 ;
 ; Nombres de variable a propósito: NADA de K, N, S, I, Q como variables —
 ; K es KILL, N es NEW, S es SET, I es IF. Usarlas funciona a veces y falla
 ; en silencio otras (medido 9-dic-2026). De ahí ND (nodo), CL (clave),
 ; HD (respuesta), TX (temporal), CQ (comilla).
REGISTRA ; consulta /health y registra solo si la clave cuadra con ^FLOTA
 N URL,HD,TX,CQ,ND,CL
 S URL=$G(^PEER("url")) I URL="" S ^PEER("err")="falta ^PEER(""url"")" Q
 S CQ=$C(34)
 S HD=$DEVICE("http:get",URL_"/health","")
 ; http:get devuelve un SOBRE: {"status":200,"ok":true,"body":"<cuerpo escapado>"}
 ; El cuerpo viene con las comillas escapadas, así que se saca y se le quitan
 ; las barras: $C(34) es la comilla, $C(92) la barra invertida.
 S TX=$P(HD,CQ_"body"_CQ_":",2)
 S TX=$E(TX,2,$L(TX))
 I $F(TX,CQ_","_CQ_"truncated")>0 S TX=$P(TX,CQ_","_CQ_"truncated",1)
 S HD=$TR(TX,$C(92),"")
 I $L(HD)<10 S ^PEER("err")="respuesta vacia de "_URL W "X ",^PEER("err"),! Q
 S ND=$P($P(HD,CQ_"nodo"_CQ_":"_CQ,2),CQ,1)
 S CL=$P($P(HD,CQ_"clave_pub"_CQ_":"_CQ,2),CQ,1)
 I ND="" S ^PEER("err")="el par no dice su nombre" W "X ",^PEER("err"),! Q
 I CL="" S ^PEER("err")=ND_" no publica clave publica: NO se registra" W "X ",^PEER("err"),! Q
 I '$D(^FLOTA(ND,"clave")) S ^PEER("err")=ND_" no esta en ^FLOTA: NO se registra" W "X ",^PEER("err"),! Q
 I $G(^FLOTA(ND,"clave"))'=CL S ^PEER("err")="la clave de "_ND_" NO coincide con ^FLOTA: NO se registra" W "X ",^PEER("err"),! Q
 S ^SYS("MCP",ND,"url")=URL_"/mcp"
 S ^PEER("ultimo")=ND
 K ^PEER("err")
 W "registrado ",ND," -> ",URL_"/mcp",!
 Q
 ;
VER ; muestra los pares registrados y con qué URL
 N P S P="" F  S P=$O(^SYS("MCP",P)) Q:P=""  W "  ",P," -> ",$G(^SYS("MCP",P,"url")),!
 Q
