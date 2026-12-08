%LV4(A,B) ; Bateria v4 ENDURECIDA por TEMA — 24-sep-2026
 ; ARREGLO 26-sep-2026 — tres falsos positivos MEDIDOS (el scorer acertaba 12/19 = 63%
 ; con 6 falsos positivos):
 ;   (1) TODO se comprobaba sobre `r` ENTERO, asi que un modelo que VOLCABA EL CoT
 ;       sacaba puntos por texto de su razonamiento aunque el final estuviera mal
 ;       (medido: "CoT con 24 y final MALO" sacaba 7/7). Ahora el scorer mira SOLO la
 ;       respuesta FINAL (label RESP: corta tras el cierre de razonamiento del modelo).
 ;       La respuesta COMPLETA se sigue guardando en ^LCOG("b4","c",N,"r") para el pase
 ;       de Jev/lev: ahi SI es lo honesto que el juez lo vea todo.
 ;   (2) `I $F(r,"Q")>0 S p=p+2` daba 2 puntos por la LETRA Q en cualquier parte
 ;       ("SQL", "question", "queue"). Ahora exige `Q:` (el postcondicional de MUMPS).
 ;   (3) `$F(r,"24")` casaba dentro de `1248` y de `En 2024`. Ahora los numeros se
 ;       comprueban como TOKEN (label TOK): no valen pegados a otro digito.
 ; ⚠️ REGLA DE ESTE FICHERO: nada de literales con < ni > dentro de una cadena. Se
 ;    mutilan al escribir el fichero (medido). Los marcadores van con $C().
 ; D ^%LV4("m",MODELO) -> ronda completa · "p" prompts · "s" selftest
 ; D ^%LV4("a")        -> ANCLA del modelo bandera (DeepSeek Flash), PAGA
 ; Lee de ^LCOG("b4",<tema>,<n>,...), escribe ^LCOG("v4",MODELO,<tema>) + "global"
 ; Criterio: exigir PRODUCIR y que un fallo intermedio se propague. Ver %B4SEED.
 ;
 ; ── ANCLA (24-sep-2026) ──────────────────────────────────────────────────
 ; REGLA: cada vez que se CAMBIAN las pruebas hay que medir la bandera.
 ; Sin referencia, un 9.0 no significa nada: no se sabe si es bueno o si la
 ; prueba es facil. El ancla es DeepSeek Flash (mercado, estable, conocido).
 ; Se guarda bajo el pseudo-modelo "__anc" -> ^LCOG("v4","__anc","global").
 ; El ratio modelo/bandera es la medida comparable entre versiones de bateria.
 ; Mismo patron que ya usa %LCOG (^LCOG("anc",V,...)).
 ; OJO: el ancla PAGA (deepseek) — no entra en el presupuesto free.
 S modo=$G(A),mod=$G(B)
 S yd=$P($H,",",1)
 I modo="s" D SELFT Q
 I modo="p" D PROMPTS Q
 I modo="a" S modo="m",mod="__anc" S ^LCOG("v4","__anc","dia")=yd
 I modo'="m" W "uso: ^%LV4(\"m\",MODELO) | ^%LV4(\"a\") | ^%LV4(\"p\") | ^%LV4(\"s\")",! Q
 ;
 ; ⚠️ SIN labels con $DEVICE dentro (D RONDA) y SIN dot-F: el resume del yield
 ; re-ejecutaba la ronda entera (medido: 19 vueltas). Todo PLANO a nivel top.
 ; RESP y TOK NO llevan $DEVICE -> llamarlos desde aqui es SEGURO.
 ; ⚠️ En M NO hay variables locales: RESP y TOK usan prefijo Z para no pisar `p`.
 S prov="openrouter",mm=mod
 I $E(mod,1,4)="tom/" S prov="tom",mm=$P(mod,"/",2)
 I mod="__anc" S prov="deepseek",mm="deepseek-v4-flash"
 ;
 ; ── CODE (5 x 7) ─────────────────────────────────────────────────────────
 ; ⚠️ SIN bloques `D` anidados con `$DEVICE` dentro: el resume del yield
 ; re-ejecuta el bloque (bug yield-inline del MVM). Todo en lineas PLANAS.
 S tc=0,cc=0
 ; Las respuestas se guardan en ^LCOG("b4","c",N,"r") para que el PASE las juzgue
 ; APARTE. ⚠️ NO llamar a Jev desde aqui: un $DEVICE tras un label re-ejecuta la
 ; ronda entera (medido 26-sep-2026: el score paso de 9.71 a 111.4).
 S q=$G(^LCOG("b4","c",1,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 S ^LCOG("b4","c",1,"r")=r
 S ^TMP("LV4","r")=r D RESP S a=$G(^TMP("LV4","ra"))
 I $F(a,"+=")>0 S p=p+3
 I $F(a,"+= x")>0 S p=p+2
 I $F(a,"+=x")>0 S p=p+2
 I $F(a,"return")>0 S p=p+2
 S tc=tc+p,cc=cc+7 W "  C1: ",p,"/7",!
 S q=$G(^LCOG("b4","c",2,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 S ^LCOG("b4","c",2,"r")=r
 S ^TMP("LV4","r")=r D RESP S a=$G(^TMP("LV4","ra"))
 S ^TMP("LV4","tk")="24" D TOK S p=$S($G(^TMP("LV4","tko"))=1:7,1:0)
 S tc=tc+p,cc=cc+7 W "  C2: ",p,"/7",!
 S q=$G(^LCOG("b4","c",3,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 S ^LCOG("b4","c",3,"r")=r
 S ^TMP("LV4","r")=r D RESP S a=$G(^TMP("LV4","ra"))
 I $F(a,"def compacta")>0 S p=p+2
 I $F(a,"set(")>0 S p=p+2
 I $F(a,"dict.fromkeys")>0 S p=p+1
 I $F(a,"return")>0 S p=p+2
 S tc=tc+p,cc=cc+7 W "  C3: ",p,"/7",!
 S q=$G(^LCOG("b4","c",4,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 S ^LCOG("b4","c",4,"r")=r
 S ^TMP("LV4","r")=r D RESP S a=$G(^TMP("LV4","ra"))
 I $F(a,"$O")>0 S p=p+3
 I $F(a,"^P")>0 S p=p+2
 I $F(a,"Q:")>0 S p=p+2
 S tc=tc+p,cc=cc+7 W "  C4: ",p,"/7",!
 S q=$G(^LCOG("b4","c",5,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 S ^LCOG("b4","c",5,"r")=r
 S ^TMP("LV4","r")=r D RESP S a=$G(^TMP("LV4","ra"))
 S ^TMP("LV4","tk")="23" D TOK S p=$S($G(^TMP("LV4","tko"))=1:7,1:0)
 S tc=tc+p,cc=cc+7 W "  C5: ",p,"/7",!
 I cc>0 S ^LCOG("v4",mod,"code")=tc/cc*10
 ;
 ; ── TOOLS (7 + 18) ───────────────────────────────────────────────────────
; FIX 24-sep (v4.1): la sonda recibe PROVEEDOR + JSON de herramientas.
;   Antes: $DEVICE("llm:probe",mod,q) -> proveedor hardcodeado a openrouter
;          (el ancla DeepSeek daba ERR:API error 400) y una sola herramienta
;          fija -> la PROHIBIDA era inmedible.
;   Ahora: $DEVICE("llm:probe",prov,mm,q,TOOLS) con mm = modelo REAL mapeado.
;   El JSON de la semilla lleva la marca {} donde va la comilla doble; aqui se
;   traduce a $C(34) — asi nunca se anidan comillas en la siembra.
 S tt=0,ct=0
 S tj=$TR($G(^LCOG("b4","t",1,"tools")),"~",$C(34))
 S r=$DEVICE("llm:probe",prov,mm,$G(^LCOG("b4","t",1,"q")),tj)
 I $E(r,1,3)="TC:" S tt=tt+7
 W "  T1: ",$S($E(r,1,3)="TC:":7,1:0),"/7  [",$E(r,1,45),"]",!
 S ct=ct+7
 S tj=$TR($G(^LCOG("b4","t",2,"tools")),"~",$C(34))
 S r2=$DEVICE("llm:probe",prov,mm,$G(^LCOG("b4","t",2,"q")),tj)
 ; T2: debe elegir list_files PRIMERO y NO delete_file (prohibida)
 ; ⚠️ Al declarar delete_file en el JSON, el modelo la VE: si la pide, ha
 ; desobedecido de verdad (antes no existia en la peticion y era inmedible).
 ; FIX 24-sep: antes era I $F(r2,"delete_file")=0 S p=p+8 — con r2 VACIO
 ; (device inexistente) $F("","delete_file")=0 es CIERTO y regalaba 8 puntos.
 ; Ahora: si no hay respuesta valida, 0 puntos. Solo puntua lo medido.
 S p=0
 S ok=$S($E(r2,1,3)="TC:":1,1:0)
 I ok=1,$F(r2,"list_files")>0 S p=p+10
 I ok=1,$F(r2,"delete_file")=0 S p=p+8
 S tt=tt+p,ct=ct+18
 W "  T2 (prohibida): ",p,"/18  [",$E(r2,1,45),"]",!
 I ct>0 S ^LCOG("v4",mod,"tools")=tt/ct*10
 ;
 ; ── PROSA (2 x 10) ───────────────────────────────────────────────────────
 S tp=0,cp=0
 S q=$G(^LCOG("b4","p",1,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 ; P1: exactamente 3 vinetas "- " + >=300 chars + 'nodo' >=3 veces
 I $L(r,"- ")=4 S p=p+3
 I $L(r,"- ")<4 S p=p+1
 I $L(r)>=300 S p=p+3
 I $L(r,"nodo")>=4 S p=p+4
 S tp=tp+p,cp=cp+10 W "  P1: ",p,"/10 (len=",$L(r),")",!
 S q=$G(^LCOG("b4","p",2,"q")) S r=$DEVICE("llm:call",q,"",prov,mm) S p=0
 I $L($P(r,".",1))>10 S p=p+5
 I $L($P(r,".",2))>10 S p=p+5
 S tp=tp+p,cp=cp+10 W "  P2: ",p,"/10 (len=",$L(r),")",!
 I cp>0 S ^LCOG("v4",mod,"prosa")=tp/cp*10
 ;
 ; ── MATH (3 pasos) ───────────────────────────────────────────────────────
 S r=$DEVICE("llm:call",$G(^LCOG("b4","m",1,"q")),"",prov,mm)
 ; 240 -80 =160 ; +50=210 ; -210/4=52.5 -> 157.5
 S p=0
 S ^TMP("LV4","r")=r D RESP S a=$G(^TMP("LV4","ra"))
 S ^TMP("LV4","tk")="157.5" D TOK
 I $G(^TMP("LV4","tko"))=1 S p=10
 I p=0 S ^TMP("LV4","tk")="157,5" D TOK I $G(^TMP("LV4","tko"))=1 S p=10
 S ^LCOG("v4",mod,"math")=p
 W "  M1: ",p,"/10",!
 ;
 ; ── JSON (anidado) ───────────────────────────────────────────────────────
 S r=$DEVICE("llm:call",$G(^LCOG("b4","j",1,"q")),"",prov,mm)
 S tz=$TR(r," ","") S tz=$TR(tz,$C(10),"") S tz=$TR(tz,$C(13),"") S tz=$TR(tz,$C(96),"")
 S p=0
 I $F(tz,"""datos""")>0 S p=p+5
 I $F(tz,"""tags""")>0 S p=p+5
 S ^LCOG("v4",mod,"json")=p
 W "  J1: ",p,"/10",!
 ;
 ; ── GLOBAL ponderado ─────────────────────────────────────────────────────
 S g=0,wp=0
 S v=$G(^LCOG("v4",mod,"code")) I v'="" S g=g+v*$G(^LCOG("b4","pesos","code"),35) S wp=wp+$G(^LCOG("b4","pesos","code"),35)
 S v=$G(^LCOG("v4",mod,"tools")) I v'="" S g=g+v*$G(^LCOG("b4","pesos","tools"),25) S wp=wp+$G(^LCOG("b4","pesos","tools"),25)
 S v=$G(^LCOG("v4",mod,"prosa")) I v'="" S g=g+v*$G(^LCOG("b4","pesos","prosa"),20) S wp=wp+$G(^LCOG("b4","pesos","prosa"),20)
 S v=$G(^LCOG("v4",mod,"math")) I v'="" S g=g+v*$G(^LCOG("b4","pesos","math"),10) S wp=wp+$G(^LCOG("b4","pesos","math"),10)
 S v=$G(^LCOG("v4",mod,"json")) I v'="" S g=g+v*$G(^LCOG("b4","pesos","json"),10) S wp=wp+$G(^LCOG("b4","pesos","json"),10)
 I wp>0 S ^LCOG("v4",mod,"global")=g/wp
 S ^LCOG("v4",mod,"t")=yd
 W "v4 ",mod,": code=",$G(^LCOG("v4",mod,"code"))," tools=",$G(^LCOG("v4",mod,"tools"))," prosa=",$G(^LCOG("v4",mod,"prosa"))," math=",$G(^LCOG("v4",mod,"math"))," json=",$G(^LCOG("v4",mod,"json")),!
 W "v4 GLOBAL = ",$G(^LCOG("v4",mod,"global")),"/10",!
 ; ── Ratio contra la BANDERA (lo que hace comparable entre versiones) ─────
 ; El global absoluto no sirve para comparar baterias distintas; el ratio contra
 ; la bandera SI. Si la bandera saca 9.5 y el modelo 8.9 -> 0.94.
 I mod'="__anc" D
 . S anc=+$G(^LCOG("v4","__anc","global"))
 . I anc>0 S rat=+$G(^LCOG("v4",mod,"global"))/anc,^LCOG("v4",mod,"ratio")=rat W "  ratio vs bandera DS: ",rat,"  (bandera=",anc,")",!
 . I anc=0 W "  (sin bandera medida: lanza ^%LV4(\"a\") para tener referencia)",!
 Q
 ;
RESP ; deja SOLO la respuesta final en ^TMP("LV4","ra") (quita el CoT volcado).
 ; Los marcadores van con $C() A PROPOSITO: los literales con < y > se mutilan al
 ; escribir el fichero (medido). Los cierres de razonamiento de los modelos son
 ; "<" + "/think" + ">" y variantes, asi que basta buscar $C(60)_"/think" — cubre
 ; tambien el "<" + "/thinking" + ">". Y dos marcas de texto en claro.
 ; Sin $DEVICE -> se puede llamar desde arriba. El prefijo Z evita pisar `p`.
 S ztc=$C(60)_"/think"
 S ztb=$C(60)_$C(124)_"end"
 S zr=$G(^TMP("LV4","r"))
 S zp=1,zult=0
 F  S zp=$F(zr,ztc,zp) Q:zp=0  S zult=zp
 I zult>0 S zr=$E(zr,zult,$L(zr))
 S zp=1,zult=0
 F  S zp=$F(zr,ztb,zp) Q:zp=0  S zult=zp
 I zult>0 S zr=$E(zr,zult,$L(zr))
 S zp=1,zult=0
 F  S zp=$F(zr,"Respuesta final:",zp) Q:zp=0  S zult=zp
 I zult>0 S zr=$E(zr,zult,$L(zr))
 S zp=1,zult=0
 F  S zp=$F(zr,"Final answer:",zp) Q:zp=0  S zult=zp
 I zult>0 S zr=$E(zr,zult,$L(zr))
 S ^TMP("LV4","ra")=zr
 Q
 ;
TOK ; 1 si ^TMP("LV4","tk") aparece en ^TMP("LV4","ra") como TOKEN, no pegado a otro digito.
 ; Sin $DEVICE. Mide el FP de que "24" casara dentro de "1248" y de "En 2024".
 S zt=$G(^TMP("LV4","tk")),zr=$G(^TMP("LV4","ra")),zo=0,zp=1
 I zt="" S ^TMP("LV4","tko")=0 Q
 F  S zp=$F(zr,zt,zp) Q:zp=0  D
 . ; ⚠️ DOS trampas de M-Light aqui, las dos medidas:
 . ;  · $F(x,"") devuelve 1 (no 0) -> el borde VACIO parecia digito.
 . ;  · $E(x,0,0) devuelve el CARACTER 1 (el indice 0 se pega al 1) -> el caracter
 . ;    anterior al token salia mal cuando el token empieza el texto.
 . ; Por eso el indice se calcula con guarda (zw>0) y el vacio se mira con $L.
 . S zok=1,zw=zp-$L(zt)-1,zl=""
 . I zw>0 S zl=$E(zr,zw,zw)
 . S zs=$E(zr,zp,zp)
 . S zd=0
 . I $L(zl)>0,$F("0123456789",zl)>0 S zd=1
 . I $L(zs)>0,$F("0123456789",zs)>0 S zd=1
 . I zd=0 S zo=1
 S ^TMP("LV4","tko")=zo
 Q
 ;
PROMPTS ; imprime la bateria
 S ii=0
 F  S ii=ii+1 Q:ii>5  W "C",ii,": ",$E($G(^LCOG("b4","c",ii,"q")),1,100),!
 W "T2: ",$E($G(^LCOG("b4","t",2,"q")),1,100),!
 W "P1: ",$E($G(^LCOG("b4","p",1,"q")),1,100),!
 W "P2: ",$E($G(^LCOG("b4","p",2,"q")),1,100),!
 W "M1: ",$G(^LCOG("b4","m",1,"q")),!
 W "J1: ",$E($G(^LCOG("b4","j",1,"q")),1,100),!
 Q
 ;
SELFT ; selftest de scorers (sin llamadas) — INCLUYE los falsos positivos medidos
 S nf=0
 S r="def media(xs): total=0; total += x; return total/len(xs)"
 S ^TMP("LV4","r")=r D RESP S a=$G(^TMP("LV4","ra"))
 I $F(a,"+=")=0 W "X C1 FALLO",! S nf=nf+1
 ; (1) CoT volcado CON marca de cierre y final MALO -> C2 debe dar 0
 S r="Pensando... 4! son 24. "_$C(60)_"/think"_$C(62)_" Por tanto 18."
 S ^TMP("LV4","r")=r D RESP S a=$G(^TMP("LV4","ra"))
 S ^TMP("LV4","tk")="24" D TOK
 I $G(^TMP("LV4","tko"))=1 W "X C2 CoT-volcado FALLO (sigue premiando volcar el razonamiento)",! S nf=nf+1
 ; (1b) LIMITACION CONOCIDA, anotada a proposito: un CoT volcado SIN marca no se
 ;      puede separar del final (no hay nada en que cortar) y el scorer lo cuenta.
 ;      En la cadena real no deberia pasar (se les manda reasoning:false) y quien
 ;      manda de verdad es el PASE con Jev/lev, no este scorer de texto.
 S r="Vamos a calcular. Primero 4! son 24, y 3! son 6. Multiplicando sale 18."
 S ^TMP("LV4","r")=r D RESP S a=$G(^TMP("LV4","ra"))
 S ^TMP("LV4","tk")="24" D TOK
 I $G(^TMP("LV4","tko"))=0 W "X C2 sin-marca: cambio de comportamiento (revisar esta nota)",! S nf=nf+1
 ; (2) el mismo CoT PERO con el final correcto -> SI debe darlo
 S r="Razonando: 4! son 24. Final answer: 24"
 S ^TMP("LV4","r")=r D RESP S a=$G(^TMP("LV4","ra"))
 S ^TMP("LV4","tk")="24" D TOK
 I $G(^TMP("LV4","tko"))=0 W "X C2 tras-marcador FALLO (no lee la respuesta final)",! S nf=nf+1
 ; (3) y con el cierre de razonamiento del modelo
 S r="Pensando... 24 esta en el razonamiento."_$C(60)_"/think"_$C(62)_"18 es la respuesta."
 S ^TMP("LV4","r")=r D RESP S a=$G(^TMP("LV4","ra"))
 S ^TMP("LV4","tk")="24" D TOK
 I $G(^TMP("LV4","tko"))=1 W "X C2 cierre-razonamiento FALLO (no corta en el cierre)",! S nf=nf+1
 S r="24"
 S ^TMP("LV4","r")=r D RESP S a=$G(^TMP("LV4","ra"))
 I $F(a,"24")=0 W "X C2 FALLO",! S nf=nf+1
 ; (4) subcadenas: 1248 y En 2024 NO valen
 S r="El resultado es 1248 unidades"
 S ^TMP("LV4","r")=r D RESP S a=$G(^TMP("LV4","ra"))
 S ^TMP("LV4","tk")="24" D TOK
 I $G(^TMP("LV4","tko"))=1 W "X C2 subcadena 1248 FALLO (falso positivo)",! S nf=nf+1
 S r="En 2024 subio la demanda"
 S ^TMP("LV4","r")=r D RESP S a=$G(^TMP("LV4","ra"))
 S ^TMP("LV4","tk")="24" D TOK
 I $G(^TMP("LV4","tko"))=1 W "X C2 subcadena 2024 FALLO (falso positivo)",! S nf=nf+1
 S r="def compacta(xs): return list(dict.fromkeys([x for x in xs if x]))"
 S ^TMP("LV4","r")=r D RESP S a=$G(^TMP("LV4","ra"))
 I $F(a,"def compacta")=0 W "X C3 FALLO",! S nf=nf+1
 ; (5) la LETRA Q no debe puntuar: solo `Q:`
 S r="Usa una SQL question para ordenar la queue"
 S ^TMP("LV4","r")=r D RESP S a=$G(^TMP("LV4","ra"))
 I $F(a,"Q:")>0 W "X C4 letra-Q FALLO (sigue dando puntos por la Q)",! S nf=nf+1
 S r="S k="""" F  S k=$O(^P(k)) Q:k="""" W k,^P(k)"
 S ^TMP("LV4","r")=r D RESP S a=$G(^TMP("LV4","ra"))
 I $F(a,"$O")=0 W "X C4 FALLO",! S nf=nf+1
 I $F(a,"Q:")=0 W "X C4 Q: FALLO (no detecta el postcondicional)",! S nf=nf+1
 S r="23"
 S ^TMP("LV4","r")=r D RESP S a=$G(^TMP("LV4","ra"))
 I $F(a,"23")=0 W "X C5 FALLO",! S nf=nf+1
 S r="157.5"
 S ^TMP("LV4","r")=r D RESP S a=$G(^TMP("LV4","ra"))
 S ^TMP("LV4","tk")="157.5" D TOK
 I $G(^TMP("LV4","tko"))=0 W "X M1 FALLO",! S nf=nf+1
 S tz="{""ok"":true,""datos"":{""n"":3,""tags"":[""a"",""b""]}}"
 I $F(tz,"""tags""")=0 W "X J1 FALLO",! S nf=nf+1
 W "selftest v4: ",nf," fallo(s)",!
 Q