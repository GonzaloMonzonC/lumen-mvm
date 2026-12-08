%WR(X) ; %WR v2.1 · LEER una web: URL directa o CONSULTA (busca con %WB primero)
 ; - 1º Jina (r.jina.ai, markdown limpio); si no responde → LECTURA DIRECTA
 ;   (http:get + limpieza de HTML: scripts, estilos, tags, entidades)
 ; - deja ^WEB("leido","url"/"texto"/"cuando"/"motor")
 ; v2 (18-sep): Jina responde challenge Cloudflare a peticiones sin clave.
 ; v2.1 (18-sep): la lectura directa procesa solo 30.000 chars (antes 80.000)
 ;   → el coste del pipeline es superlineal con el tamaño; en la NAS ARM esto
 ;   hace que la lectura quede holgada dentro de los 90 s del bridge.
 ;   Topes: REP 6000 · tags 3000 (antes 20000/4000).
 ; Reglas M-Light: $P para parsear · sin G adelantado · sin Q en bucles ·
 ; D a etiquetas SOLO en línea incondicional (bajo `I ... D ...` se pierden las vars).
 I $G(X)="" W "uso: D ^%WR(""https://…"") o D ^%WR(""consulta"")",! Q
 S bs=$C(92),qt=$C(34)
 S hdr="{""User-Agent"":""Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1"",""Accept-Language"":""es-ES,es;q=0.9""}"
 S u=$S($E(X,1,4)="http":X,1:"")
 I u="" D ^%WB(X) S u=$G(^WEB("ultimos",1)) I u="" W "no he encontrado nada que leer",! Q
 ; --- 1) Jina ---
 S r=$DEVICE("http:get","https://r.jina.ai/"_u,hdr)
 D JINA^%WR
 I $G(^WEB("led","j"))=1 K ^WEB("led","j") Q
 ; --- 2) lectura directa ---
 S r=$DEVICE("http:get",u,hdr)
 I $F(r,"""ok"":true")=0 W "la pagina no se ha dejado leer: ",$E(r,1,140),! Q
 D DIRECTO^%WR
 Q
JINA ; lectura via Jina (markdown) — sale en silencio si no hay ok
 I $F(r,"""ok"":true")=0 Q
 S t="",m1=bs_qt_"body"_bs_qt_":"_bs_qt,m2=qt_"body"_qt_":"_qt
 I $F(r,m1)>0 S t=$P(r,m1,2)
 I t="",$F(r,m2)>0 S t=$P(r,m2,2)
 I t="" Q
 S t=$P(t,bs_qt_","_qt_"ok"_qt_,1),t=$E(t,1,30000)
 D ESC^%WR S t=$G(^WEB("tmp")) K ^WEB("tmp")
 S ttl=$E($P($P(t,"Title",2),$C(10),1),1,200)
 S ^WEB("leido","url")=u,^WEB("leido","texto")=$E(t,1,6000),^WEB("leido","cuando")=$H,^WEB("leido","motor")="jina",^WEB("led","j")=1
 W "leido: ",u,!,"Title: ",ttl,!
 W "texto: ",$E(t,1,400),"...",!
 Q
DIRECTO ; lectura directa del HTML + limpieza (lineal, sin saltos)
 S ttl=$E($P($P(r,"<title>",2),"</title>",1),1,200)
 S t="",m1=bs_qt_"body"_bs_qt_":"_bs_qt,m2=qt_"body"_qt_":"_qt
 I $F(r,m1)>0 S t=$P(r,m1,2)
 I t="",$F(r,m2)>0 S t=$P(r,m2,2)
 I t="" W "respuesta sin body legible",! Q
 S t=$P(t,bs_qt_","_qt_"ok"_qt_,1),t=$E(t,1,30000)
 D ESC^%WR S t=$G(^WEB("tmp")) K ^WEB("tmp")
 F i=1:1:12  S b=$P(t,"<script",2)  S t=$P(t,"<script",1)_$S(b="":"",$F(b,"</script>")=0:"",1:$P(b,"</script>",2))
 F i=1:1:12  S b=$P(t,"<style",2)  S t=$P(t,"<style",1)_$S(b="":"",$F(b,"</style>")=0:"",1:$P(b,"</style>",2))
 S c=0,p=0
 F i=1:1:3000  S p=$F(t,"<",$S(i=1:1,1:$S(p>0:p,1:99999999)))  I p>0 S c=c+1
 S out=$P(t,"<",1)
 F i=2:1:(c+1)  S out=out_$P($P(t,"<",i),">",2)
 S t=out D ENT^%WR
 S ^WEB("leido","url")=u,^WEB("leido","texto")=$E(t,1,6000),^WEB("leido","cuando")=$H,^WEB("leido","motor")="directo"
 W "leido: ",u,!,"Title: ",ttl,!
 W "texto: ",$E(t,1,400),"...",!
 Q
ESC ; t (body escapado del device) -> ^WEB("tmp") legible
 S x=t
 S RPAT=bs_qt,RREP=qt D REP S x=ov
 S RPAT=bs_"n",RREP=$C(10) D REP S x=ov
 S RPAT=bs,RREP="" D REP S x=ov
 S ^WEB("tmp")=x Q
REP ; sustituye RPAT por RREP en x -> ov (todo $P, topes + $S)
 S c=0,p=0
 F i=1:1:6000  S p=$F(x,RPAT,$S(i=1:1,1:$S(p>0:p,1:99999999)))  I p>0 S c=c+1
 I c=0 S ov=x Q
 S ov=""
 F i=1:1:c  S ov=ov_$P(x,RPAT,i)_RREP
 S ov=ov_$P(x,RPAT,c+1)
 Q
ENT ; entidades HTML basicas en t
 S x=t
 S RPAT="&nbsp;",RREP=" " D REP S x=ov
 S RPAT="&amp;",RREP="&" D REP S x=ov
 S RPAT="&quot;",RREP=qt D REP S x=ov
 S RPAT="&#39;",RREP=qt D REP S x=ov
 S RPAT="&lt;",RREP="" D REP S x=ov
 S RPAT="&gt;",RREP="" D REP S x=ov
 S t=x Q
