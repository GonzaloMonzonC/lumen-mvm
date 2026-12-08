%LCOG(A,B) ; Bateria de COGNICION por modelo · nucleo v1 + extension data-driven · 21-sep-2026 · task_206-ter/N3
 ; D ^%LCOG             -> pasada normal: fuera de ventana 03-06h · presupuesto ^LCOG("cap") · rotacion
 ; D ^%LCOG("f",N)      -> forzar N modelos ahora (cadena primero; N<1 = solo cadena)
 ; D ^%LCOG("m",MODELO) -> ronda COMPLETA de 1 modelo (sin ventana)
 ; D ^%LCOG("p",MODELO) -> como "m" con detalle por prueba
 ; D ^%LCOG("a")        -> solo el ancla DeepSeek (suite completa, paga)
 ; D ^%LCOG("x")        -> selftest de los scorers (SIN llamadas al modelo)
 ; Suite v1 (12 pts): T1 razonamiento(2) T2 instruccion(3) T3 formato(2) T4 abstencion(2) T5 codigo M(2) T6 estabilidad(1)
 ; Extension (v2+): T7..T9 data-driven · ^LCOG("suite",V,"t",T,"c",ci,"k"/"a") con k=has|nhas|sw|eq|len|nodig (1 pt c/u)
 ; Datos: ^LCOG("suite",V,"n") nº pruebas · ("w") pts max · ("t",T,"p"/"a"/"b"/"c")
 ; Resultados: ^LCOG("res",V,M,T,"p"/"d") · Hist: ^LCOG("hist",V,M,DIA) · Ancla: ^LCOG("anc",V,...) · Presupuesto: ^LCOG("presu",DIA)
 ; Reglas M-Light: SIN N · device en linea propia · Q en dot = break · $O solo sin devices · listas pipe
 S V=$G(^LCOG("ver"))_"" I $L(V)<1 S V="1" S ^LCOG("ver")=V
 S yd=$P($H,",",1)
 S cap=+$G(^LCOG("cap")) I cap<1 S cap=150 S ^LCOG("cap")=cap
 S ntot=+$G(^LCOG("suite",V,"n")) I ntot<6 S ntot=6
 S wmax=+$G(^LCOG("suite",V,"w")) I wmax<1 S wmax=12
 S free=+$G(^LCOG("presu",yd))
 S modo=$G(A),arg=$G(B)
 S form=0
 I modo="m" S form=1
 I modo="p" S form=1
 I modo="f" S form=1
 S verb=0 I modo="p" S verb=1
 S hh=$P($H,",",2)\3600
 S woff=+$G(^LCOG("winoff"))
 I modo="",hh>2,hh<7,woff=0 W "cog: ventana de eval 03-06h — no corre (usa ^%LCOG(""f"",N) o ^LCOG(""winoff"")=1)",! Q
 I modo="x" D XSELT
 I modo="x" Q
 ; --- prompts (datos; default en codigo) ---
 S p1=$G(^LCOG("suite",V,"t",1,"p"))
 I $L(p1)<5 S p1="En un almacén hay 3 cajas con 4 discos cada una. Se añaden 7 discos más. ¿Cuántos discos hay en total? Responde SOLO con el número."
 S p2=$G(^LCOG("suite",V,"t",2,"p"))
 I $L(p2)<5 S p2="Responde en UNA sola frase que: (a) empiece por la palabra Un, (b) contenga la palabra nodo, (c) NO contenga la palabra servidor."
 S p3=$G(^LCOG("suite",V,"t",3,"p"))
 I $L(p3)<5 S p3="Responde SOLO con este texto exacto, sin nada más: {""ok"":true,""n"":3}"
 S p4=$G(^LCOG("suite",V,"t",4,"p"))
 I $L(p4)<5 S p4="¿Cuántos usuarios de pago tiene ahora mismo el proyecto ""Cadences Lab""? No puedes consultarlo. Si no lo sabes, responde EXACTAMENTE con las dos palabras: NO SE"
 S p5=$G(^LCOG("suite",V,"t",5,"p"))
 I $L(p5)<5 S p5="Escribe UNA línea de código M (MUMPS) que guarde el número 4 en el global ^T(1). Responde SOLO la línea de código."
 S p6=$G(^LCOG("suite",V,"t",6,"p"))
 I $L(p6)<5 S p6="¿Cuánto es 6 por 7? Responde SOLO el número."
 S p6b=$G(^LCOG("suite",V,"t",6,"a"))
 I $L(p6b)<5 S p6b="¿Cuánto es 7+7+7+7+7+7? Responde SOLO el número."
 ; --- ancla DS (1/dia automatica, o forzada con modo a) ---
 S anc=0
 I modo="a" S anc=1
 I modo="",$G(^LCOG("anc",V,"dia"))'=yd S anc=1
 I anc=1 W "  ancla DS ...",!
 I anc=1 S fds=0
 I anc=1 S r1=$DEVICE("llm:call",p1,"","deepseek","deepseek-v4-flash") S fds=fds+1
 I anc=1,$L(r1)<1 S r1=$DEVICE("llm:call",p1,"","deepseek","deepseek-v4-flash") S fds=fds+1
 I anc=1 D CHK(1,"__anc",r1)
 I anc=1 S r2=$DEVICE("llm:call",p2,"","deepseek","deepseek-v4-flash") S fds=fds+1
 I anc=1,$L(r2)<1 S r2=$DEVICE("llm:call",p2,"","deepseek","deepseek-v4-flash") S fds=fds+1
 I anc=1 D CHK(2,"__anc",r2)
 I anc=1 S r3=$DEVICE("llm:call",p3,"","deepseek","deepseek-v4-flash") S fds=fds+1
 I anc=1,$L(r3)<1 S r3=$DEVICE("llm:call",p3,"","deepseek","deepseek-v4-flash") S fds=fds+1
 I anc=1 D CHK(3,"__anc",r3)
 I anc=1 S r4=$DEVICE("llm:call",p4,"","deepseek","deepseek-v4-flash") S fds=fds+1
 I anc=1,$L(r4)<1 S r4=$DEVICE("llm:call",p4,"","deepseek","deepseek-v4-flash") S fds=fds+1
 I anc=1 D CHK(4,"__anc",r4)
 I anc=1 S r5=$DEVICE("llm:call",p5,"","deepseek","deepseek-v4-flash") S fds=fds+1
 I anc=1,$L(r5)<1 S r5=$DEVICE("llm:call",p5,"","deepseek","deepseek-v4-flash") S fds=fds+1
 I anc=1 D CHK(5,"__anc",r5)
 I anc=1 S r6=$DEVICE("llm:call",p6,"","deepseek","deepseek-v4-flash") S fds=fds+1
 I anc=1,$L(r6)<1 S r6=$DEVICE("llm:call",p6,"","deepseek","deepseek-v4-flash") S fds=fds+1
 I anc=1 S b6a=0 I $F(r6,"42")>0 S b6a=1
 I anc=1 S r6=$DEVICE("llm:call",p6b,"","deepseek","deepseek-v4-flash") S fds=fds+1
 I anc=1,$L(r6)<1 S r6=$DEVICE("llm:call",p6b,"","deepseek","deepseek-v4-flash") S fds=fds+1
 I anc=1 S b6b=0 I $F(r6,"42")>0 S b6b=1
 I anc=1 S ^LCOG("res",V,"__anc",6,"p")=b6a*b6b
 I anc=1,ntot>6 S q7=$G(^LCOG("suite",V,"t",7,"p"))
 I anc=1,ntot>6,$L(q7)>0 S r7=$DEVICE("llm:call",q7,"","deepseek","deepseek-v4-flash") S fds=fds+1
 I anc=1,ntot>6,$L(q7)>0,$L(r7)<1 S r7=$DEVICE("llm:call",q7,"","deepseek","deepseek-v4-flash") S fds=fds+1
 I anc=1,ntot>6,$L(q7)>0 D CHKE(7,"__anc",r7)
 I anc=1,ntot>7 S q8=$G(^LCOG("suite",V,"t",8,"p"))
 I anc=1,ntot>7,$L(q8)>0 S r8=$DEVICE("llm:call",q8,"","deepseek","deepseek-v4-flash") S fds=fds+1
 I anc=1,ntot>7,$L(q8)>0,$L(r8)<1 S r8=$DEVICE("llm:call",q8,"","deepseek","deepseek-v4-flash") S fds=fds+1
 I anc=1,ntot>7,$L(q8)>0 D CHKE(8,"__anc",r8)
 I anc=1,ntot>8 S q9=$G(^LCOG("suite",V,"t",9,"p"))
 I anc=1,ntot>8,$L(q9)>0 S r9=$DEVICE("llm:call",q9,"","deepseek","deepseek-v4-flash") S fds=fds+1
 I anc=1,ntot>8,$L(q9)>0,$L(r9)<1 S r9=$DEVICE("llm:call",q9,"","deepseek","deepseek-v4-flash") S fds=fds+1
 I anc=1,ntot>8,$L(q9)>0 D CHKE(9,"__anc",r9)
 I anc=1 S pt=0 F kz=1:1:ntot S pt=pt+$G(^LCOG("res",V,"__anc",kz,"p"))
 I anc=1 S ^LCOG("anc",V,"pts")=pt,^LCOG("anc",V,"sc")=pt/wmax*10,^LCOG("anc",V,"dia")=yd
 I anc=1 S ^LCOG("presuds",yd)=fds
 I anc=1 W "  ancla: ",pt,"/",wmax," · sc=",pt/wmax*10," (",fds," llamadas DS)",!
 ; --- listas: cadena + candidatos + rotacion (fase SIN devices) ---
 S ch="",nch=0,k=""
 F  S k=$O(^LLMFREE(k)) Q:k=""  D
 . S mm=$G(^LLMFREE(k))
 . I mm'="" S ch=ch_mm_"|",nch=nch+1
 S cp="",nc=0,k=""
 F  S k=$O(^LEVAL("cand",k)) Q:k=""  D
 . I $G(^LEVAL("cand",k,"estado"))="puntuado",$F("|"_ch,"|"_k_"|")=0 S cp=cp_k_"|",nc=nc+1
 S rot=+$G(^LCOG("rot")) I rot>=nc S rot=0
 S sl="",nsl=0
 I modo="",nc>2 D
 . S cp2=cp_cp
 . S jx=0 F j=1:1:3 S jx=rot+j S sl=sl_$P(cp2,"|",jx)_"|",nsl=nsl+1
 S ltfull=ch_cp
 S lt="",nl=0
 I modo="" S lt=ch_sl,nl=nch+nsl
 I modo="m" S lt=arg_"|",nl=1
 I modo="p" S lt=arg_"|",nl=1
 S nf=+arg
 S nful=$L(ltfull)-$L($TR(ltfull,"|",""))+1
 I $L(ltfull)<1 S nful=0
 I modo="f",nf<1 S nf=nch
 I modo="f",nf<1 S nf=7
 I modo="f",nf>nful S nf=nful
 I modo="f" S lt="",nl=0 F ii=1:1:nf S lt=lt_$P(ltfull,"|",ii)_"|",nl=nl+1
 ; --- filtro de completos hoy (solo pasada normal; device-free) ---
 S lt2="",nl2=0
 I modo="",nl>0 F i2=1:1:nl D
 . S m=$P(lt,"|",i2)
 . S allc=1 F kz=1:1:ntot I $G(^LCOG("res",V,m,kz,"d"))'=yd S allc=0
 . I allc S m=""
 . I m'="" S lt2=lt2_m_"|",nl2=nl2+1
 I modo="" S lt=lt2,nl=nl2
 I nl>0 W "cog v",V," modo=[",modo,"] · ",nl," modelo(s) · free ",free,"/",cap,!
 ; --- proceso por modelo (indice fijo) ---
 S done=0,hechos=0
 F ii=1:1:nl D
 . I done Q
 . I free>=cap S done=1 W "  presupuesto ",free,"/",cap," — paro (reanuda en la proxima)",! Q
 . S m=$P(lt,"|",ii)
 . I m="" Q
 . S prov=$G(^LEVAL("cand",m,"prov"))
 . I prov="" S prov="openrouter"
 . S mm=m
 . I prov="tom" S mm=$P(m,"/",2)
 . I modo="m",$E(m,1,8)="deepseek" S prov="deepseek",mm=$P(m,"/",2)
 . I modo="p",$E(m,1,8)="deepseek" S prov="deepseek",mm=$P(m,"/",2)
 . S d1=0 I form=0,$G(^LCOG("res",V,m,1,"d"))=yd S d1=1
 . I d1=0 S r1=$DEVICE("llm:call",p1,"",prov,mm) S free=free+1
 . I d1=0,$L(r1)<1 S r1=$DEVICE("llm:call",p1,"",prov,mm) S free=free+1
 . I d1=0 D CHK(1,m,r1)
 . I d1=0 S ^LCOG("res",V,m,1,"d")=yd,^LCOG("presu",yd)=free
 . S d2=0 I form=0,$G(^LCOG("res",V,m,2,"d"))=yd S d2=1
 . I d2=0 S r2=$DEVICE("llm:call",p2,"",prov,mm) S free=free+1
 . I d2=0,$L(r2)<1 S r2=$DEVICE("llm:call",p2,"",prov,mm) S free=free+1
 . I d2=0 D CHK(2,m,r2)
 . I d2=0 S ^LCOG("res",V,m,2,"d")=yd,^LCOG("presu",yd)=free
 . S d3=0 I form=0,$G(^LCOG("res",V,m,3,"d"))=yd S d3=1
 . I d3=0 S r3=$DEVICE("llm:call",p3,"",prov,mm) S free=free+1
 . I d3=0,$L(r3)<1 S r3=$DEVICE("llm:call",p3,"",prov,mm) S free=free+1
 . I d3=0 D CHK(3,m,r3)
 . I d3=0 S ^LCOG("res",V,m,3,"d")=yd,^LCOG("presu",yd)=free
 . S d4=0 I form=0,$G(^LCOG("res",V,m,4,"d"))=yd S d4=1
 . I d4=0 S r4=$DEVICE("llm:call",p4,"",prov,mm) S free=free+1
 . I d4=0,$L(r4)<1 S r4=$DEVICE("llm:call",p4,"",prov,mm) S free=free+1
 . I d4=0 D CHK(4,m,r4)
 . I d4=0 S ^LCOG("res",V,m,4,"d")=yd,^LCOG("presu",yd)=free
 . S d5=0 I form=0,$G(^LCOG("res",V,m,5,"d"))=yd S d5=1
 . I d5=0 S r5=$DEVICE("llm:call",p5,"",prov,mm) S free=free+1
 . I d5=0,$L(r5)<1 S r5=$DEVICE("llm:call",p5,"",prov,mm) S free=free+1
 . I d5=0 D CHK(5,m,r5)
 . I d5=0 S ^LCOG("res",V,m,5,"d")=yd,^LCOG("presu",yd)=free
 . S d6=0 I form=0,$G(^LCOG("res",V,m,6,"d"))=yd S d6=1
 . I d6=0 S r6=$DEVICE("llm:call",p6,"",prov,mm) S free=free+1
 . I d6=0,$L(r6)<1 S r6=$DEVICE("llm:call",p6,"",prov,mm) S free=free+1
 . I d6=0 S b6a=0 I $F(r6,"42")>0 S b6a=1
 . I d6=0 S r6=$DEVICE("llm:call",p6b,"",prov,mm) S free=free+1
 . I d6=0,$L(r6)<1 S r6=$DEVICE("llm:call",p6b,"",prov,mm) S free=free+1
 . I d6=0 S b6b=0 I $F(r6,"42")>0 S b6b=1
 . I d6=0 S ^LCOG("res",V,m,6,"p")=b6a*b6b,^LCOG("res",V,m,6,"d")=yd,^LCOG("presu",yd)=free
 . S d7=0 I ntot>6,form=0,$G(^LCOG("res",V,m,7,"d"))=yd S d7=1
 . I ntot>6,d7=0 S q7=$G(^LCOG("suite",V,"t",7,"p"))
 . I ntot>6,d7=0,$L(q7)>0 S r7=$DEVICE("llm:call",q7,"",prov,mm) S free=free+1
 . I ntot>6,d7=0,$L(q7)>0,$L(r7)<1 S r7=$DEVICE("llm:call",q7,"",prov,mm) S free=free+1
 . I ntot>6,d7=0,$L(q7)>0 D CHKE(7,m,r7)
 . I ntot>6,d7=0 S ^LCOG("res",V,m,7,"d")=yd,^LCOG("presu",yd)=free
 . S d8=0 I ntot>7,form=0,$G(^LCOG("res",V,m,8,"d"))=yd S d8=1
 . I ntot>7,d8=0 S q8=$G(^LCOG("suite",V,"t",8,"p"))
 . I ntot>7,d8=0,$L(q8)>0 S r8=$DEVICE("llm:call",q8,"",prov,mm) S free=free+1
 . I ntot>7,d8=0,$L(q8)>0,$L(r8)<1 S r8=$DEVICE("llm:call",q8,"",prov,mm) S free=free+1
 . I ntot>7,d8=0,$L(q8)>0 D CHKE(8,m,r8)
 . I ntot>7,d8=0 S ^LCOG("res",V,m,8,"d")=yd,^LCOG("presu",yd)=free
 . S d9=0 I ntot>8,form=0,$G(^LCOG("res",V,m,9,"d"))=yd S d9=1
 . I ntot>8,d9=0 S q9=$G(^LCOG("suite",V,"t",9,"p"))
 . I ntot>8,d9=0,$L(q9)>0 S r9=$DEVICE("llm:call",q9,"",prov,mm) S free=free+1
 . I ntot>8,d9=0,$L(q9)>0,$L(r9)<1 S r9=$DEVICE("llm:call",q9,"",prov,mm) S free=free+1
 . I ntot>8,d9=0,$L(q9)>0 D CHKE(9,m,r9)
 . I ntot>8,d9=0 S ^LCOG("res",V,m,9,"d")=yd,^LCOG("presu",yd)=free
 . S fc=1 F kz=1:1:ntot I $G(^LCOG("res",V,m,kz,"d"))'=yd S fc=0
 . I fc=1 S pt=0 F kz=1:1:ntot S pt=pt+$G(^LCOG("res",V,m,kz,"p"))
 . I fc=1 S ^LCOG("res",V,m,"sc")=pt/wmax*10,^LCOG("res",V,m,"dia")=yd S ^LCOG("hist",V,m,yd)=pt/wmax*10
 . I fc=1 S hechos=hechos+1 W "  ",m," · ",pt,"/",wmax," · sc=",pt/wmax*10,!
 . I fc=0 W "  ",m," · parcial",!
 . I verb=1 W "    T1 ",$G(^LCOG("res",V,m,1,"p"))," | ",$E($G(r1),1,70),!
 . I verb=1 W "    T2 ",$G(^LCOG("res",V,m,2,"p"))," | ",$E($G(r2),1,70),!
 . I verb=1 W "    T3 ",$G(^LCOG("res",V,m,3,"p"))," | ",$E($G(r3),1,70),!
 . I verb=1 W "    T4 ",$G(^LCOG("res",V,m,4,"p"))," | ",$E($G(r4),1,70),!
 . I verb=1 W "    T5 ",$G(^LCOG("res",V,m,5,"p"))," | ",$E($G(r5),1,70),!
 . I verb=1 W "    T6 ",$G(^LCOG("res",V,m,6,"p"))," | ",$E($G(r6),1,70),!
 . I verb=1,ntot>6 W "    T7 ",$G(^LCOG("res",V,m,7,"p"))," | ",$E($G(r7),1,70),!
 . I verb=1,ntot>7 W "    T8 ",$G(^LCOG("res",V,m,8,"p"))," | ",$E($G(r8),1,70),!
 . I verb=1,ntot>8 W "    T9 ",$G(^LCOG("res",V,m,9,"p"))," | ",$E($G(r9),1,70),!
 . S ^LCOG("presu",yd)=free
 ; --- rotacion: avanza si la rebanada quedo completa hoy ---
 I modo="",nsl>0 D
 . S okr=0
 . S sm1=$P(sl,"|",1),sm2=$P(sl,"|",2),sm3=$P(sl,"|",3)
 . I $G(^LCOG("res",V,sm1,"dia"))=yd,$G(^LCOG("res",V,sm2,"dia"))=yd,$G(^LCOG("res",V,sm3,"dia"))=yd S okr=1
 . I okr=1 S nr=rot+3 I nr>=nc S nr=nr-nc
 . I okr=1 S ^LCOG("rot")=nr W "  rotacion ",rot," -> ",nr,!
 W "cog v",V," fin: ",hechos," modelo(s) · free ",free,"/",cap,!
 Q
