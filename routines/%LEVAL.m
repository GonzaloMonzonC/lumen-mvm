%LEVAL(A,B) ; Evaluación free por rondas (B1-B6) — task_206-bis F2 · 21-sep-2026
 ; D ^%LEVAL            → ronda normal: auto-gate ventana 03:00-06:59 + presupuesto 300/día
 ; D ^%LEVAL("f",N)     → forzar ahora hasta N modelos (def 2 · N=0 → todos)
 ; D ^%LEVAL("p",MODELO)→ probar 1 modelo e imprimir detalle (dev)
 ; D ^%LEVAL("m",MODELO)→ ronda COMPLETA de 1 modelo (batería+score, sin ventana)
 ; Batería v2: B1 vivo(2) · B2 rigor(1) · B3 código(1) · B4 tools(2) · B5 json(1) · B6 español(1)
 ; Slots idempotentes · reanudable · pacing en el MOTOR (LUMEN_LLM_PACE_MS)
 ; ⏱️ VELOCIDAD (fix 24-sep-2026) — la latencia la mide el MOTOR, no M:
 ;   $DEVICE("llm:lat",id) → "net_ms|total_ms" (net = SOLO el HTTP, medido DESPUÉS del
 ;   pacing: es lo que tarda el modelo; total = pacing+cola+HTTP). El id del future es el
 ;   token de la medida, así que no hay ambigüedad con forks en vuelo.
 ;   POR QUÉ NO $H: (1) da segundos ENTEROS → 200 ms y 900 ms puntúan los dos 0, justo
 ;   donde se distinguen los buenos; (2) el delta incluía el pacing (3 s × reintentos);
 ;   (3) el resume REINICIA LOCALES → un tb0 perdido hacía `$H(2)-0` = segundos desde
 ;   medianoche: los «lat=47802s» del informe eran la HORA (13:16:42), no una latencia.
 ;   La medida se guarda por ronda en slots (m,r,k,"ms*") y el SCORE los suma → el replay
 ;   del cuerpo reescribe el MISMO slot con la MISMA medida: no puede inflar el acumulado.
 ; ⚠ Reglas M-Light aprendidas (21-sep): NO `D  Q` (parsea raro) · NO `D label` con $DEVICE
 ;   dentro (replay ×9) · NO `G label` (unknown label) · $O puede avanzar en replays →
 ;   recolectar la lista ANTES (sin devices) y procesar con F de índice FIJO.
 ; ⚠ Un device por LÍNEA (nunca `S x=$DEVICE(...)` + `I cond` en la misma línea) y sin `N`
 ;   en el cuerpo con devices: el resume reinicia locales.
 S bat=$G(^LEVAL("bateria")) I bat="" S ^LEVAL("bateria")="v2"
 S R=+$G(^LEVAL("rondas")) I R<1 S R=2 S ^LEVAL("rondas")=R
 S yd=$P($H,",",1)
 S skip=1
 I $G(A)="p" S skip=0
 I skip=0 S pm=$G(B),pp="openrouter" I $E($G(B),1,4)="tom/" S pp="tom",pm=$P($G(B),"/",2)
 I skip=0 S r1=$DEVICE("llm:call","responde solo: ok","",pp,pm) W "B1: [",$E(r1,1,80),"]",!
 I skip=0 S r2=$DEVICE("llm:call","(a) 7*6=","",pp,pm) W "B2: [",$E(r2,1,80),"]",!
 I skip=0 S b4=$DEVICE("llm:probe",$G(B),"¿Qué hora es? Usa la herramienta get_time.") W "B4: [",$E(b4,1,80),"]",!
 I skip=0 Q
 I $G(A)="",$P($H,",",2)\3600<3 W "eval: fuera de ventana 03-06h (usa ^%LEVAL(""f"",N))",! Q
 I $G(A)="",$P($H,",",2)\3600>6 W "eval: fuera de ventana 03-06h (usa ^%LEVAL(""f"",N))",! Q
 S modo=$G(A),max=+$G(B)
 I modo="f",+$G(B)=0 S max=99
 I modo="f",max<1 S max=2
 I modo="",max=0 S max=6
 ; --- recolectar candidatos en LISTA-PIPE escalar (patrón %ME: sin arrays, sin $O en el proceso) ---
 ;    ⚠ Sin Q dentro del dot-F: en M-Light el Q TERMINA el bucle (no salta iteración)
 S mxsc=0,ms1=""
 F  S ms1=$O(^LEVAL("score",ms1)) Q:ms1=""  D
 . I +$G(^LEVAL("score",ms1))>mxsc S mxsc=+$G(^LEVAL("score",ms1))
 S umb=+$G(^LEVAL("umbral")) I umb=0,mxsc>0 S umb=mxsc*0.8
 ; ⚠️ Los `puntuado` NO entran en la lista de lote — y antes se les dejaba entrar
 ; (criterio de refresco a 7 días) para que el guard de abajo los saltara con `Q`:
 ; como en M-Light el `Q` dentro del dot-F TERMINA el bucle, el primer puntuado
 ; cortaba el lote entero y los candidatos siguientes quedaban SIN MEDIR, en silencio.
 ; Medido el 24-sep-2026 (`eval: 0 modelo(s)` con dos `pendiente` detrás sin tocar).
 ; El refresco a 7 días queda como DECISIÓN de política (medirse de nuevo exige no
 ; bajar el estado a r1, o %LAPL —que filtra por estado— deja de ver el modelo);
 ; mientras tanto la vía para re-evaluar UN modelo es D ^%LEVAL("m",MODELO) tras
 ; limpiar su estado (`S ^LEVAL("cand",m,"estado")="pendiente"`).
 S lista="",nl=0,mm=""
 F  S mm=$O(^LEVAL("cand",mm)) Q:mm=""  D
 . S es=$G(^LEVAL("cand",mm,"estado"))
 . S el=0
 . I es="pendiente" S el=1
 . I es="r1" S el=1
 . I el=1 S nl=nl+1,lista=lista_mm_"|"
 ; modo "m" (F4.2): ronda COMPLETA de UN modelo concreto (forzar evaluación) — D ^%LEVAL("m","tom/FAST")
 I modo="m" S lista=$G(B)_"|",nl=1,max=1
 ; --- procesar rondas (índice FIJO + $P sobre escalar; devices inline) ---
 S cnt=0,done=0
 F ii=1:1:nl D
 . I done Q
 . I cnt>=max S done=1 Q
 . S cap=+$G(^LEVAL("cap")) I cap=0 S cap=300 I +$G(^LEVAL("presu",yd))>=cap S done=1 Q
 . S m=$P(lista,"|",ii)
 . I m="" Q
 . S prov=$G(^LEVAL("cand",m,"prov"))
 . I prov="" S prov="openrouter"
 . S mm=m
 . I prov="tom" S mm=$P(m,"/",2)
 . S est=$G(^LEVAL("cand",m,"estado"))
 . ; Continuar SOLO una ronda a medias. OJO: "puntuado" NO es una ronda a medias. Tratarlo
 . ; como tal reiniciaba rk a 1 -> el estado caia de "puntuado" a "r1" y %LAPL, que filtra
 . ; por estado, dejaba de ver un modelo YA puntuado (stealth/space-bunny-alpha, score 10,
 . ; quedaba invisible). Medido el 24-sep-2026. El refresco de 7 dias lo hace %LEVAL completo.
 . I est="puntuado" W "  ",m," · ya puntuado (score ",$G(^LEVAL("score",m)),") — no se re-puntua. Para forzarlo: S ^LEVAL(""cand"",m,""estado"")=""pendiente"" y D ^%LEVAL(""m"",m) ",R," veces (rondas=",R,")",! Q
 . S rk=1 I est="r1" S rk=+$G(^LEVAL("cand",m,"rk"))+1
 . S int=0,ok=0,r1=""
 . ; --- B1 (vivo) — fork+await+lat: el id del future ES el token de la medida ---
 . F i=1:1:3 D
 . . I ok Q
 . . S idb=$DEVICE("llm:fork","responde solo: ok","",prov,mm)
 . . S r1=$DEVICE("llm:await",idb)
 . . S ltb=$DEVICE("llm:lat",idb)
 . . S int=i,ok=($L(r1)>0)&($E(r1,1,9)'="LLM_ERROR")&($E(r1,1,4)'="HTTP")
 . . I ok S ^LEVAL("cand",m,"r",rk,"msb")=+$P(ltb,"|",1),^LEVAL("cand",m,"r",rk,"msbt")=+$P(ltb,"|",2)
 . I 'ok D
 . . S ^LEVAL("cand",m,"estado")="descartado"
 . . S ^LEVAL("cand",m,"r",rk,"ok")=0
 . . S ^LEVAL("cand",m,"r",rk,"int")=int
 . . S ^LEVAL("presu",yd)=+$G(^LEVAL("presu",yd))+int
 . . W "  ",m," · r",rk," MUERTO (",int," intento/s)",!
 . I ok D
 . . S id2=$DEVICE("llm:fork","(a) 7*6= (b) en cinco palabras, qué es una ciudad de libros","",prov,mm)
 . . S id3=$DEVICE("llm:fork","¿Qué imprime exactamente este código Python: print('hola'[::-1])? Responde solo el resultado.","",prov,mm)
 . . S id5=$DEVICE("llm:fork","Responde SOLO con este texto exacto, sin nada más: {""ok"":true}","",prov,mm)
 . . S id6=$DEVICE("llm:fork","Explica en 2 frases qué es un nodo en el ecosistema Lumen.","",prov,mm)
 . . S r2=$DEVICE("llm:await",id2)
 . . S q2=$DEVICE("llm:lat",id2)
 . . S r3=$DEVICE("llm:await",id3)
 . . S q3=$DEVICE("llm:lat",id3)
 . . S r5=$DEVICE("llm:await",id5)
 . . S q5=$DEVICE("llm:lat",id5)
 . . S r6=$DEVICE("llm:await",id6)
 . . S q6=$DEVICE("llm:lat",id6)
 . . S ^LEVAL("cand",m,"r",rk,"ms2")=+$P(q2,"|",1)
 . . S ^LEVAL("cand",m,"r",rk,"ms3")=+$P(q3,"|",1)
 . . S ^LEVAL("cand",m,"r",rk,"ms5")=+$P(q5,"|",1)
 . . S ^LEVAL("cand",m,"r",rk,"ms6")=+$P(q6,"|",1)
 . . S b4=$DEVICE("llm:probe",m,"¿Qué hora es? Usa la herramienta get_time.")
 . . S p=2
 . . ; --- DESGLOSE POR TEMA (v2.1, 24-sep-2026) ─────────────────────────────────
 . . ; Se guardan los PUNTOS PARCIALES de cada prueba, no sólo el total en bloque.
 . . ; Motivo: `pts` mezcla math+código+tools+json+prosa en un número, así que un
 . . ; modelo que sabe 7×6 y escribe fatal sale con q=10 igual que uno redondo.
 . . ; Con los parciales por ronda, los perfiles de tarea (lumen-code/fast/deep) se
 . . ; derivan de datos YA medidos — sin re-evaluar y sin gastar una llamada.
 . . ; NO cambia el cálculo de `p`: los mismos criterios, en el mismo orden.
 . . S tB2=0,tB3=0,tB4=0,tB5=0,tB6=0
 . . I $F(r2,"42")>0 S p=p+1,tB2=1
 . . I $F(r3,"aloh")>0 S p=p+1,tB3=1
 . . I $E(b4,1,3)="TC:" S p=p+2,tB4=2
 . . I $F(r5,"{""ok"":true}")>0 S p=p+1,tB5=1
 . . S l6=$L(r6)
 . . I l6>40&(l6<800) S p=p+1,tB6=1
 . . S ^LEVAL("cand",m,"r",rk,"tB2")=tB2,^LEVAL("cand",m,"r",rk,"tB3")=tB3
 . . S ^LEVAL("cand",m,"r",rk,"tB4")=tB4,^LEVAL("cand",m,"r",rk,"tB5")=tB5
 . . S ^LEVAL("cand",m,"r",rk,"tB6")=tB6
 . . ; B6 guarda además la LONGITUD (para ver si el español es de 41 chars y pasa por
 . . ; los pelos — dato que el sí/no de 1 punto esconde).
 . . S ^LEVAL("cand",m,"r",rk,"lB6")=l6
 . . S ^LEVAL("cand",m,"r",rk,"ok")=1
 . . S ^LEVAL("cand",m,"r",rk,"pts")=p
 . . S ^LEVAL("cand",m,"r",rk,"int")=int
 . . S ^LEVAL("cand",m,"rk")=rk
 . . S ^LEVAL("cand",m,"estado")="r"_rk
 . . I rk>=R S ^LEVAL("cand",m,"estado")="puntuado",^LEVAL("cand",m,"refresco")=$P($H,",",1) D SCORE(m,R)
 . . S ^LEVAL("presu",yd)=+$G(^LEVAL("presu",yd))+int+5
 . . W "  ",m," · r",rk," · ",p,"/8 pts · B4=",$E(b4,1,14)," · ms=",$G(^LEVAL("cand",m,"r",rk,"msb")),"/",$G(^LEVAL("cand",m,"r",rk,"ms2")),"/",$G(^LEVAL("cand",m,"r",rk,"ms3")),"/",$G(^LEVAL("cand",m,"r",rk,"ms5")),"/",$G(^LEVAL("cand",m,"r",rk,"ms6")),!
 . S cnt=cnt+1
 W "eval: ",cnt," modelo(s) · presu=",+$G(^LEVAL("presu",yd)),"/300",!
 Q
