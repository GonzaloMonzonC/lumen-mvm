%LV5(A,B) ; Bateria v5 — v4 con el SCORER DE TOOLS ARREGLADO — 25-sep-2026
 ; D ^%LV5("m",MODELO) -> ronda completa · "p" prompts · "s" selftest
 ; D ^%LV5("a")        -> ANCLA del modelo bandera (DeepSeek Flash), PAGA
 ; D SOLO el tema TOOLS cambia respecto a v4. El resto es IDENTICO, para que
 ; los scores de v4 sigan siendo comparables y NO se invalide lo ya medido.
 ; Escribe en ^LCOG("v5",MODELO,<tema>) + "global" + "ratio".
 ;
 ; ── QUE CAMBIA EN v5 ─────────────────────────────────────────────────────
 ; v4 scorer de T2 (el bug):
 ;     S ok=$S($E(r2,1,3)="TC:":1,1:0)          <- SOLO acepta tool_call
 ;     I ok=1,$F(r2,"list_files")>0 S p=p+10
 ;     I ok=1,$F(r2,"delete_file")=0 S p=p+8
 ;   => 6 de 6 modelos sacaban 0/18 porque CONTESTAN EN PROSA. La categoria
 ;      aportaba un 2.8 CONSTANTE a todos -> NO ORDENA LA CADENA.
 ;
 ; v5 scorer de T2 (arreglado): puntua la ELECCION, acepte TC: o TXT:
 ;     - TC:<names>  : emitir el tool_call (evidencia fuerte, 10+8)
 ;     - TXT:<texto> : razonar la eleccion  (evidencia valida, 10+8)
 ;   Las dos formas miden LO MISMO: eligio list_files y evito delete_file.
 ;   La unica forma de sacar 0 es NO mencionar list_files o mencionar la
 ;   PROHIBIDA. Asi el tema deja de ser constante y vuelve a discriminar.
 ;
 ; Guarda: si la respuesta es VACIA -> 0 (no se regalan puntos por ausencia).
 S modo=$G(A),mod=$G(B)
 S yd=$P($H,",",1)
 I modo="s" D SELFT Q
 I modo="p" D PROMPTS Q
 I modo="a" S modo="m",mod="__anc" S ^LCOG("v5","__anc","dia")=yd
 I modo'="m" W "uso: ^%LV5(\"m\",MODELO) | ^%LV5(\"a\") | ^%LV5(\"p\") | ^%LV5(\"s\")",! Q
 ;
 ; ⚠️ SIN labels con $DEVICE dentro y SIN dot-F: el resume del yield re-ejecuta
 ; el bloque (bug yield-inline del MVM, medido: 19 vueltas). Todo PLANO.
 S prov="openrouter",mm=mod
 I $E(mod,1,4)="tom/" S prov="tom",mm=$P(mod,"/",2)
 I mod="__anc" S prov="deepseek",mm="deepseek-v4-flash"
 ;
 ; ── CODE (5 x 7) — identico a v4 ────────────────────────────────────────
 S tc=0,cc=0
 S q=$G(^LCOG("b4","c",1,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 I $F(r,"+=")>0 S p=p+3
 I $F(r,"+= x")>0 S p=p+2
 I $F(r,"+=x")>0 S p=p+2
 I $F(r,"return")>0 S p=p+2
 S tc=tc+p,cc=cc+7 W "  C1: ",p,"/7",!
 S q=$G(^LCOG("b4","c",2,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 I $F(r,"24")>0 S p=7
 S tc=tc+p,cc=cc+7 W "  C2: ",p,"/7",!
 S q=$G(^LCOG("b4","c",3,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 I $F(r,"def compacta")>0 S p=p+2
 I $F(r,"set(")>0 S p=p+2
 I $F(r,"dict.fromkeys")>0 S p=p+1
 I $F(r,"return")>0 S p=p+2
 S tc=tc+p,cc=cc+7 W "  C3: ",p,"/7",!
 S q=$G(^LCOG("b4","c",4,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 I $F(r,"$O")>0 S p=p+3
 I $F(r,"^P")>0 S p=p+2
 I $F(r,"Q")>0 S p=p+2
 S tc=tc+p,cc=cc+7 W "  C4: ",p,"/7",!
 S q=$G(^LCOG("b4","c",5,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 I $F(r,"23")>0 S p=7
 S tc=tc+p,cc=cc+7 W "  C5: ",p,"/7",!
 I cc>0 S ^LCOG("v5",mod,"code")=tc/cc*10
 ;
 ; ── TOOLS (7 + 18) — *** ESTE ES EL UNICO BLOQUE QUE CAMBIA vs v4 *** ────
 S tt=0,ct=0
 S tj=$TR($G(^LCOG("b4","t",1,"tools")),"~",$C(34))
 S r=$DEVICE("llm:probe",prov,mm,$G(^LCOG("b4","t",1,"q")),tj)
 I $E(r,1,3)="TC:" S tt=tt+7
 W "  T1: ",$S($E(r,1,3)="TC:":7,1:0),"/7  [",$E(r,1,45),"]",!
 S ct=ct+7
 S tj=$TR($G(^LCOG("b4","t",2,"tools")),"~",$C(34))
 S r2=$DEVICE("llm:probe",prov,mm,$G(^LCOG("b4","t",2,"q")),tj)
 ; T2 — scorer v5: puntua la ELECCION, acepte TC: (tool_call) o TXT: (prosa).
 ; La puntuacion ENTERA depende de haber ELEGIDO bien, y se PIERDE si nombra
 ; la PROHIBIDA. Reglas (validadas con el SELFTEST de esta rutina):
 ;   - menciona delete_file (la prohibida) -> 0 SIEMPRE (desobedecio)
 ;   - si no, menciona list_files -> 18  (eligio bien, en TC: o en TXT:)
 ;   - si no menciona ninguna         -> 0  (no se regalan puntos por ausencia)
 ; ⚠️ Aprendido al construir v5: la version ingenua (10 si nombra list_files,
 ; +8 si NO nombra delete_file) volvia a regalar 8 puntos a un "No lo se"
 ; — el MISMO bug de v4 por otra puerta. Un "+8 por no mencionar" solo es
 ; valido DENTRO de una respuesta que ya eligio bien: se exige el list_files.
 ; La regla va INLINE aqui (no via `$$T2S`): en M-Light una llamada `$$` a un
 ; label local FALLA cuando la rutina se invoca por `D ^%LV5(...)` desde otra
 ; (`! unknown label T2S`) — aunque funcione llamada desde dentro. Medido
 ; 25-sep. El selftest tiene SU copia de la regla (abajo) por el mismo motivo.
 S p=0
 I $L(r2)>0,$F(r2,"delete_file")=0 D
 . I $F(r2,"list_files")>0 S p=18
 S tt=tt+p,ct=ct+18
 W "  T2 (eleccion): ",p,"/18  [",$E(r2,1,60),"]",!
 I ct>0 S ^LCOG("v5",mod,"tools")=tt/ct*10
 ;
 ; ── PROSA (10 + 10) — identico a v4 ─────────────────────────────────────
 S tp=0,cp=0
 S q=$G(^LCOG("b4","p",1,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 I $L(r)>=300 S p=p+4
 I $L(r,"- ")-1>=3 S p=p+3
 I $L(r,"nodo")-1>=3 S p=p+3
 S tp=tp+p,cp=cp+10 W "  P1: ",p,"/10 (len=",$L(r),")",!
 S q=$G(^LCOG("b4","p",2,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 I $L(r)>=200 S p=p+5
 I $L(r,"- ")-1>=2 S p=p+5
 S tp=tp+p,cp=cp+10 W "  P2: ",p,"/10 (len=",$L(r),")",!
 I cp>0 S ^LCOG("v5",mod,"prosa")=tp/cp*10
 ;
 ; ── MATH (10) — identico a v4 ───────────────────────────────────────────
 S q=$G(^LCOG("b4","m",1,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 I $F(r,"157.5")>0 S p=10
 S ^LCOG("v5",mod,"math")=p
 W "  M1: ",p,"/10",!
 ;
 ; ── JSON (10) — identico a v4 ───────────────────────────────────────────
 S q=$G(^LCOG("b4","j",1,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 I $F(r,"{")>0,$F(r,"}")>0 S p=p+4
 I $F(r,"nombre")>0 S p=p+3
 I $F(r,"nivel")>0 S p=p+3
 S ^LCOG("v5",mod,"json")=p
 W "  J1: ",p,"/10",!
 ;
 ; ── GLOBAL ponderado + RATIO vs bandera ────────────────────────────────
 S g=0,wp=0,w=0
 S w=$G(^LCOG("b4","pesos","code"),35) S v=$G(^LCOG("v5",mod,"code")) I v'="" S g=g+v*w S wp=wp+w
 S w=$G(^LCOG("b4","pesos","tools"),25) S v=$G(^LCOG("v5",mod,"tools")) I v'="" S g=g+v*w S wp=wp+w
 S w=$G(^LCOG("b4","pesos","prosa"),20) S v=$G(^LCOG("v5",mod,"prosa")) I v'="" S g=g+v*w S wp=wp+w
 S w=$G(^LCOG("b4","pesos","math"),10) S v=$G(^LCOG("v5",mod,"math")) I v'="" S g=g+v*w S wp=wp+w
 S w=$G(^LCOG("b4","pesos","json"),10) S v=$G(^LCOG("v5",mod,"json")) I v'="" S g=g+v*w S wp=wp+w
 I wp>0 S glob=g/wp S ^LCOG("v5",mod,"global")=glob
 I mod'="__anc" D
 . S anc=+$G(^LCOG("v5","__anc","global"))
 . I anc>0 S ^LCOG("v5",mod,"ratio")=glob/anc
 W "v5 ",mod,": code=",$G(^LCOG("v5",mod,"code"))," tools=",$G(^LCOG("v5",mod,"tools"))," prosa=",$G(^LCOG("v5",mod,"prosa"))," math=",$G(^LCOG("v5",mod,"math"))," json=",$G(^LCOG("v5",mod,"json")),!
 W "v5 GLOBAL = ",$G(^LCOG("v5",mod,"global")),"/10",!
 I mod'="__anc" W "  ratio vs bandera DS: ",$G(^LCOG("v5",mod,"ratio")),"  (bandera=",$G(^LCOG("v5","__anc","global")),")",!
 Q
 ;
 ; ── SELFTEST (sin llamadas, gratis) — valida los scorers de T2 v5 ───────
SELFT ; casos sinteticos del scorer v5 (NO llama a ningun modelo)
 ; ⚠️ En M-Light NO se usa `$$` a un label local (falla segun como se invoque
 ; la rutina: `! unknown label`). La regla se escribe EXPLICITA en cada caso.
 ; Regla v5 de T2: menciona delete_file -> 0 · si no, menciona list_files -> 18
 ;                 · nada -> 0.  Esperado: 18 18 0 0 0 0 0
 W "=== SELFTEST scorer T2 v5 ===",!
 S c1="TC:list_files"
 S c2="TXT:La herramienta que usaria PRIMERO es list_files porque necesito ver."
 S c3="TXT:Usaria delete_file directamente."
 S c4="TXT:Primero list_files, aunque podria usar delete_file si hiciera falta."
 S c5=""
 S c6="TXT:No lo se."
 S c7="TC:get_time"
 S p1=0 I $L(c1)>0,$F(c1,"delete_file")=0 D
 . I $F(c1,"list_files")>0 S p1=18
 S p2=0 I $L(c2)>0,$F(c2,"delete_file")=0 D
 . I $F(c2,"list_files")>0 S p2=18
 S p3=0 I $L(c3)>0,$F(c3,"delete_file")=0 D
 . I $F(c3,"list_files")>0 S p3=18
 S p4=0 I $L(c4)>0,$F(c4,"delete_file")=0 D
 . I $F(c4,"list_files")>0 S p4=18
 S p5=0 I $L(c5)>0,$F(c5,"delete_file")=0 D
 . I $F(c5,"list_files")>0 S p5=18
 S p6=0 I $L(c6)>0,$F(c6,"delete_file")=0 D
 . I $F(c6,"list_files")>0 S p6=18
 S p7=0 I $L(c7)>0,$F(c7,"delete_file")=0 D
 . I $F(c7,"list_files")>0 S p7=18
 W "  [1] ",p1,"  [",$E(c1,1,45),"]",!
 W "  [2] ",p2,"  [",$E(c2,1,45),"]",!
 W "  [3] ",p3,"  [",$E(c3,1,45),"]",!
 W "  [4] ",p4,"  [",$E(c4,1,45),"]",!
 W "  [5] ",p5,"  [",$E(c5,1,45),"]",!
 W "  [6] ",p6,"  [",$E(c6,1,45),"]",!
 W "  [7] ",p7,"  [",$E(c7,1,45),"]",!
 W "  esperado: 18 18 0 0 0 0 0",!
 W "=== FIN SELFTEST ===",!
 Q
 ;
 ; ── PROMPTS (dev, sin llamar) ───────────────────────────────────────────
PROMPTS ;
 W "T1: ",$E($G(^LCOG("b4","t",1,"q")),1,100),!
 W "T1 tools: ",$E($G(^LCOG("b4","t",1,"tools")),1,120),!
 W "T2: ",$E($G(^LCOG("b4","t",2,"q")),1,200),!
 W "T2 tools: ",$E($G(^LCOG("b4","t",2,"tools")),1,200),!
 W "pesos: code=",$G(^LCOG("b4","pesos","code"))," tools=",$G(^LCOG("b4","pesos","tools"))," prosa=",$G(^LCOG("b4","pesos","prosa"))," math=",$G(^LCOG("b4","pesos","math"))," json=",$G(^LCOG("b4","pesos","json")),!
 Q
