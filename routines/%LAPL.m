%LAPL(A) ; %LAPL · veredicto de %LEVAL → reorden de ^LLMFREE (PREF→score) + reporte v2 · task_206-bis F3
 ; D ^%LAPL("seed") → siembra los pins PREF en ^LEVAL("pref",1..N) (política humana, no pisa)
 ; D ^%LAPL("dry")  → calcula e IMPRIME el orden + firma, NO escribe ni reporta
 ; D ^%LAPL         → aplica si cambia (cap 7 · aborta si <3 vivos) + POST v2 firmado
 ; Orden: pins vivos (orden pref) → puntuados (score desc · empate nombre asc) → relleno de la cadena actual (vivos) → cap 7
 ; firma fnv8 = FNV-1a32( "nodo:neferu|" + cadena + fecha + "|evalfree-v2" )  [cadena pipe con '|' final]
 ; Reglas M-Light: sin Q de skip en dots (Q=break); guardas con flag; $E(x,i,i) para 1 char
 S mode=$G(A)
 I mode="seed" D SEED
 I mode="seed" Q
 S dry=0
 I mode="dry" S dry=1
 I mode'="",mode'="dry" W "lapl: modo desconocido (seed|dry|vacío)",! Q
 S yd=$P($H,",",1),bs=$C(92),qt=$C(34)
 ; --- A) pins vivos (orden pref) ---
 S ch="",nc=0,npin=0,pi=""
 F  S pi=$O(^LEVAL("pref",pi)) Q:pi=""  D
 . S pm=$G(^LEVAL("pref",pi))
 . S el=1
 . I pm="" S el=0
 . I $G(^LEVAL("cand",pm,"estado"))="" S el=0
 . I $G(^LEVAL("cand",pm,"estado"))="descartado" S el=0
 . I $F("|"_ch,("|"_pm_"|"))>0 S el=0
 . I el=1 S npin=npin+1,nc=nc+1,ch=ch_pm_"|"
 ; --- B) puntuados → buckets ^LAPL("s",score*4,nombre) ---
 TS
 K ^LAPL("s")
 ; ⚙️ CAP de la cadena: ^LAPL("cap") — antes era un 7 escrito a fuego en 3 sitios.
 S cap=+$G(^LAPL("cap")) I cap<1 S cap=7 S ^LAPL("cap")=cap
 ; 🧠 Peso de la COGNICIÓN en el orden (0 ⇒ solo calidad+velocidad, comportamiento viejo).
 S wc=$G(^LAPL("wcog")) I wc="" S wc=0.2 S ^LAPL("wcog")=wc
 S wc=+wc I wc<0 S wc=0 I wc>1 S wc=1
 S Vc=$G(^LCOG("ver")) I $L(Vc)<1 S Vc="1"
 ; ⚠️ AQUÍ NO VA `Q` NUNCA. En M-Light el `Q` dentro de un dot-F TERMINA el bucle (no
 ; salta la iteración): con `I <no puntuado> Q` el recorrido de ^LEVAL("score") se cortaba
 ; en el PRIMER modelo no puntuado (alfabéticamente, p.ej. dots-studio en estado r1) y los
 ; buckets quedaban casi vacíos → %LAPL no reordenaba por score, sólo «rellenaba» desde la
 ; cadena actual → un candidato nuevo NO PODÍA ENTRAR POR SCORE JAMÁS (medido 24-sep-2026:
 ; el stealth, con el mejor score combinado del ecosistema, seguía fuera y la rutina decía
 ; «sin cambios»). Patrón: flag (b=-1 ⇒ no entra). Misma trampa que en %LEVAL.
 S mm="" F  S mm=$O(^LEVAL("score",mm)) Q:mm=""  D
 . S est2=$G(^LEVAL("cand",mm,"estado"))
 . S sc=0,b=-1,cg=0
 . I est2="puntuado" S sc=+$G(^LEVAL("score",mm))
 . I est2="puntuado" S cg=+$G(^LCOG("res",Vc,mm,"sc"))
 . I wc>0,cg>0 S sc=sc*(1-wc)+cg*wc
 . I est2'="puntuado" S sc=0
 . I est2="puntuado" S b=(sc*100)\1
 . S ^LAPL("s",b,mm)=""
 TC
 ; --- B2) recorrer buckets desc (1000→0), dentro nombre asc ---
 S b=1001
 F  S b=b-1 Q:b<0  D
 . S mm2="" F  S mm2=$O(^LAPL("s",b,mm2)) Q:mm2=""  D
 . . S el2=1
 . . I nc>=cap S el2=0
 . . I $F("|"_ch,("|"_mm2_"|"))>0 S el2=0
 . . I el2=1 S nc=nc+1,ch=ch_mm2_"|"
 ; --- C) relleno desde la cadena actual (vivos, en su orden) ---
 S cur="",ci=""
 F  S ci=$O(^LLMFREE(ci)) Q:ci=""  D
 . S cm=$G(^LLMFREE(ci))
 . S cur=cur_cm_"|"
 . S el3=1
 . I cm="" S el3=0
 . I $F("|"_ch,("|"_cm_"|"))>0 S el3=0
 . I $G(^LEVAL("cand",cm,"estado"))="descartado" S el3=0
 . I el3=1,nc<cap S nc=nc+1,ch=ch_cm_"|"
 ; --- D) guardas ---
 I nc<3 W "lapl: solo ",nc," vivos — cadena INTACTA",! Q
 S ch7="",k=0
 F  S k=k+1 Q:k>cap  D
 . S m7=$P(ch,"|",k)
 . I m7'="" S ch7=ch7_m7_"|"
 S ch=ch7,nc=0
 S k=0 F  S k=k+1 Q:$P(ch,"|",k)=""  S nc=nc+1
 I ch=cur D  W "lapl: sin cambios (",nc," vivos · ",npin," pins)",!
 . ; La cadena no cambia, pero el VEREDICTO CADUCA: _llmfree_apply rechaza los de mas de
 . ; TTL_DIAS=2. Sin refrescar la fecha, el curador se bloquea PARA SIEMPRE aunque el nodo
 . ; este sano y la cadena sea buena — es un deadlock entre dos piezas correctas.
 . ; El veredicto dice "esta cadena es la buena HOY", y eso es verdad todos los dias, no
 . ; solo el dia que cambio. Medido el 24-sep-2026: fecha congelada en 67833 (20-sep).
 . ; ⚠️ La FECHA ENTRA EN EL HASH: hay que refrescar firma y fecha JUNTAS, o el aplicador
 . ; la tumbara por "firma NO coincide" (mismo bloqueo, otro sintoma).
 . S ^LEVAL("apl","cadena")=ch
 . S ^LEVAL("apl","fecha")=yd
 . S ^LEVAL("apl","sin_pin")=npin
 . S ^LEVAL("apl","n")=nc
 . S ^LAPL("sig")="nodo:neferu|"_ch_yd_"|evalfree-v2"
 . D FIRMA
 . S ^LEVAL("apl","firma")=$G(^LAPL("f8"))
 I ch=cur Q
 I 'dry D APLICA
 I dry W "lapl DRY — orden calculado (",nc," · pins ",npin,"):",!
 I dry D MOSTRAR
 I dry S ^LAPL("sig")="nodo:neferu|"_ch_yd_"|evalfree-v2"
 I dry D FIRMA
 I dry W "lapl: firma fnv8 = ",$G(^LAPL("f8")),!
 Q
