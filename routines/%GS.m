%GS(NS,LIM) ; %GS — volcar un global como sentencias M (export/replay). USO: D ^%GS("NS") · D ^%GS("NS",LIMITE)
 I $G(NS)="" S NS="SYS"
 I +$G(LIM)<1 S LIM=80
 S GSC=0,GSLIM=LIM,GSNS=NS,R="^"_NS
 W "; dump de ^",NS," (max ",LIM," sentencias)",!
 D GSPW^%GS(R,"")
 W "; fin dump (",GSC," sentencias) — pega en otra MVM para reconstruir",!
 Q
GSPW(R,P) ; P = texto de subs padre ("" o ,"a","b")
 N k,RC,V,CP,NP,OUT,GI,CH
 I GSC>GSLIM Q
 S k="" F  S k=$O(@R(k)) Q:k=""  D
 . I GSC>GSLIM Q
 . S GSC=GSC+1
 . S CP=$C(34)_k_$C(34)
 . S RC=R_"("_CP_")"
 . I $E(R,$L(R))=")" S RC=$E(R,1,$L(R)-1)_","_CP_")"
 . S NP=P
 . I P="" S NP=CP
 . I P'="" S NP=P_","_CP
 . S V=$G(@R(k))
 . I V'="" D
 . . S OUT="" F GI=1:1:$L(V) S CH=$E(V,GI,GI) S OUT=OUT_CH I CH=$C(34) S OUT=OUT_$C(34)
 . . W "S ^",GSNS,"(",NP,")=""",OUT,"""",!
 . D GSPW^%GS(RC,NP)
 Q
