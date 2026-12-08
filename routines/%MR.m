%MR(PROMPT,SYSTEM) ; %MR · Router LLM free-first (ecos/simulador): gratis -> DS excepcional
 ; uso: D ^%MR("prompt") [,"system"] · resultado en ^ROUTER("ultima","texto")
 ; silencioso con ^QUIET("mr")=1
 ; lista de modelos: subindices ^LLMFREE(1..N) (los escribe el setup; aqui NO se parsea nada)
 I $G(PROMPT)="" D USO^%MR Q
 S m=$G(^SESSION("chat","mode"))
 I m'="",$G(SYSTEM)="" S SYSTEM=$G(^PERSONALITY(m,"identity"))
 I '$D(^LLMFREE(1)) S ^LLMFREE(1)="nvidia/nemotron-3-super-120b-a12b:free"
 S mrq=$G(^QUIET("mr")),mrdone=0
 I 'mrq W "MR: gratis primero...",!
 S mrk=0
 F  S mrk=$O(^LLMFREE(mrk)) Q:mrk=""  D
 . I mrdone S mrk=999 Q
 . S mrmodelo=$G(^LLMFREE(mrk))
 . I 'mrq W "  -> ",mrmodelo,"...",!
 . S mrresp=$DEVICE("llm:call",PROMPT,$G(SYSTEM),"openrouter",mrmodelo)
 . S mrok=1
 . I mrresp="" S mrok=0
 . I $E(mrresp,1,9)="LLM_ERROR" S mrok=0
 . I $E(mrresp,1,4)="HTTP" S mrok=0
 . S ^ROUTER("stats","free","fail")=$G(^ROUTER("stats","free","fail"))+1
 . I mrok S ^ROUTER("stats","free","fail")=$G(^ROUTER("stats","free","fail"))-1 S ^ROUTER("stats","free","ok")=$G(^ROUTER("stats","free","ok"))+1 S ^ROUTER("stats",mrmodelo,"ok")=$G(^ROUTER("stats",mrmodelo,"ok"))+1 S mrdone=1 S ^MRW("resp")=mrresp
 . ; ── FIX 07-oct-2026 (bug 404 de neferu): si el modelo esta MUERTO (404/400),
 . ; marcarlo DESCARTADO y sacarlo de la cadena AL VUELO, sin esperar al ciclo
 . ; de 6h de %LEVAL/%LAPL. Antes, un modelo retirado por OpenRouter seguia en
 . ; la cadena dando 404 (+3s de pacing cada vez) porque %LEVAL no re-prueba
 . ; los 'puntuado' (linea 80) y los pins de %LAPL mandan sin test.
 . ; El clasificador ($F, no $P 2-arg) distingue MUERTO de rate-limit temporal.
 . I 'mrok S mrc=$$CLASE^%ERRLLM(mrresp) I mrc=1!(mrc=2) D
 . . S ^LEVAL("cand",mrmodelo,"estado")="descartado"
 . . S ^LEVAL("cand",mrmodelo,"muerto")=$H
 . . S ^LEVAL("cand",mrmodelo,"muerto_motivo")=$E(mrresp,1,120)
 . . S ^ROUTER("stats",mrmodelo,"muerto")=$H
 . . I 'mrq W "     MUERTO (",$S(mrc=1:"404 retirado",1:"400 invalido"),") -> descartado",!
 . I 'mrok,'mrq W "     fallo: ",$E(mrresp,1,80),!
 I mrdone=0 S ^ROUTER("stats","deepseek","ok")=$G(^ROUTER("stats","deepseek","ok"))+1
 I mrdone=0 S mrresp=$DEVICE("llm:call",PROMPT,$G(SYSTEM),"deepseek","deepseek-v4-flash")
 I mrdone=0,'mrq W "  -> excepcional: deepseek-v4-flash",!
 I mrdone=1 S mrresp=$G(^MRW("resp"))
 S ^ROUTER("ultima","texto")=mrresp
 S ^ROUTER("ultima","cuando")=$H
 S ^ROUTER("ultima","via")="free"
 I mrdone=0 S ^ROUTER("ultima","via")="deepseek"
 I 'mrq W "respuesta (",$G(^ROUTER("ultima","via")),"): ",mrresp,!
 Q
USO
 W "uso: D ^%MR(""prompt"") [,""system""]",!
 W "lista: ^LLMFREE(1..N) — S ^LLMFREE(1)=""modelo:free""",!
 W "stats gratis: ",$G(^ROUTER("stats","free","ok"))," ok · ",$G(^ROUTER("stats","free","fail"))," fallos · DS: ",$G(^ROUTER("stats","deepseek","ok")),!
 Q