SEED ; pins por defecto (política humana) — no pisa los existentes
 I '$D(^LEVAL("pref",1)) S ^LEVAL("pref",1)="nex-agi/nex-n2.5-pro:free"
 I '$D(^LEVAL("pref",2)) S ^LEVAL("pref",2)="nvidia/nemotron-3.5-lightning:free"
 I '$D(^LEVAL("pref",3)) S ^LEVAL("pref",3)="openrouter/free"
 I '$D(^LEVAL("pref",4)) S ^LEVAL("pref",4)="inclusionai/ling-3.0-flash-sante:free"
 I '$D(^LEVAL("pref",5)) S ^LEVAL("pref",5)="nvidia/nemotron-3-super-120b-a12b:free"
 W "lapl: pref sembrado (1..5)",!
 Q
FIRMA ; ^LAPL("f8") = FNV-1a 32 en 8 hex de ^LAPL("sig") (f64-safe: xor por bits, mul por mitades de 16)
 S s=$G(^LAPL("sig"))
 S h=2166136261,i=0
 F  S i=i+1 Q:i>$L(s)  D
 . S b=$A($E(s,i,i))
 . S lo=h#256,hi=(h-lo)/256
 . S x=0,pw=1,a=lo,bb=b,j=0
 . F  S j=j+1 Q:j>8  D
 . . S d1=a#2,d2=bb#2
 . . I d1'=d2 S x=x+pw
 . . S a=(a-d1)/2,bb=(bb-d2)/2,pw=pw*2
 . S hx=hi*256+x
 . S lo2=hx#65536,hi2=(hx-lo2)/65536
 . S p1=(lo2*16777619)#4294967296
 . S ph2=(hi2*16777619)#65536
 . S h=(p1+ph2*65536)#4294967296
 S f8="",j=0
 F  S j=j+1 Q:j>8  D
 . S d=h#16 S h=(h-d)/16
 . S f8=$E("0123456789abcdef",d+1,d+1)_f8
 S ^LAPL("f8")=f8
 Q
