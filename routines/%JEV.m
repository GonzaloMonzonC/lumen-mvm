%JEV(JSTA,JQN,JINS) ; %JEV · DECISION TIPADA via TypeSafe Jev (System One) — NO es un chat
 ; Devuelve: ^TMP("JEV","noul") 0..1 · ^TMP("JEV","st") 0 ok | 1 sin clave | 2 red | 3 ilegible
 ;           ^TMP("JEV","body") el cuerpo enviado (para depurar) · ^TMP("JEV","raw") la respuesta
 ;
 ; ⚠️⚠️ TODAS las variables llevan prefijo J para NO PISAR AL QUE LLAMA.
 ;   En M NO HAY VARIABLES LOCALES: `%JEV` y quien lo llama COMPARTEN el mismo espacio.
 ;   Medido 26-sep-2026: con nombres cortos (`k`,`r`,`p`) esto rompia TODO —
 ;   `%JEV` usaba `k` para la clave y `r`/`p` para su respuesta, asi que al volver dejaba
 ;   destrozadas la respuesta y la puntuacion del que llamaba (%LV4 daba 111/10 en vez de 9.7,
 ;   y parecia un fallo del proveedor). REGLA: aqui, TODO con prefijo J.
 S JSTA=$G(JSTA),JQN=$G(JQN),JINS=$G(JINS)
 I JQN="" S JQN="respuesta"
 I JINS="" S JINS="Does this text correctly answer the task? Be strict: a wrong or empty answer is false."
 S JBS=$C(92),JQT=$C(34)
 S ^TMP("JEV","st")=-1,^TMP("JEV","noul")="",^TMP("JEV","raw")="",^TMP("JEV","body")=""
 S JK=$G(^CONFIG("jev_key"))
 I JK="" W "jev: sin ^CONFIG(jev_key) — nada que hacer",! S ^TMP("JEV","st")=1 Q
 S JMO=$G(^CONFIG("jev_model")) I JMO="" S JMO="jev-latest"
 ; --- escapar para que el JSON no se rompa ---
 ; ⚠️⚠️ `$TR` NO PUEDE CONVERTIR 1 CARACTER EN 2. Escrito con $TR, `"`->`\"` y salto->`\n`
 ;   NO ESCAPABAN NADA (silenciosamente), asi que cualquier respuesta con comillas o saltos
 ;   —o sea TODO el codigo— rompia el cuerpo y la API devolvia
 ;   422 "Request body must be a JSON object". Medido 26-sep-2026.
 ;   El idiom que SI funciona es partir por $P y re-unir con el escape.
 ; 1) barra -> doble barra (primero, para no re-escapar lo que insertemos luego)
 S JNP=$L(JSTA)-$L($TR(JSTA,JBS,""))+1,JJN="",JJY=0
 F  S JJY=JJY+1 Q:JJY>JNP  S JPC=$P(JSTA,JBS,JJY),JJN=$S(JJY>1:JJN_JBS_JBS_JPC,1:JPC)
 S JSTA=JJN
 ; 2) comilla -> barra + comilla
 S JNP=$L(JSTA)-$L($TR(JSTA,JQT,""))+1,JJN="",JJY=0
 F  S JJY=JJY+1 Q:JJY>JNP  S JPC=$P(JSTA,JQT,JJY),JJN=$S(JJY>1:JJN_JBS_JQT_JPC,1:JPC)
 S JSTA=JJN
 ; 3) saltos y tabs -> ESPACIO (1 a 1: aqui $TR si vale). Al juez le da igual el salto.
 S JSTA=$TR(JSTA,$C(10)," "),JSTA=$TR(JSTA,$C(13)," "),JSTA=$TR(JSTA,$C(9)," ")
 ; --- cuerpo ---
 S JBD="{"_JQT_"state"_JQT_":"_JQT_JSTA_JQT_","_JQT_"model"_JQT_":"_JQT_JMO_JQT_","_JQT_"questions"_JQT_":{"
 S JBD=JBD_JQT_JQN_JQT_":{"_JQT_"type"_JQT_":"_JQT_"noul"_JQT_","_JQT_"instructions"_JQT_":"_JQT_JINS_JQT_"}}}"
 S ^TMP("JEV","body")=JBD
 S JHD="{"_JQT_"Content-Type"_JQT_":"_JQT_"application/json"_JQT_","_JQT_"Authorization"_JQT_":"_JQT_"Bearer "_JK_JQT_","_JQT_"User-Agent"_JQT_":"_JQT_"Mozilla/5.0 (compatible; LUMEN-MVM)"_JQT_"}"
 S JU=$G(^CONFIG("jev_url")) I JU="" S JU="https://jevmodel.org/v1/systemone"
 ;   ⚠️ HOST: es jevmodel.org, NO api.typesafe.ai (misma clave: 200 alli, 401 aqui)
 S JR=$DEVICE("http:post",JU,JBD,JHD)
 S ^TMP("JEV","raw")=$E(JR,1,600)
 I JR="" W "jev: sin respuesta (red o timeout)",! S ^TMP("JEV","st")=2 Q
 I $F(JR,"authentication_error")>0 W "jev: clave RECHAZADA",! S ^TMP("JEV","st")=1 Q
 I $F(JR,"noul")=0 W "jev: sin noul en la respuesta: ",$E(JR,1,140),! S ^TMP("JEV","st")=3 Q
 S JX=$F(JR,"noul")
 S JV=$E(JR,JX,$L(JR)),JC=$F(JV,":") I JC=0 S ^TMP("JEV","st")=3 Q
 S JV=$E(JV,JC,$L(JV))
 S JY=0 F  S JY=JY+1 Q:JY>12  Q:$A($E(JV,1,1))>45
 S JNUM="",JY=0
 F  S JY=JY+1 Q:JY>16  D
 . S JZ=$E(JV,1,1),JAC=$A(JZ)
 . I JAC>45,JAC<58 S JNUM=JNUM_JZ S JV=$E(JV,2,$L(JV))
 I JNUM="" W "jev: noul ilegible en ",$E(JR,1,140),! S ^TMP("JEV","st")=3 Q
 S ^TMP("JEV","noul")=+JNUM,^TMP("JEV","st")=0
 W "jev: ",JQN," = ",+JNUM,!
 Q
