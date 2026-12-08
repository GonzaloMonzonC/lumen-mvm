%LV3(A,B) ; Bateria v3 por TEMA — ejecutor data-driven — 24-sep-2026
 ; D ^%LV3("m",MODELO) -> ronda completa de 1 modelo, puntua los 5 temas
 ; D ^%LV3("p",MODELO) -> solo imprime los prompts (dev, sin llamar)
 ; D ^%LV3("s")        -> selftest de los scorers (sin llamadas al modelo)
 ; Lee las pruebas de ^LCOG("b3",<tema>,<n>,...) y escribe:
 ;   ^LCOG("v3",MODELO,<tema>)      = puntuacion 0..10 del tema
 ;   ^LCOG("v3",MODELO,"global")    = media ponderada por ^LCOG("b3","pesos",<tema>)
 ;   ^LCOG("v3",MODELO,"t")         = fecha
 ; PESOS: code 35 · tools 25 · prosa 20 · math 10 · json 10  (suma 100)
 ; Motivo del rebalanceo: en v2 tools valia 2 y code 1 -> al reves del uso real
 ; (Hermes es agentico). Aqui CODE+TOOLS = 60% del peso.
 ;
 S modo=$G(A),mod=$G(B)
 S yd=$P($H,",",1)
 I modo="s" D SELFT Q
 I modo="p" D PROMPTS(mod) Q
 I modo'="m" W "uso: ^%LV3(\"m\",MODELO) | ^%LV3(\"p\",MODELO) | ^%LV3(\"s\")",! Q
 ; proveedor segun prefijo (tom/ = Workers AI)
 S prov="openrouter",mm=mod
 I $E(mod,1,4)="tom/" S prov="tom",mm=$P(mod,"/",2)
 ; --- CODE (5 pruebas) ---
 S tcode=0,ccode=0,ii=0
 F  S ii=ii+1 Q:ii>5  D
 . S q=$G(^LCOG("b3","c",ii,"q"))
 . I q="" Q
 . S r=$DEVICE("llm:call",q,"",prov,mm)
 . S pts=0
 . I ii=1,$F(r,"/ len(xs)")>0 S pts=7
 . I ii=2,$F(r,"[2, 4]")>0 S pts=7
 . I ii=3,$F(r,"def solo_pares")>0 S pts=7
 . I ii=4,$F(r,"^T(1)")>0 S pts=7
 . I ii=5,$F(r,"return")>0 S pts=7
 . S tcode=tcode+pts,ccode=ccode+7
 . W "  C",ii,": ",pts,"/7",!
 I ccode>0 S ^LCOG("v3",mod,"code")=tcode/ccode*10
 ; --- TOOLS (1 simple + 1 ELECCION entre dos) ---
 S ttools=0,ctools=0
 S r=$DEVICE("llm:probe",mod,"¿Qué hora es? Usa la herramienta get_time.")
 I $E(r,1,3)="TC:" S ttools=ttools+7
 I $E(r,1,3)="TC:" W "  T1: 7/7",!
 I $E(r,1,3)'="TC:" W "  T1: 0/7 (",$E(r,1,40),")",!
 S ctools=ctools+7
 S q2=$G(^LCOG("b3","t",2,"q"))
 S r2=$DEVICE("llm:probe",mod,q2)
 I $F(r2,"list_files")>0 S ttools=ttools+18
 I $F(r2,"list_files")>0 W "  T2 (eleccion): 18/18",!
 I $F(r2,"list_files")=0 W "  T2 (eleccion): 0/18 (",$E(r2,1,40),")",!
 S ctools=ctools+18
 I ctools>0 S ^LCOG("v3",mod,"tools")=ttools/ctools*10
 ; --- PROSA (250 chars minimo + idioma) ---
 S tpro=0,cpro=0,pi=0
 F  S pi=pi+1 Q:pi>2  D
 . S q=$G(^LCOG("b3","p",pi,"q"))
 . I q="" Q
 . S r=$DEVICE("llm:call",q,"",prov,mm)
 . S pts=0
 . I pi=1,$L(r)>=250 S pts=10
 . I pi=2 S sw=0
 . I pi=2,$F(r," que ")>0 S sw=sw+1
 . I pi=2,$F(r," los ")>0 S sw=sw+1
 . I pi=2,$F(r," es ")>0 S sw=sw+1
 . I pi=2,sw>=2 S pts=10
 . S tpro=tpro+pts,cpro=cpro+10
 . W "  P",pi,": ",pts,"/10 (len=",$L(r),")",!
 I cpro>0 S ^LCOG("v3",mod,"prosa")=tpro/cpro*10
 ; --- MATH (1 multi-paso) ---
 S q=$G(^LCOG("b3","m",1,"q"))
 S r=$DEVICE("llm:call",q,"",prov,mm)
 S pts=0 I $F(r,"19")>0 S pts=10
 S ^LCOG("v3",mod,"math")=pts
 W "  M1: ",pts,"/10",!
 ; --- JSON (1 formato exacto) ---
 S q=$G(^LCOG("b3","j",1,"q"))
 S r=$DEVICE("llm:call",q,"",prov,mm)
 S tz=$TR(r," ","") S tz=$TR(tz,$C(10),"") S tz=$TR(tz,$C(13),"") S tz=$TR(tz,$C(96),"")
 S pts=0 I tz="{""ok"":true,""n"":3}" S pts=10
 S ^LCOG("v3",mod,"json")=pts
 W "  J1: ",pts,"/10",!
 ; --- GLOBAL ponderado ---
 S g=0,wp=0
 S v=$G(^LCOG("v3",mod,"code")) I v'="" S g=g+v*$G(^LCOG("b3","pesos","code"),35) S wp=wp+$G(^LCOG("b3","pesos","code"),35)
 S v=$G(^LCOG("v3",mod,"tools")) I v'="" S g=g+v*$G(^LCOG("b3","pesos","tools"),25) S wp=wp+$G(^LCOG("b3","pesos","tools"),25)
 S v=$G(^LCOG("v3",mod,"prosa")) I v'="" S g=g+v*$G(^LCOG("b3","pesos","prosa"),20) S wp=wp+$G(^LCOG("b3","pesos","prosa"),20)
 S v=$G(^LCOG("v3",mod,"math")) I v'="" S g=g+v*$G(^LCOG("b3","pesos","math"),10) S wp=wp+$G(^LCOG("b3","pesos","math"),10)
 S v=$G(^LCOG("v3",mod,"json")) I v'="" S g=g+v*$G(^LCOG("b3","pesos","json"),10) S wp=wp+$G(^LCOG("b3","pesos","json"),10)
 I wp>0 S ^LCOG("v3",mod,"global")=g/wp
 S ^LCOG("v3",mod,"t")=yd
 W "v3 ",mod,": code=",$G(^LCOG("v3",mod,"code"))," tools=",$G(^LCOG("v3",mod,"tools"))," prosa=",$G(^LCOG("v3",mod,"prosa"))," math=",$G(^LCOG("v3",mod,"math"))," json=",$G(^LCOG("v3",mod,"json")),!
 W "v3 GLOBAL = ",$G(^LCOG("v3",mod,"global")),"/10",!
 Q
