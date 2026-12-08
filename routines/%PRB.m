%PRB ; sonda fase A instrumentada (temporal 18-sep) — D ^%PRB
 S ^ARBX("raiz")="NET",^ARBX("fase")="A",^ARBX("max")=10
 D COLA^%ARB("NET",10)
 S ^ARBX("_ok")=0,^ARBX("_sk")=0
 S na=+$G(^ARBX("_n")) W "na=",na,!
 F i=1:1:na D
 . S id=$G(^ARBX("_p",i))
 . S kk=$G(^KNO(id))
 . W "it",i," id=[",$E(id,1,36),"] klen=",$L(kk)," kk=[",$E(kk,1,24),"]",!
 . I id'="" I kk'="" S ^ARBX("_sk")=+$G(^ARBX("_sk"))+1 W "  SKIP-A sk=",$G(^ARBX("_sk")),!
 W "--- ahora las 2 lineas EXACTAS de %ARB (dos $G sueltos):",!
 F i=1:1:na D
 . S id=$G(^ARBX("_p",i))
 . W "it",i," id=[",$E(id,1,36),"]",!
 . I id'="" I $G(^KNO(id))'="" W "  cond1(call-skip)=CIERTO",!
 . I id'="" I $G(^KNO(id))="" W "  cond2(llamar)=CIERTO",!
 W "FIN ok=",$G(^ARBX("_ok"))," sk=",$G(^ARBX("_sk")),!
 Q
