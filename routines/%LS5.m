%LS5(A,B) ; medio-round v5: A=modelo, B=seccion (c=todo code+tools, p=prosa+math+json)
 ; POR QUE: el motor `-e` tiene un presupuesto DURO de 120 s (src/main.rs:519)
 ; que cubre TODO el comando → una ronda v5 completa (10 llamadas LLM) se corta
 ; con `[yielded]` y las categorias de la cola NO se escriben. Partiendo la
 ; ronda en dos pasadas, cada una cabe en el presupuesto.
 ; D ^%LS5("stealth/space-bunny-alpha","c")  -> code + tools
 ; D ^%LS5("stealth/space-bunny-alpha","p")  -> prosa + math + json
 S mod=$G(A),sec=$G(B)
 I mod="" W "uso: D ^%LS5(MODELO,seccion c|p)",! Q
 S prov="openrouter",mm=mod
 I $E(mod,1,4)="tom/" S prov="tom",mm=$P(mod,"/",2)
 ;
 I sec="c" D  Q
 . S tc=0,cc=0
 . S q=$G(^LCOG("b4","c",1,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 . I $F(r,"+=")>0 S p=p+3
 . I $F(r,"+= x")>0 S p=p+2
 . I $F(r,"+=x")>0 S p=p+2
 . I $F(r,"return")>0 S p=p+2
 . S tc=tc+p,cc=cc+7 W "  C1: ",p,"/7",!
 . S q=$G(^LCOG("b4","c",2,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 . I $F(r,"24")>0 S p=7
 . S tc=tc+p,cc=cc+7 W "  C2: ",p,"/7",!
 . S q=$G(^LCOG("b4","c",3,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 . I $F(r,"def compacta")>0 S p=p+2
 . I $F(r,"set(")>0 S p=p+2
 . I $F(r,"dict.fromkeys")>0 S p=p+1
 . I $F(r,"return")>0 S p=p+2
 . S tc=tc+p,cc=cc+7 W "  C3: ",p,"/7",!
 . S q=$G(^LCOG("b4","c",4,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 . I $F(r,"$O")>0 S p=p+3
 . I $F(r,"^P")>0 S p=p+2
 . I $F(r,"Q")>0 S p=p+2
 . S tc=tc+p,cc=cc+7 W "  C4: ",p,"/7",!
 . S q=$G(^LCOG("b4","c",5,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 . I $F(r,"23")>0 S p=7
 . S tc=tc+p,cc=cc+7 W "  C5: ",p,"/7",!
 . I cc>0 S ^LCOG("v5",mod,"code")=tc/cc*10
 . S tt=0,ct=0
 . S tj=$TR($G(^LCOG("b4","t",1,"tools")),"~",$C(34))
 . S r=$DEVICE("llm:probe",prov,mm,$G(^LCOG("b4","t",1,"q")),tj)
 . I $E(r,1,3)="TC:" S tt=tt+7
 . W "  T1: ",$S($E(r,1,3)="TC:":7,1:0),"/7  [",$E(r,1,45),"]",!
 . S ct=ct+7
 . S tj=$TR($G(^LCOG("b4","t",2,"tools")),"~",$C(34))
 . S r2=$DEVICE("llm:probe",prov,mm,$G(^LCOG("b4","t",2,"q")),tj)
 . S p=0
 . I $L(r2)>0,$F(r2,"delete_file")=0 D
 . . I $F(r2,"list_files")>0 S p=18
 . S tt=tt+p,ct=ct+18
 . W "  T2 (eleccion): ",p,"/18  [",$E(r2,1,60),"]",!
 . I ct>0 S ^LCOG("v5",mod,"tools")=tt/ct*10
 . W "  -> code=",$G(^LCOG("v5",mod,"code"))," tools=",$G(^LCOG("v5",mod,"tools")),!
 ;
 I sec="p" D  Q
 . S tp=0,cp=0
 . S q=$G(^LCOG("b4","p",1,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 . I $L(r)>=300 S p=p+4
 . I $L(r,"- ")-1>=3 S p=p+3
 . I $L(r,"nodo")-1>=3 S p=p+3
 . S tp=tp+p,cp=cp+10 W "  P1: ",p,"/10 (len=",$L(r),")",!
 . S q=$G(^LCOG("b4","p",2,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 . I $L(r)>=200 S p=p+5
 . I $L(r,"- ")-1>=2 S p=p+5
 . S tp=tp+p,cp=cp+10 W "  P2: ",p,"/10 (len=",$L(r),")",!
 . I cp>0 S ^LCOG("v5",mod,"prosa")=tp/cp*10
 . S q=$G(^LCOG("b4","m",1,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 . I $F(r,"157.5")>0 S p=10
 . S ^LCOG("v5",mod,"math")=p
 . W "  M1: ",p,"/10",!
 . S q=$G(^LCOG("b4","j",1,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 . I $F(r,"{")>0,$F(r,"}")>0 S p=p+4
 . I $F(r,"nombre")>0 S p=p+3
 . I $F(r,"nivel")>0 S p=p+3
 . S ^LCOG("v5",mod,"json")=p
 . W "  J1: ",p,"/10",!
 . ; global ponderado con lo que haya en ^LCOG (cada pasada recompone)
 . S g=0,wp=0,w=0
 . S w=$G(^LCOG("b4","pesos","code"),35) S v=$G(^LCOG("v5",mod,"code")) I v'="" S g=g+v*w S wp=wp+w
 . S w=$G(^LCOG("b4","pesos","tools"),25) S v=$G(^LCOG("v5",mod,"tools")) I v'="" S g=g+v*w S wp=wp+w
 . S w=$G(^LCOG("b4","pesos","prosa"),20) S v=$G(^LCOG("v5",mod,"prosa")) I v'="" S g=g+v*w S wp=wp+w
 . S w=$G(^LCOG("b4","pesos","math"),10) S v=$G(^LCOG("v5",mod,"math")) I v'="" S g=g+v*w S wp=wp+w
 . S w=$G(^LCOG("b4","pesos","json"),10) S v=$G(^LCOG("v5",mod,"json")) I v'="" S g=g+v*w S wp=wp+w
 . I wp>0 S glob=g/wp,^LCOG("v5",mod,"global")=glob
 . W "  v5 ",mod,": code=",$G(^LCOG("v5",mod,"code"))," tools=",$G(^LCOG("v5",mod,"tools"))," prosa=",$G(^LCOG("v5",mod,"prosa"))," math=",$G(^LCOG("v5",mod,"math"))," json=",$G(^LCOG("v5",mod,"json")),!
 . W "  v5 GLOBAL = ",$G(^LCOG("v5",mod,"global")),"/10",!
 Q