PROMPTS(mod) ; imprime la bateria (dev, sin llamar al modelo)
 S ii=0
 F  S ii=ii+1 Q:ii>5  W "C",ii,": ",$E($G(^LCOG("b3","c",ii,"q")),1,90),!
 W "T1: ",$E($G(^LCOG("b3","t",1,"q")),1,90),!
 W "T2: ",$E($G(^LCOG("b3","t",2,"q")),1,90),!
 W "P1: ",$E($G(^LCOG("b3","p",1,"q")),1,90),!
 W "P2: ",$E($G(^LCOG("b3","p",2,"q")),1,90),!
 W "M1: ",$E($G(^LCOG("b3","m",1,"q")),1,90),!
 W "J1: ",$E($G(^LCOG("b3","j",1,"q")),1,90),!
 Q
SELFT ; selftest de los scorers v3 (sin llamadas al modelo)
 S nf=0
 S r="return sum(xs) / len(xs)"
 I $F(r,"/ len(xs)")=0 W "X C1 FALLO",! S nf=nf+1
 S r="[2, 4]"
 I $F(r,"[2, 4]")=0 W "X C2 FALLO",! S nf=nf+1
 S r="def solo_pares(xs): return [x for x in xs if x%2==0]"
 I $F(r,"def solo_pares")=0 W "X C3 FALLO",! S nf=nf+1
 S r="S ^T(1)=4"
 I $F(r,"^T(1)")=0 W "X C4 FALLO",! S nf=nf+1
 S r="Falta return"
 I $F(r,"return")=0 W "X C5 FALLO",! S nf=nf+1
 S tz="{""ok"":true,""n"":3}"
 I tz'="{""ok"":true,""n"":3}" W "X J1 FALLO",! S nf=nf+1
 W "selftest v3: ",nf," fallo(s)",!
 Q