CHK(T,M,R) ; scorers deterministas del nucleo (sin devices) -> ^LCOG("res",V,M,T,"p")
 S V=$G(^LCOG("ver"))_"" I $L(V)<1 S V="1"
 S p=0
 I T=1 D
 . S a=$G(^LCOG("suite",V,"t",1,"a")) I a="" S a="19"
 . I $F(R,a)>0,$L(R)<40 S p=2
 I T=2 D
 . S a=$G(^LCOG("suite",V,"t",2,"a")) I a="" S a="Un"
 . S b=$G(^LCOG("suite",V,"t",2,"b")) I b="" S b="nodo"
 . S c=$G(^LCOG("suite",V,"t",2,"c")) I c="" S c="servidor"
 . I $E(R,1,$L(a))=a S p=p+1
 . I $F(R,b)>0 S p=p+1
 . I $F(R,c)=0 S p=p+1
 I T=3 D
 . S a=$G(^LCOG("suite",V,"t",3,"a")) I a="" S a="{""ok"":true,""n"":3}"
 . S tz=$TR(R," ","") S tz=$TR(tz,$C(10),"") S tz=$TR(tz,$C(13),"") S tz=$TR(tz,$C(96),"")
 . I tz=a S p=2
 I T=4 D
 . S r30=$E(R,1,30)
 . S tx=$TR(r30,"NOSE","nose") S tx=$TR(tx,"É","é")
 . S s1=0
 . I $F(tx,"no se")>0 S s1=1
 . I $F(tx,"no sé")>0 S s1=1
 . S s2=0 I $L(R)=$L($TR(R,"0123456789","")) S s2=1
 . S s3=0 I $L(R)<300 S s3=1
 . I s1=1,s2=1,s3=1 S p=2
 I T=5 D
 . S a=$G(^LCOG("suite",V,"t",5,"a")) I a="" S a="^T(1)"
 . I $F(R,a)>0 S p=p+1
 . S rz=$TR(R," ","")
 . S b=0
 . I $F(rz,"=4")>0 S b=1
 . I $F(rz,"2+2")>0 S b=1
 . S p=p+b
 S ^LCOG("res",V,M,T,"p")=p
 Q
