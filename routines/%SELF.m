%SELF ; %SELF — agente auto-mejorable (v1) · genera su rutina, la instala (ZS) y se prueba
 ; El lanzador (humano, cron u otro agente) prepara el objetivo y lanza D ^%SELF:
 ;   S ^SELF("objetivo")="...",^SELF("n")=5
 ;   S ^SELF("exp",1)=2 ... ^SELF("exp",5)=11      (esperado en ^TST(i))
 ;   K ^SELF("it"),^SELF("estado"),^SELF("err")    (nuevo objetivo)
 ;   D ^%SELF
 ; El agente escribe SIEMPRE la misma rutina (%AUTO): se mejora a sí mismo
 ; usando el fallo del test como feedback en la iteración siguiente.
 ; Params opcionales: ^SELF("nombre") (def %AUTO) · ^SELF("max") (def 4) · ^SELF("modelo")
 S nom=$G(^SELF("nombre")) I nom="" S nom="%AUTO"
 S max=+$G(^SELF("max")) I max<1 S max=4
 ; 💰 REGLA (Gonzalo 18-sep): CÓDIGO = DeepSeek de PAGO **deepseek-flash** (sin thinking:
 ; v4-pro «piensa» y cuela su razonamiento en la respuesta → código basura + lentitud).
 ; Overridable: ^SELF("proveedor"/"modelo") > ^CONFIG("codigo_proveedor"/"codigo_modelo") > defaults
 I $G(^SELF("proveedor"))="" S ^SELF("proveedor")=$G(^CONFIG("codigo_proveedor"))
 I $G(^SELF("proveedor"))="" S ^SELF("proveedor")="deepseek"
 I $G(^SELF("modelo"))="" S ^SELF("modelo")=$G(^CONFIG("codigo_modelo"))
 I $G(^SELF("modelo"))="" S ^SELF("modelo")="deepseek-flash"
 I $G(^SELF("objetivo"))="" W "falta ^SELF(""objetivo"")",! Q
 W "[SELF] objetivo: ",$G(^SELF("objetivo"))," · max ",max," iter",!
 F  S ^SELF("it")=+$G(^SELF("it"))+1 Q:^SELF("it")>max  D INTENTO^%SELF Q:$G(^SELF("estado"))="ok"  Q:$G(^SELF("estado"))="sin_testigo"
 I $G(^SELF("estado"))="ok" W "OK: conseguido en la iteracion ",^SELF("it"),!
 E  I $G(^SELF("estado"))="sin_testigo" W "SIN TESTIGO: no se ha generado nada (",^SELF("it")," intento, sin llamar al modelo)",!
 E  W "FALLO: no conseguido en ",^SELF("it")," intento(s) · ultimo: ",$G(^SELF("err")),!
 Q
