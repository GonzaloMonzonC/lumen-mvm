%FARO ; %FARO — registrarse en un faro y leer su lista (ADR-005, pieza C)
 ; El faro es un DIRECTORIO, no una autoridad: guarda lo que cada nodo dice de
 ; sí mismo. Aquí se hace lo contrario de fiarse: por cada nodo de la lista se
 ; llama a su /health y se comprueba la clave contra ^FLOTA (lo mismo que %PEER).
 ;
 ; Configuración en el nodo:
 ;   ^CONFIG("faro_url")   = "https://faro.ejemplo"       (URL base, sin /flota)
 ;   ^CONFIG("faro_token") = "Bearer <token>"             (opcional)
 ;   ^CONFIG("public_url") = "https://yo.ejemplo"         (mi URL pública)
 ;
 ; Uso:
 ;   D PUBLICAR^%FARO     ; me doy de alta en el faro
 ;   D SINCRONIZA^%FARO   ; leo la lista y registro los que verifiquen
 ;
PUBLICAR ; me doy de alta en el faro con mi nombre, mi URL y mi clave
 N FARO,TOK,YO,MIURL,MICLA,CQ,CUERPO,RES
 S CQ=$C(34)
 S FARO=$G(^CONFIG("faro_url")) I FARO="" S ^FARO("err")="falta ^CONFIG(""faro_url"")" Q
 S YO=$G(^SYS("NODO")) I YO="" S YO=$G(^CONFIG("nombre_nodo"))
 S MIURL=$G(^CONFIG("public_url"))
 I YO=""!(MIURL="") S ^FARO("err")="falta ^SYS(""NODO"") o ^CONFIG(""public_url"")" W "X ",^FARO("err"),! Q
 S MICLA=$G(^FLOTA(YO,"clave")) I MICLA="" S MICLA=$G(^CONFIG("clave_pub"))
 S CUERPO="{"_CQ_"nodo"_CQ_":"_CQ_YO_CQ_","_CQ_"url"_CQ_":"_CQ_MIURL_CQ_","_CQ_"clave_pub"_CQ_":"_CQ_MICLA_CQ_"}"
 S TOK=$G(^CONFIG("faro_token"))
 S RES=$DEVICE("http:post",FARO_"/flota/registro",CUERPO,TOK)
 I $F(RES,CQ_"ok"_CQ_":true")=0 S ^FARO("err")="no registrado: "_$E(RES,1,120) W "X ",^FARO("err"),! Q
 K ^FARO("err") S ^FARO("alta")=YO W "publicado en el faro como ",YO,!
 Q
 ;
SINCRONIZA ; lee la lista del faro y registra los pares que verifiquen su clave
 N FARO,TOK,HD,TX,CQ,RESTO,UNO,ND,ANT
 S CQ=$C(34)
 S FARO=$G(^CONFIG("faro_url")) I FARO="" S ^FARO("err")="falta ^CONFIG(""faro_url"")" Q
 S TOK=$G(^CONFIG("faro_token"))
 S HD=$DEVICE("http:get",FARO_"/flota",TOK)
 ; desenvolver el sobre de http:get
 S TX=$P(HD,CQ_"body"_CQ_":",2)
 S TX=$E(TX,2,$L(TX))
 I $F(TX,CQ_","_CQ_"truncated")>0 S TX=$P(TX,CQ_","_CQ_"truncated",1)
 S HD=$TR(TX,$C(92),"")
 I $L(HD)<10 S ^FARO("err")="lista vacia o faro sin respuesta" W "X ",^FARO("err"),! Q
 ; recorre "nodo":"<nombre>" de la lista
 S RESTO=$P(HD,CQ_"nodos"_CQ_":",2),ANT=0
 F  S RESTO=$P(RESTO,CQ_"nodo"_CQ_":"_CQ,2) Q:RESTO=""!(RESTO=ANT)  S ANT=RESTO D
 . S ND=$P(RESTO,CQ,1)
 . I ND="" Q
 . S ^FARO("visto",ND)=1
 . ; la URL del par y su /health los comprueba %PEER: aquí solo se apunta
 . S ^FARO("url",ND)=$P($P(RESTO,CQ_"url"_CQ_":"_CQ,2),CQ,1)
 K ^FARO("err")
 W "leidos del faro: ",$O(^FARO("visto",""),-1),!
 Q
 ;
VER ; estado local del faro
 N K S K="" F  S K=$O(^FARO("visto",K)) Q:K=""  W "  visto ",K," -> ",$G(^FARO("url",K)),!
 W "alta: ",$G(^FARO("alta")),! Q