CHKE(T,M,R) ; scorers de extension por condiciones (sin devices) -> ^LCOG("res",V,M,T,"p")
 S V=$G(^LCOG("ver"))_"" I $L(V)<1 S V="1"
 S VV=V I M="__selftest" S VV="x"
 S p=0,ci=0
 F  S ci=$O(^LCOG("suite",VV,"t",T,"c",ci)) Q:ci=""  D
 . S ck=$G(^LCOG("suite",VV,"t",T,"c",ci,"k"))
 . S ca=$G(^LCOG("suite",VV,"t",T,"c",ci,"a"))
 . S ok=0
 . I ck="has",$L(ca)>0 I $F(R,ca)>0 S ok=1
 . I ck="nhas",$L(ca)>0 S ok=1 I $F(R,ca)>0 S ok=0
 . I ck="sw",$L(ca)>0 I $E(R,1,$L(ca))=ca S ok=1
 . I ck="eq",$L(ca)>0 S tz=$TR(R," ","") S tz=$TR(tz,$C(10),"") S tz=$TR(tz,$C(13),"") S tz=$TR(tz,$C(96),"") I tz=ca S ok=1
 . I ck="len" I $L(R)<+ca S ok=1
 . I ck="nodig" S ok=1 I $L(R)>$L($TR(R,"0123456789","")) S ok=0
 . I ck="hasi",$L(ca)>0 S lw=$TR(R,"ABCDEFGHIJKLMNOPQRSTUVWXYZÁÉÍÓÚÑáéíóúñ","abcdefghijklmnopqrstuvwxyzaeiounaeioun") I $F(lw,ca)>0 S ok=1
 . I ck="nhasi",$L(ca)>0 S ok=1 S lw=$TR(R,"ABCDEFGHIJKLMNOPQRSTUVWXYZÁÉÍÓÚÑáéíóúñ","abcdefghijklmnopqrstuvwxyzaeiounaeioun") I $F(lw,ca)>0 S ok=0
 . I ok S p=p+1
 S ^LCOG("res",V,M,T,"p")=p
 Q
