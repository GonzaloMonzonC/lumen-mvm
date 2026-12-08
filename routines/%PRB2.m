%PRB2 ; bateria A: constructos I/D (18-sep) — D A1^%PRB2 ... D A9^%PRB2
A1 ; cadena I numerica + D (falsa)
 S oc=0
 F i=1:1:3 D
 . I 1=1 I 1=0 D
 .. S oc=oc+1
 W "A1 oc=",oc," (esp 0)",!
 Q
A2 ; cadena I numerica + D (cierta)
 S oc=0
 F i=1:1:3 D
 . I 1=1 I 1=1 D
 .. S oc=oc+1
 W "A2 oc=",oc," (esp 3)",!
 Q
A3 ; estilo ARB exacto, cond falsa
 K ^TQ S ^TQ("k1")="V"
 S id="k1",oc=0
 F i=1:1:2 D
 . I id'="" I $G(^TQ(id))="" D
 .. S oc=oc+1
 W "A3 oc=",oc," (esp 0)",!
 Q
A4 ; estilo ARB exacto, cond cierta
 S id="k1",oc=0
 F i=1:1:2 D
 . I id'="" I $G(^TQ(id))'="" D
 .. S oc=oc+1
 W "A4 oc=",oc," (esp 2)",!
 Q
A5 ; skip estilo ARB (cadena I+I+S)
 S id="k1",sk=0,ca=0
 F i=1:1:2 D
 . I id'="" I $G(^TQ(id))'="" S sk=sk+1
 . I id'="" I $G(^TQ(id))="" S ca=ca+1
 W "A5 sk=",sk," ca=",ca," (esp 2 0)",!
 Q
A6 ; dot-3 anidado
 S oc=0
 F i=1:1:2 D
 . I 1=1 D
 .. I 1=1 D
 ... S oc=oc+1
 W "A6 oc=",oc," (esp 2)",!
 Q
A7 ; top-level cadena I+I+D
 S oc=0
 I 1=1 I 1=1 D
 . S oc=oc+1
 W "A7 oc=",oc," (esp 1)",!
 Q
A8 ; flag + single-I-D (diseno candidato v2.2)
 S id="k1",sk=0,ca=0
 F i=1:1:2 D
 . S go=0
 . I id'="" I $G(^TQ(id))'="" S sk=sk+1 S go=9
 . I id'="" I $G(^TQ(id))="" S go=1
 . I go=1 D
 .. S ca=ca+1
 W "A8 sk=",sk," ca=",ca," (esp 2 0)",!
 Q
A9 ; id vacio + guards
 S sk=0,ca=0
 F i=1:1:2 D
 . S id=""
 . I id="" S go=0
 . I id'="" I $G(^TQ(id))'="" S sk=sk+1 S go=9
 . I id'="" I $G(^TQ(id))="" S go=1
 . I go=1 D
 .. S ca=ca+1
 W "A9 sk=",sk," ca=",ca," (esp 0 0)",!
 Q
