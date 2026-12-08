%LVEL ; Backfill de VELOCIDAD (latencia de 1 llamada B1 por modelo) — F5.1 · 22-sep-2026
 ; D ^LVEL → mide 1 llamada por candidato y acumula ^LEVAL("cand",m,latl/latn) EN MS
 ; ⏱️ 24-sep-2026 — medía con $H y el dato salía inservible por lo mismo que en %LEVAL:
 ;   segundos enteros (200 ms y 900 ms → los dos 0), el pacing de 3 s dentro del delta y
 ;   los locales perdidos en el resume (tb0 vacío → `$H - 0` = segundos desde medianoche).
 ;   Ahora lee la latencia REAL del MOTOR con $DEVICE("llm:lat",id) → "net|total" en ms.
 ;   OJO: la fuente CANÓNICA de velocidad es una ronda completa — D ^%LEVAL("m",MODELO) —
 ;   que escribe los slots por ronda y recalcula score/vp con SCORE. Este backfill solo
 ;   rellena latl/latn de modelos ya puntuados sin repetir toda la batería.
 ; ⚠ M-Light: lista ANTES ($O sin devices) + índice fijo · device en línea propia · sin N
 S lst="",n=0,k=""
 F  S k=$O(^LEVAL("cand",k)) Q:k=""  S lst=lst_k_"|",n=n+1
 S got=0,d=$P($H,",",1)
 F i=1:1:n D
 . S k=$P(lst,"|",i)
 . I k="" Q
 . S pv=$G(^LEVAL("cand",k,"prov")) I pv="" S pv="openrouter"
 . S mm=k I pv="tom" S mm=$P(k,"/",2)
 . S id=$DEVICE("llm:fork","responde solo: ok","",pv,mm)
 . S r=$DEVICE("llm:await",id)
 . S lt=$DEVICE("llm:lat",id)
 . S ms=+$P(lt,"|",1)
 . S ^LEVAL("presu",d)=+$G(^LEVAL("presu",d))+1
 . W " ",k," → ",ms,"ms",!
 . I $L(r)>0,$E(r,1,9)'="LLM_ERROR",ms>0 S ^LEVAL("cand",k,"latl")=+$G(^LEVAL("cand",k,"latl"))+ms,^LEVAL("cand",k,"latn")=+$G(^LEVAL("cand",k,"latn"))+1,got=got+1
 W "lvel: ",got,"/",n," latencias (ms)",!
 Q
