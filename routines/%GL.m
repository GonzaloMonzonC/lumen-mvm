%GL(NS,LIM) ; %GL — listado de un global (subarbol). USO: D ^%GL("NS") · D ^%GL("NS",LIMITE)
 I $G(NS)="" S NS="SYS"
 I +$G(LIM)<1 S LIM=60
 S GLC=0,GLLIM=LIM,R="^"_NS
 W "^",NS," — subarbol (limite ",LIM," lineas)",!
 D GLPW^%GL(R,0)
 W "(",GLC," lineas)",!
 Q
GLPW(R,N) ; nivel N, ref R (puede llevar subs entre comillas)
 N k,RC
 I GLC>GLLIM Q
 S k="" F  S k=$O(@R(k)) Q:k=""  D
 . I GLC>GLLIM Q
 . S GLC=GLC+1
 . W $J("",N*2),k," = ",$E($G(@R(k)),1,50),!
 . S RC=R_"("_$C(34)_k_$C(34)_")"
 . I $E(R,$L(R))=")" S RC=$E(R,1,$L(R)-1)_","_$C(34)_k_$C(34)_")"
 . D GLPW^%GL(RC,N+1)
 Q
