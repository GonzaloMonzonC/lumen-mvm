%FARO ; %FARO — publicarse en un faro y sincronizar la flota
 ; El faro es un DIRECTORIO, no una autoridad: guarda lo que cada nodo dice de
 ; sí mismo. Aquí se hace lo contrario de fiarse: por cada nodo de la lista se
 ; llama a su /health y se comprueba la clave contra ^FLOTA (misma regla que
 ; %PEER, pero escrita sin Q dentro de bucles: en M-Light un Q en un bloque de
 ; puntos corta el FOR entero).
 ;
 ; Configuración en el nodo:
 ;   ^CONFIG("faro_url")   = "https://faro.ejemplo"                    (sin /flota)
 ;   ^CONFIG("faro_token") = "{""Authorization"":""Bearer <tok>""}"    (JSON, opcional)
 ;   ^CONFIG("public_url") = "https://yo.ejemplo"                      (mi URL pública)
 ;   ^CONFIG("http_allow") = "<host del faro>"   (si es IP privada; anti-SSRF)
 ;
 ; Uso:
 ;   D PUBLICAR^%FARO     ; me doy de alta en el faro
 ;   D SINCRONIZA^%FARO   ; leo la lista y registro los que verifiquen su clave
 ;   D VER^%FARO          ; estado local
 ;
PUBLICAR ; alta con mi nombre, mi URL y mi clave
 N FARO,TOK,YO,MIURL,MICLA,CQ,CUERPO,RES
 S CQ=$C(34)
 S FARO=$G(^CONFIG("faro_url")) I FARO="" S ^FARO("err")="falta ^CONFIG(""faro_url"")" Q
 S YO=$G(^SYSINFO("nodo")) I YO="" S YO=$G(^SYS("NODO")) I YO="" S YO=$G(^CONFIG("nombre_nodo"))
 S MIURL=$G(^CONFIG("public_url"))
 I YO=""!(MIURL="") S ^FARO("err")="falta el nombre del nodo o ^CONFIG(""public_url"")" W "X ",^FARO("err"),! Q
 S MICLA=$G(^FLOTA(YO,"clave")) I MICLA="" S MICLA=$G(^CONFIG("clave_pub"))
 S CUERPO="{"_CQ_"nodo"_CQ_":"_CQ_YO_CQ_","_CQ_"url"_CQ_":"_CQ_MIURL_CQ_","_CQ_"clave_pub"_CQ_":"_CQ_MICLA_CQ_"}"
 S TOK=$G(^CONFIG("faro_token"))
 S RES=$DEVICE("http:post",FARO_"/flota/registro",CUERPO,TOK)
 I $F(RES,CQ_"ok"_CQ_":true")=0 S ^FARO("err")="no registrado: "_$E(RES,1,120) W "X ",^FARO("err"),! Q
 K ^FARO("err") S ^FARO("alta")=YO W "publicado en el faro como ",YO,!
 Q
 ;
SINCRONIZA ; lee la lista y registra cada par que demuestre su clave
 N FARO,TOK,HD,TX,CQ,T,P,ND,URL,N,TOT,OK,NO
 S CQ=$C(34)
 S FARO=$G(^CONFIG("faro_url")) I FARO="" S ^FARO("err")="falta ^CONFIG(""faro_url"")" Q
 S TOK=$G(^CONFIG("faro_token"))
 ; ── 1. leer el directorio. http:get devuelve un SOBRE {status,ok,body} y el
 ;      cuerpo escapado: hay que desenvolver y quitar las barras.
 S HD=$DEVICE("http:get",FARO_"/flota",TOK)
 S TX=$P(HD,CQ_"body"_CQ_":",2) S TX=$E(TX,2,$L(TX))
 I $F(TX,CQ_","_CQ_"truncated")>0 S TX=$P(TX,CQ_","_CQ_"truncated",1)
 S TX=$TR(TX,$C(92),"")
 I $L(TX)<10 S ^FARO("err")="lista vacia o faro sin respuesta" W "X ",^FARO("err"),! Q
 ; ── 2. apuntar nombre -> url. Todo en la línea del FOR a propósito.
 S T=TX,TOT=0
 F  S P=$F(T,CQ_"nodo"_CQ_":"_CQ) Q:P=0  S T=$E(T,P,$L(T)),ND=$P(T,CQ,1),URL=$P($P(T,CQ_"url"_CQ_":"_CQ,2),CQ,1) I ND'="" S ^FARO("url",ND)=URL,^FARO("visto",ND)=1,TOT=TOT+1
 K ^FARO("err")
 W "leidos del faro: ",TOT," nodo(s)",!
 ; ── 3. verificar y registrar. El acumulador lo lleva este nivel, no el subprograma.
 S N="",OK=0,NO=0
 F  S N=$O(^FARO("url",N)) Q:N=""  D REGISTRA^%FARO(N)
 W "  registrados: ",OK," · rechazados: ",NO,!
 Q
 ;
REGISTRA(N) ; verifica UN nodo del directorio y lo registra si procede
 ; Sin Q hasta el final: los rechazos solo suman a NO y salen por el Q común.
 N CQ,URL,HD,CL,MF
 S CQ=$C(34)
 S URL=$G(^FARO("url",N))
 S HD=$DEVICE("http:get",URL_"/health","")
 S HD=$TR(HD,$C(92),"")            ; el cuerpo llega escapado
 S CL=$P($P(HD,CQ_"clave_pub"_CQ_":"_CQ,2),CQ,1)
 S MF=$G(^FLOTA(N,"clave"))
 I CL="" S NO=NO+1 W "  ",N,": no publica clave (no se registra)",! Q
 I MF="" S NO=NO+1 W "  ",N,": no esta en ^FLOTA (no se registra)",! Q
 I $$UP^%FARO(CL)'=$$UP^%FARO(MF) S NO=NO+1 W "  ",N,": la clave NO coincide (no se registra)",! Q
 S ^SYS("MCP",N,"url")=URL_"/mcp"
 S ^SYS("MCP",N,"clave")=CL
 W "  ",N,": registrado -> ",URL,!
 S OK=OK+1
 Q
 ;
UP(S) ; mayúsculas, para comparar claves hex sin depender de la caja
 Q $TR(S,"abcdef","ABCDEF")
 ;
VER ; estado local del faro
 N K S K="" F  S K=$O(^FARO("visto",K)) Q:K=""  W "  visto ",K," -> ",$G(^FARO("url",K)),!
 W "alta: ",$G(^FARO("alta")),!
 Q
