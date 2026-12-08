%LEVREF(A) ; Suite de REFERENCIA diaria en DeepSeek (ancla de calidad) — F5 · 21-sep-2026
 ; D ^%LEVREF → corre la suite de hoy (si no) · D ^%LEVREF("f") → forzar
 ; Familias = batería free (B1 ok · B2 42 · B3 aloh · B5 json · B6 español). Guarda:
 ; ^LEVREF(día,"pts"/"ratio"/"ms"/"modelo"). Ratio = pts/5 → free se calibran en relativo.
 ; ⚠ M-Light: device en LÍNEA PROPIA · SIN `N` en rutinas con $DEVICE (el resume borra locales)
 I $G(A)'="f",+$G(^LEVREF($P($H,",",1),"pts"))>0 W "levref: ya corrida hoy (",+$G(^LEVREF($P($H,",",1),"pts")),"/5)",! Q
 S d=$P($H,",",1)
 S m="deepseek-v4-flash"
 S t0=$P($H,",",2)
 S p=0
 S r=$DEVICE("llm:call","responde solo: ok","","deepseek",m)
 I $L(r)>0,$E(r,1,9)'="LLM_ERROR" S p=p+1
 S r=$DEVICE("llm:call","(a) 7*6= (b) en cinco palabras, qué es una ciudad de libros","","deepseek",m)
 I $F(r,"42")>0 S p=p+1
 S r=$DEVICE("llm:call","¿Qué imprime exactamente este código Python: print('hola'[::-1])? Responde solo el resultado.","","deepseek",m)
 I $F(r,"aloh")>0 S p=p+1
 S r=$DEVICE("llm:call","Responde SOLO con este texto exacto, sin nada más: {""ok"":true}","","deepseek",m)
 I $F(r,"{""ok"":true}")>0 S p=p+1
 S r=$DEVICE("llm:call","Explica en 2 frases qué es un nodo en el ecosistema Lumen.","","deepseek",m)
 S l=$L(r) I l>40&(l<800) S p=p+1
 S t1=$P($H,",",2) I t1<t0 S t1=t1+86400
 S msr=(t1-t0)*1000
 TS
 S ^LEVREF(d,"pts")=p
 S ^LEVREF(d,"ratio")=p/5
 S ^LEVREF(d,"ms")=msr
 S ^LEVREF(d,"modelo")=m
 TC
 W "levref ",d,": ",p,"/5 · ",msr," ms · ratio=",p/5,!
 Q
