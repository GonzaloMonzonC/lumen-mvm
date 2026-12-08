%RB ; bisect v2b — D ^%RB
 S ^ZZ("_n")=1
 S ^ZZ("h","a")=1
 ; ── t4: la LINEA LARGA del %ARB (I + S+S+S encadenados)
 S ^ZZ("_m")=0
 I $G(^ZZ("h","a"))'="" S ^ZZ("_m")=+$G(^ZZ("_m"))+1 S ^ZZ("_pm",^ZZ("_m"))="X" S ^ZZ("_tm","a")=$G(^ZZ("h","a"))
 W "t4 _m=",^ZZ("_m")," _pm=",$G(^ZZ("_pm")),!
 ; ── t5: la version DOT-BLOCK (el fix propuesto)
 S ^ZZ("_q")=0
 I $G(^ZZ("h","a"))'="" D
 . S nn=+$G(^ZZ("_q"))+1
 . S ^ZZ("_q")=nn
 . S ^ZZ("_pq",nn)="Y"
 . S ^ZZ("_tq","a")=$G(^ZZ("h","a"))
 W "t5 _q=",^ZZ("_q")," _pq=",$G(^ZZ("_pq",1)),!
 Q
