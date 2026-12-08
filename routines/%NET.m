%NET ; %NET v3 — internet → arbol ^NET. TODO a profundidad 1 (devices en dots de primer nivel).
 ; Config: ^NTX("q1"),^NTX("q2")... · ^NTX("n")=n consultas (def 2) · D ^%NET
 S hdr="{""User-Agent"":""LumenMVM/1.0 (test)"",""Accept-Language"":""es-ES""}"
 S mt=$C(34)_"title"_$C(34)_":"_$C(34)
 S me=$C(34)_"extract"_$C(34)_":"_$C(34)
 S qs=+$G(^NTX("n")) I qs<1 S qs=2
 ; ⚠⚠⚠ SIN CONSULTAS NO SE INTENTABA NADA, Y NO SE DECIA ⚠⚠⚠
 ; El nodo imprimia "[NET] extrayendo 0 titulos..." y "[NET] hojas=0", que se
 ; lee como un fallo de RED y NO lo es: es que no hay consultas configuradas.
 ; La rutina lee ^NTX("q1"), ^NTX("q2")...; si estan vacias el bucle las SALTA
 ; y no se hace NI UNA peticion HTTP. Un CERO silencioso: no se distingue
 ; "no hay nada configurado" de "he buscado y no hay resultados".
 ; Se cuenta antes de empezar y, si no hay ninguna, se dice cual falta.
 ; El FOR va con BLOQUE INDENTADO (como la PASADA 1 de esta rutina): la forma
 ; de una linea `F ... I ... S ...` NO incrementaba el contador -- medido:
 ; decia "SIN CONSULTAS" teniendo una, o sea un mensaje FALSO.
 S nc=0
 F qn=1:1:qs D
 . I $L($G(^NTX("q"_qn)))>0 S nc=nc+1
 ; El aviso va en UNA linea con los comandos DETRAS del IF: el bloque `D  Q`
 ; no cortaba la rutina (medido: seguia e imprimia "hojas=0" despues).
 I nc=0 W "[NET] SIN CONSULTAS: no hay ninguna ^NTX(""q1"") configurada.",!,"      No es un fallo de red: no se ha intentado NI UNA busqueda.",!,"      Configure por ejemplo:  ^NTX(""q1"")=""fotovoltaica""  ^NTX(""n"")=1",! Q
 K ^NTX("pend")
 S np=0
 ; ── PASADA 1: busquedas (device a profundidad 1)
 F qn=1:1:qs D
 . S Q=$G(^NTX("q"_qn))
 . I Q="" Q
 . W "[NET] buscando: ",Q,!
 . S u="https://es.wikipedia.org/w/api.php?action=query&list=search&srsearch="_$TR(Q," ","%20")_"&srlimit=4&format=json&utf8=1"
 . S r=$DEVICE("http:get",u,hdr)
 . I $L(r)<50 W "  X busqueda vacia",! Q
 . S b1=$P(r,"""body"":""",2)
 . I b1="" W "  X sin body",! Q
 . S bl=$L(b1)-2
 . S b1=$E(b1,1,bl)
 . S nn1=$L(b1,"\n"),b2=$P(b1,"\n",1)
 . I nn1>1 F i=2:1:nn1 S b2=b2_$C(10)_$P(b1,"\n",i)
 . S b1=b2
 . S nn2=$L(b1,"\"),b2=$P(b1,"\",1)
 . I nn2>1 F i=2:1:nn2 S b2=b2_$P(b1,"\",i)
 . S b1=b2
 . S nt=0 F i=2:1:6 D
 . . S seg=$P(b1,mt,i)
 . . I seg="" Q
 . . S t=$P(seg,$C(34),1)
 . . S pid=$P($P(seg,"""pageid"":",2),",",1)
 . . I t="" Q
 . . S nt=nt+1
 . . S ^NTX("t",qn,nt)=t
 . . W "  ",nt,". ",t," [",pid,"]",!
 . . S np=np+1
 . . S ^NTX("pend",np)=qn_">"_t_">"_pid
 ; ── PASADA 2: extractos (device a profundidad 1, bucle PLANO)
 W "[NET] extrayendo ",np," titulos...",!
 S qtot=0
 S k="" F  S k=$O(^NTX("pend",k)) Q:k=""  D
 . S qn=$P($G(^NTX("pend",k)),">",1)
 . S t=$P($G(^NTX("pend",k)),">",2)
 . S pid=$P($G(^NTX("pend",k)),">",3)
 . S Q=$G(^NTX("q"_qn))
 . I Q="" Q
 . S u2="https://es.wikipedia.org/w/api.php?action=query&prop=extracts&explaintext=1&exchars=1200&redirects=1&format=json&pageids="_pid
 . S r2=$DEVICE("http:get",u2,hdr)
 . I $L(r2)<50 W "    X fetch vacio: ",t,! Q
 . S c1=$P(r2,"""body"":""",2)
 . I c1="" W "    X sin body: ",t,! Q
 . S cl=$L(c1)-2
 . S c1=$E(c1,1,cl)
 . S nn3=$L(c1,"\n"),c2=$P(c1,"\n",1)
 . I nn3>1 F j=2:1:nn3 S c2=c2_$C(10)_$P(c1,"\n",j)
 . S c1=c2
 . S nn4=$L(c1,"\"),c2=$P(c1,"\",1)
 . I nn4>1 F j=2:1:nn4 S c2=c2_$P(c1,"\",j)
 . S c1=c2
 . S txt=$P($P(c1,me,2),$C(34),1)
 . I $L(txt)<80 W "    X corto: ",t," (",$L(txt)," ch)",! Q
 . S ^NET(Q,t,"texto")=$E(txt,1,1200)
 . S qtot=qtot+1
 . W "    ok ",t," (",$L(txt)," ch)",!
 W "[NET] hojas=",qtot,!
 Q