MOSTRAR ; imprime el orden calculado
 S k=0
 F  S k=k+1 Q:k>nc  D
 . S m9=$P(ch,"|",k)
 . S sc9=$G(^LEVAL("score",m9)),st9=$G(^LEVAL("cand",m9,"estado"))
 . S pin9=0,pi9=""
 . F  S pi9=$O(^LEVAL("pref",pi9)) Q:pi9=""  D
 . . I $G(^LEVAL("pref",pi9))=m9 S pin9=1
 . W k,". ",m9
 . I pin9=1 W " [pin]"
 . I st9="puntuado" W " score=",sc9
 . I st9'="",st9'="puntuado" W " (",st9,")"
 . W !
 Q
APLICA ; aplica + reporta v2 (el device POST va al final)
 ; ⚠️ SIN TS/TC (transacción) — medido 24-sep-2026: con ellas, el K de ^LLMFREE y las
 ; escrituras de la cadena DENTRO de la transacción NO persistían, aunque la rutina
 ; imprimiera «cadena aplicada (N · pins 5)» y el veredicto (^LEVAL("apl",…)) sí quedara
 ; escrito. Resultado: la cadena del nodo se quedaba VACÍA en cada aplicación.
 ; Fuera de TS/TC las mismas escrituras persisten (verificado). Y no protegían nada: la
 ; PDB del nodo es de un solo escritor.
 K ^LLMFREE
 S k=0 F  S k=k+1 Q:k>nc  S ^LLMFREE(k)=$P(ch,"|",k)
 S ^LEVAL("apl","cadena")=ch,^LEVAL("apl","fecha")=yd,^LEVAL("apl","sin_pin")=npin,^LEVAL("apl","n")=nc
 ; 🔒 SELLO DE FRESCURA (26-sep-2026): quien aplica la cadena deja su epoch en ^LLMCHAIN.
 ; Lo lee %ML para NO pisar este veredicto con una cadena publicada más vieja (regla: gana
 ; el MÁS FRESCO). Reloj único = epoch Unix; 47117 = días entre 1840-01-01 y 1970-01-01
 ; (la misma constante que usa el motor Rust para formatear $H).
 S ^LLMCHAIN("epoch")=($P($H,",",1)-47117)*86400+$P($H,",",2)
 S ^LLMCHAIN("fuente")="nodo:neferu/%LAPL",^LLMCHAIN("n")=nc
 S ^LEVAL("apl","epoch")=^LLMCHAIN("epoch")
 W "lapl: cadena aplicada (",nc," · pins ",npin,"): ",ch,!
 S ^LAPL("sig")="nodo:neferu|"_ch_yd_"|evalfree-v2"
 D FIRMA
 S f8=$G(^LAPL("f8")) S ^LEVAL("apl","firma")=f8
 ; pruebas: miembros de la cadena
 S pr="",sep="",k=0
 F  S k=k+1 Q:k>nc  D
 . S pm=$P(ch,"|",k)
 . S pk=+$G(^LEVAL("cand",pm,"rk")),pt=+$G(^LEVAL("cand",pm,"r",pk,"pts")),ps=+$G(^LEVAL("score",pm)),pint=+$G(^LEVAL("cand",pm,"r",pk,"int"))
 . S pok=1 I $G(^LEVAL("cand",pm,"estado"))="descartado" S pok=0
 . S pr=pr_sep_"{"_qt_"m"_qt_":"_qt_pm_qt_","_qt_"ok"_qt_":"_pok_","_qt_"pts"_qt_":"_pt_","_qt_"score"_qt_":"_ps_","_qt_"r"_qt_":"_pk_","_qt_"int"_qt_":"_pint_"}",sep=","
 S ru=$G(^CONFIG("llmfree_reporte")) I ru="" S ru="https://cadences.app/api/llmfree/reporte"
 S tok=$G(^CONFIG("llm_token")) I tok="" W "lapl: sin ^CONFIG(llm_token) — sin reporte",! Q
 S carr="",sep2="",k=0
 F  S k=k+1 Q:k>nc  S carr=carr_sep2_qt_$P(ch,"|",k)_qt,sep2=","
 S body="{"_qt_"origen"_qt_":"_qt_"nodo:neferu"_qt_","_qt_"cadena"_qt_":["_carr_"],"_qt_"cadena_pipe"_qt_":"_qt_ch_qt_","_qt_"pruebas"_qt_":["_pr_"],"_qt_"fecha"_qt_":"_yd_","_qt_"version"_qt_":"_qt_"evalfree-v2"_qt_","_qt_"firma"_qt_":"_qt_f8_qt_","_qt_"sin_pin"_qt_":"_npin_","_qt_"nota"_qt_":"_qt_"%LAPL: reorden por score (PREF primero)"_qt_"}"
 S ph="{"_qt_"Content-Type"_qt_":"_qt_"application/json"_qt_","_qt_"X-LLM-Token"_qt_":"_qt_tok_qt_"}"
 S pr2=$DEVICE("http:post",ru,body,ph)
 I $F(pr2,"""ok"":true")>0 W "lapl: reporte v2 enviado",! Q
 W "lapl: reporte resp ",$E(pr2,1,140),!
 Q