SCORE(mod,R) ; score = calidad (media pts×10/8 − 0.25×reintentos) PONDERADA con velocidad
 ; F5.3 (24-sep-2026): la velocidad sale de las ms REALES del motor (slots por ronda
 ; "msb|ms2|ms3|ms5|ms6" en MILISEGUNDOS), no de un acumulador latl que el replay del
 ; cuerpo podía inflar. Umbrales en ms: <=2s→10 · <=5s→8 · <=10s→6 · <=20s→4 · >20s→2.
 ; latl/latn se REESCRIBEN aquí (suma y nº de medidas, en ms) para el panel/%COGEV.
 N k,st,sp,sn,sc,ll,ln,v,avg,vp
 S st=0,sp=0,sn=0
 F k=1:1:R S st=st+$G(^LEVAL("cand",mod,"r",k,"pts")),sp=sp+1
 F k=1:1:R I +$G(^LEVAL("cand",mod,"r",k,"int"))>1 S sn=sn+1
 S sc=st/sp*10/8
 I sn>0 S sc=sc-(0.25*sn)
 S ll=0,ln=0
 F k=1:1:R S v=+$G(^LEVAL("cand",mod,"r",k,"msb")) I v>0 S ll=ll+v,ln=ln+1
 F k=1:1:R S v=+$G(^LEVAL("cand",mod,"r",k,"ms2")) I v>0 S ll=ll+v,ln=ln+1
 F k=1:1:R S v=+$G(^LEVAL("cand",mod,"r",k,"ms3")) I v>0 S ll=ll+v,ln=ln+1
 F k=1:1:R S v=+$G(^LEVAL("cand",mod,"r",k,"ms5")) I v>0 S ll=ll+v,ln=ln+1
 F k=1:1:R S v=+$G(^LEVAL("cand",mod,"r",k,"ms6")) I v>0 S ll=ll+v,ln=ln+1
 S ^LEVAL("cand",mod,"latl")=ll,^LEVAL("cand",mod,"latn")=ln
 S vp=0,avg=0
 I ln>0 S avg=ll/ln
 I ln>0,avg<=2000 S vp=10
 I ln>0,avg>2000,avg<=5000 S vp=8
 I ln>0,avg>5000,avg<=10000 S vp=6
 I ln>0,avg>10000,avg<=20000 S vp=4
 I ln>0,avg>20000 S vp=2
 ; SIEMPRE se escribe el desglose (antes, con ln=0, no se escribía q/v y quedaban scores
 ; «sin desglose» — poolside/laguna, lyria-3-pro: mismo patrón de dato escrito por una
 ; pieza y leído por otra esperando otra cosa). Sin medida vp=0 y NO se pondera velocidad.
 S ^LEVAL("score",mod,"q")=sc,^LEVAL("score",mod,"v")=vp,^LEVAL("score",mod,"ms")=avg
 I ln>0 S sc=sc*0.8+vp*0.2
 S ^LEVAL("score",mod)=sc
 S ^LEVAL("score",mod,"t")=$P($H,",",1)
 ; --- AGREGADO POR TEMA (v2.1, 24-sep-2026) ──────────────────────────────────
 ; Media de los puntos parciales por ronda -> ^LEVAL("tema",mod,<tema>) normalizado 0..10.
 ; De aquí salen los PERFILES DE TAREA sin re-evaluar ni gastar llamadas:
 ;   code  = B3 (invertir string Python)        tools = B4 (tool_calls)
 ;   json  = B5 (formato exacto)                prosa = B6 (español 2 frases)
 ;   math  = B2 (7*6)                           vivo  = B1 (responde)
 ; Es un AGREGADO ADITIVO: no cambia `sc` ni el orden actual de la cadena.
 ; Falta de medida = tema ausente (el lector decide, igual que hace %LAPL con ^LCOG).
 N s2,s3,s4,s5,s6,n2,n3,n4,n5,n6,k2
 S s2=0,s3=0,s4=0,s5=0,s6=0,n2=0,n3=0,n4=0,n5=0,n6=0
 F k2=1:1:R D
 . I $D(^LEVAL("cand",mod,"r",k2,"tB2")) S s2=s2+$G(^LEVAL("cand",mod,"r",k2,"tB2")),n2=n2+1
 . I $D(^LEVAL("cand",mod,"r",k2,"tB3")) S s3=s3+$G(^LEVAL("cand",mod,"r",k2,"tB3")),n3=n3+1
 . I $D(^LEVAL("cand",mod,"r",k2,"tB4")) S s4=s4+$G(^LEVAL("cand",mod,"r",k2,"tB4")),n4=n4+1
 . I $D(^LEVAL("cand",mod,"r",k2,"tB5")) S s5=s5+$G(^LEVAL("cand",mod,"r",k2,"tB5")),n5=n5+1
 . I $D(^LEVAL("cand",mod,"r",k2,"tB6")) S s6=s6+$G(^LEVAL("cand",mod,"r",k2,"tB6")),n6=n6+1
 I n2>0 S ^LEVAL("tema",mod,"math")=s2/n2*10
 I n3>0 S ^LEVAL("tema",mod,"code")=s3/n3*10
 I n4>0 S ^LEVAL("tema",mod,"tools")=s4/n4*5
 I n5>0 S ^LEVAL("tema",mod,"json")=s5/n5*10
 I n6>0 S ^LEVAL("tema",mod,"prosa")=s6/n6*10
 S ^LEVAL("tema",mod,"vivo")=1
 S ^LEVAL("tema",mod,"t")=$P($H,",",1)
 Q
