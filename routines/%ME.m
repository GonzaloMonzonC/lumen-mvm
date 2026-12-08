%ME ; %ME · modo test: re-prueba TODA la cadena (marca las configs nuevas) y CANTA su opinion a cadences
 ; 1) jala la cadena curada (URL de cadences, igual que %ML)
 ; 2) diff contra ^LLMFREE → modelos NUEVOS (configs nuevas)
 ; 3) prueba la CADENA ENTERA con llm:call (MODO TEST / reprueba)
 ; 4) reporta a cadences (http:post con X-LLM-Token): resultados por modelo
 ; 5) aplica la cadena curada (>=3 modelos; el orden curado manda)
 ; Tokens: ^CONFIG("llm_token") · URL reporte: ^CONFIG("llmfree_reporte")
 ; fix 18-sep: $E(x,1) es HASTA-FINAL (M clásico) — primer char = $E(x,1,1)
 S u=$G(^CONFIG("llmfree_url"))
 I u="" S u="https://libros.cadenceslab.com/modelos-free/cadena.json"
 S hdr="{""User-Agent"":""Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1"",""Accept-Language"":""es-ES,es;q=0.9""}"
 S r=$DEVICE("http:get",u,hdr)
 I $F(r,"""ok"":true")=0 W "cadences: sin respuesta del curador",! Q
 S bs=$C(92),qt=$C(34)
 S pos=$F(r,"cadena_pipe") I pos=0 W "cadences: json sin cadena",! Q
 S v=$E(r,pos,$L(r)),c=$F(v,":") I c=0 W "cadences: json sin cadena",! Q
 S v=$E(v,c,$L(v))
 I $E(v,1,1)=bs S v=$E(v,2,$L(v))
 I $E(v,1,1)=qt S v=$E(v,2,$L(v))
 S lista=$P(v,bs,1)
 S n=$L(lista)-$L($TR(lista,"|",""))+1
 I n<3 W "cadences: cadena demasiado corta (",n,")",! Q
 ; --- diff: que modelos de la lista NO estan en ^LLMFREE (configs nuevas) ---
 S ex="" F j=1:1:20 S t=$G(^LLMFREE(j)) I t'="" S ex=ex_t_"|"
 S nuevos="",sep="" F i=1:1:n S nm=$P(lista,"|",i) I $F("|"_ex,nm_"|")=0 S nuevos=nuevos_sep_nm,sep="|"
 S k=$L(nuevos)-$L($TR(nuevos,"|",""))+1
 I nuevos'="" W "MODO TEST: ",k," config nueva(s) detectada(s)",!
 ; --- probar TODA la cadena vigente (slots idempotentes: el $DEVICE va por slices y re-ejecuta el cuerpo) ---
 F i=1:1:n S m=$P(lista,"|",i),r2=$DEVICE("llm:call","responde solo: ok","","openrouter",m),ok=($L(r2)>0)*($E(r2,1,9)'="LLM_ERROR")*($E(r2,1,4)'="HTTP") S ^MEt(i)=ok
 S rep="" F i=1:1:n S rep=rep_$P(lista,"|",i)_";"_$G(^MEt(i))_"|" W "  ",$P(lista,"|",i)," = ",$G(^MEt(i)),!
 K ^MEt
 ; --- aplicar la cadena curada ---
 TS
 K ^LLMFREE
 F i=1:1:n S ^LLMFREE(i)=$P(lista,"|",i)
 TC
 W "cadena aplicada: ",n," modelos",!
 ; --- cantar la opinion a cadences ---
 S ru=$G(^CONFIG("llmfree_reporte"))
 I ru="" S ru="https://cadences.app/api/llmfree/reporte"
 S tok=$G(^CONFIG("llm_token"))
 I tok="" W "opinion: sin ^CONFIG(llm_token) — no se reporta",! Q
 S nodo=$G(^CONFIG("nodo_nombre")) I nodo="" S nodo=$G(^SYSINFO("nodo")) I nodo="" S nodo="nodo"
 S carr="",sep="" F i=1:1:n S carr=carr_sep_qt_$P(lista,"|",i)_qt,sep=","
 S rr=$TR(rep,bs,"")  ; sin barras en el json
 S body="{"_qt_"origen"_qt_":"_qt_"nodo:"_nodo_qt_","_qt_"cadena"_qt_":["_carr_"],"_qt_"pruebas"_qt_":"_qt_rr_qt_","_qt_"nota"_qt_":"_qt_"modo test %ME"_qt_"}"
 S ph="{"_qt_"Content-Type"_qt_":"_qt_"application/json"_qt_","_qt_"X-LLM-Token"_qt_":"_qt_tok_qt_"}"
 S pr=$DEVICE("http:post",ru,body,ph)
 I $F(pr,"""ok"":true")>0 W "opinion enviada a cadences ✓",! Q
 W "opinion: respuesta ",$E(pr,1,140),!
 Q