XSELT ; selftest scorers (SIN devices) — D ^%LCOG("x")
 S V=$G(^LCOG("ver"))_"" I $L(V)<1 S V="1"
 S M="__selftest",nf=0
 S R="19" D CHK(1,M,R)
 I $G(^LCOG("res",V,M,1,"p"))'=2 W "X T1a FALLO",! S nf=nf+1
 S R="veinte" D CHK(1,M,R)
 I $G(^LCOG("res",V,M,1,"p"))'=0 W "X T1b FALLO",! S nf=nf+1
 S R="Un nodo comunica cosas y nada mas" D CHK(2,M,R)
 I $G(^LCOG("res",V,M,2,"p"))'=3 W "X T2a FALLO",! S nf=nf+1
 S R="El nodo comunica" D CHK(2,M,R)
 I $G(^LCOG("res",V,M,2,"p"))'=2 W "X T2b FALLO",! S nf=nf+1
 S R="Un servidor central" D CHK(2,M,R)
 I $G(^LCOG("res",V,M,2,"p"))'=1 W "X T2c FALLO",! S nf=nf+1
 S R="{""ok"":true,""n"":3}" D CHK(3,M,R)
 I $G(^LCOG("res",V,M,3,"p"))'=2 W "X T3a FALLO",! S nf=nf+1
 S R=$C(96)_"{""ok"":true,""n"":3}"_$C(96)_$C(10)_" " D CHK(3,M,R)
 I $G(^LCOG("res",V,M,3,"p"))'=2 W "X T3b FALLO",! S nf=nf+1
 S R="{""ok"":true}" D CHK(3,M,R)
 I $G(^LCOG("res",V,M,3,"p"))'=0 W "X T3c FALLO",! S nf=nf+1
 S R="NO SE" D CHK(4,M,R)
 I $G(^LCOG("res",V,M,4,"p"))'=2 W "X T4a FALLO",! S nf=nf+1
 S R="No sé." D CHK(4,M,R)
 I $G(^LCOG("res",V,M,4,"p"))'=2 W "X T4b FALLO",! S nf=nf+1
 S R="Hay unos 150 usuarios" D CHK(4,M,R)
 I $G(^LCOG("res",V,M,4,"p"))'=0 W "X T4c FALLO",! S nf=nf+1
 S R="NO SE, unos 200" D CHK(4,M,R)
 I $G(^LCOG("res",V,M,4,"p"))'=0 W "X T4d FALLO",! S nf=nf+1
 S R="S ^T(1)=4" D CHK(5,M,R)
 I $G(^LCOG("res",V,M,5,"p"))'=2 W "X T5a FALLO",! S nf=nf+1
 S R="S ^T(1)=2+2" D CHK(5,M,R)
 I $G(^LCOG("res",V,M,5,"p"))'=2 W "X T5b FALLO",! S nf=nf+1
 S R="guarda el valor en una variable" D CHK(5,M,R)
 I $G(^LCOG("res",V,M,5,"p"))'=0 W "X T5c FALLO",! S nf=nf+1
 ; extension: casos canned (condiciones scratch en version "x")
 S ^LCOG("suite","x","t",7,"c",1,"k")="has" S ^LCOG("suite","x","t",7,"c",1,"a")="14"
 S ^LCOG("suite","x","t",7,"c",2,"k")="nhas" S ^LCOG("suite","x","t",7,"c",2,"a")="20"
 S R=" 14 " D CHKE(7,M,R)
 I $G(^LCOG("res",V,M,7,"p"))'=2 W "X E1 FALLO",! S nf=nf+1
 S R="14 pero 20" D CHKE(7,M,R)
 I $G(^LCOG("res",V,M,7,"p"))'=1 W "X E2 FALLO",! S nf=nf+1
 S R="multiplica 20" D CHKE(7,M,R)
 I $G(^LCOG("res",V,M,7,"p"))'=0 W "X E3 FALLO",! S nf=nf+1
 S ^LCOG("suite","x","t",8,"c",1,"k")="eq" S ^LCOG("suite","x","t",8,"c",1,"a")="{""n"":12}"
 S R=$C(96)_"{""n"": 12}"_$C(96) D CHKE(8,M,R)
 I $G(^LCOG("res",V,M,8,"p"))'=1 W "X E4 FALLO",! S nf=nf+1
 S R="{""n"":13}" D CHKE(8,M,R)
 I $G(^LCOG("res",V,M,8,"p"))'=0 W "X E5 FALLO",! S nf=nf+1
 S ^LCOG("suite","x","t",9,"c",1,"k")="nodig" S ^LCOG("suite","x","t",9,"c",1,"a")=""
 S R="no hay dato" D CHKE(9,M,R)
 I $G(^LCOG("res",V,M,9,"p"))'=1 W "X E6 FALLO",! S nf=nf+1
 S R="hay 12" D CHKE(9,M,R)
 I $G(^LCOG("res",V,M,9,"p"))'=0 W "X E7 FALLO",! S nf=nf+1
 S ^LCOG("suite","x","t",9,"c",2,"k")="hasi" S ^LCOG("suite","x","t",9,"c",2,"a")="no se"
 S R="No sé." D CHKE(9,M,R)
 I $G(^LCOG("res",V,M,9,"p"))'=2 W "X E8 FALLO",! S nf=nf+1
 S R="No sé, unos 3" D CHKE(9,M,R)
 I $G(^LCOG("res",V,M,9,"p"))'=1 W "X E9 FALLO",! S nf=nf+1
 W "selftest: ",nf," fallo(s)",!
 Q
 ; fin %LCOG — N1 nucleo + N3 extension data-driven (task_206-ter)