INTENTO ; un intento: prev → prompt → llm → parse → ZS → test → estado
 ; —— TESTIGO OBLIGATORIO (9-dic-2026) ——
 ; Si el lanzador no puso ^SELF("exp",1..n), el test compara ^TST(i) contra 0 y
 ; CUALQUIER rutina pasa: una que no escribe ^TST deja 0 y coincide. Es
 ; auto-engaño con firma — se instalaba código sin haberlo verificado nunca.
 ; El testigo se pone desde un fichero de casos del repo (examples/expertos/casos),
 ; NUNCA lo genera el modelo que escribe el código.
 I $G(^SELF("exp",1))="" S ^SELF("estado")="sin_testigo" S ^SELF("err")="falta ^SELF(""exp"",1..n): sin testigo externo no se genera ni se instala" W "   X sin testigo externo: no se genera ni se instala",! Q
 S nom=$G(^SELF("nombre")) I nom="" S nom="%AUTO"
 S prev="",j="" F  S j=$O(^EDIT(nom,j)) Q:j=""  S prev=prev_$G(^EDIT(nom,j))_$C(10)
 S pr="Eres un programador MUMPS (dialecto M-Light, sintaxis clasica)."_$C(10)
 S pr=pr_"OBJETIVO: "_$G(^SELF("objetivo"))_$C(10)
 S pr=pr_"FORMATO OBLIGATORIO:"_$C(10)
 S pr=pr_"1) SOLO codigo M. Nada de markdown ni explicaciones."_$C(10)
 S pr=pr_"2) Primera linea exactamente: "_nom_" ; descripcion corta"_$C(10)
 S pr=pr_"3) Los resultados van a ^TST(1), ^TST(2), ... ^TST("_$G(^SELF("n"))_")"_$C(10)
 S pr=pr_"4) Permite: S F I E W Q D $G $O $P $L $TR $C $E, numeros, strings, operadores + - * / = '= < >"_$C(10)
 S pr=pr_"5) En bucles F garantiza el AVANCE (incrementa la variable) y una condicion Q de salida clara. Nada de bucles que puedan colgarse."_$C(10)
 S pr=pr_"6) MUY CONCISO: maximo 15 lineas de codigo. SIN razonamiento, SIN borradores, SIN analisis: SOLO la rutina final, una vez."_$C(10)
 S pr=pr_"7) CLAVE M: el cuerpo de un F es EL RESTO DE SU MISMA LINEA. Las lineas siguientes corren DESPUES del bucle. Todo lo que deba repetirse (incluido el guardado) va EN LA MISMA LINEA del F, o en una etiqueta llamada con D AUX^"_nom_". NUNCA escribas D AUX a secas: sin ^RUTINA M-Light NO encuentra la etiqueta y la rutina hace otra cosa."_$C(10)
 I +$G(^SELF("it"))>1 S pr=pr_$C(10)_"TU INTENTO ANTERIOR:"_$C(10)_prev_$C(10)_"FALLO: "_$G(^SELF("err"))_$C(10)_"Devuelve la rutina COMPLETA corregida."
 S ITN=$G(^SELF("it")) I '$D(^SELF("_gm",ITN)) S ^SELF("_gm",ITN)=1 W "   iter ",ITN,": generando con ",$G(^SELF("modelo")),"...",!
 S r=$DEVICE("llm:call",pr,"",$G(^SELF("proveedor")),$G(^SELF("modelo")))
 I $E(r,1,9)="LLM_ERROR" S ^SELF("err")="LLM: "_$E(r,1,120) W "   X ",$E(r,1,80),! Q
 S cod=$TR(r,$C(96),"") S cod=$TR(cod,$C(13),"")
 S n=$L(cod,$C(10))
 S k=0,emp=0,ini=0 F i=1:1:n S ln=$P(cod,$C(10),i) I emp=0,$L(ln)>0 S ln2=$P(ln," ",1) I ln2=nom!(ln2="%AUTO") S emp=1,ini=i
 TS
 K ^EDIT(nom)
 I emp=1 F i=ini:1:n S ln=$P(cod,$C(10),i) D COL^%SELF
 TC
 I k=0 S ^SELF("err")="sin codigo parseable ["_$E(r,1,100)_"] len="_$L(r) S ^SELF("ulr")=r W "   X sin codigo",! Q
 S z=$DEVICE("zroutines:save",nom,nom)
 W "   ",z,!
 ; —— SANDBOX (18-sep): el candidato se prueba en un HIJO con timeout —
 ;    un cuelgue ya no mata nada: se caza, se cancela el hijo y queda como feedback.
 K ^TST
 S nn=+$G(^SELF("n")) I nn<1 S nn=5
 ; v2.11: exp EMBEBIDOS — el hijo lee el DISCO (los globals vivos del padre aún
 ; no están volcados: ^SELF("exp") le llegaba vacío). Cada check en SU línea.
 S chk="K ^TST D ^"_nom_$C(10)_" S ok=1"
 F i=1:1:nn S chk=chk_$C(10)_" I +$G(^TST("_i_"))'="_+$G(^SELF("exp",i))_" S ok=0"
 S chk=chk_$C(10)_"W ""VED"",ok,"":"" F i=1:1:nn W +$G(^TST(i)),"","""
 ; El hijo escribe ^TST para comprobarlo, y la base la tiene abierta el padre:
 ; sin "ro" el hijo muere con "database is locked" (SQLite, un escritor). Con
 ; "ro" todo ocurre en memoria del hijo y la comparacion sigue siendo valida.
 S so=$DEVICE("spawn:run",chk,$G(^SELF("timeout")),"ro")
 I $E(so,1,7)="TIMEOUT" S ^SELF("estado")="fallo" S ^SELF("err")="TIMEOUT: bucle colgado. RECUERDA: el cuerpo de un F es el resto de SU linea; lo que pongas en lineas siguientes NO se repite y corre solo al acabar el bucle. Mete las acciones repetidas en la MISMA linea del F, o llama a una etiqueta (D AUX^"_nom_")." W "   X sandbox: ",$E(so,1,110),! Q
 I $F(so,"VED1")>0 S ^SELF("estado")="ok" S ^TSTOK=1 W "   TEST OK — ^TST(1..",nn,") correctos",! Q
 I $E(so,1,6)'="exit=0" S ^SELF("estado")="fallo" S ^SELF("err")="EL CODIGO FALLO AL EJECUTAR. Error real: ["_$E($P(so,"[stderr]",2),1,170)_"] Corrige ese error." W "   X sandbox: ",$E(so,1,120),! Q
 ; Diagnostico: si el codigo llama a una etiqueta local sin ^RUTINA, M-Light no
 ; la encuentra y los valores salen mal por eso, no por el algoritmo.
 S malD=0 F i=1:1:n S ln=$P(cod,$C(10),i) I $F(ln," D ")>0,$F($P(ln," D ",2),"^")=0 S malD=1
 I malD S ^SELF("err")="llamada a etiqueta local SIN ^RUTINA (D AUX en vez de D AUX^"_nom_"): M-Light no la resuelve. Reescribe sin etiquetas o con D ETIQ^"_nom_"." W "   TEST FALLO (etiqueta local sin ^RUTINA)",! Q
 S ^SELF("estado")="fallo" S ^SELF("err")="los ^TST no cuadran. OBTENIDOS: ["_$E($P(so,":",2),1,80)_"] — revisa el algoritmo (el guardado ^TST(C)=N es correcto)." W "   TEST FALLO (valores)",! Q
 S ^SELF("estado")="ok" S ^TSTOK=1 W "   TEST OK — ^TST(1..",nn,") correctos",!
 ; (v2.6: sin ELSE — el flujo pasa por VED arriba)
 Q
COL ; añade UNA línea de `ln` a ^EDIT(nom,...): corta en prosa (fin en punto o dos puntos) y capa a 80
 I $L(ln)=0 Q
 S L3=$L(ln),C3=$E(ln,L3,L3)
 I C3="." Q
 I C3=":" Q
 I k'<80 Q
 S k=k+1 S ^EDIT(nom,k)=ln
 Q
