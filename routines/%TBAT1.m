%TBAT1 ; T1 — objetivo NUEVO (cuadrados): ¿generaliza a otro algoritmo? — D ^%TBAT1
 I $G(^SK("_last"))'=77 S ^SK("_last")=77 K ^SELF("it"),^SELF("estado"),^SELF("err"),^SELF("_gm"),^SELF("modelo"),^SELF("proveedor")
 S ^SELF("objetivo")="Pon en ^TST(1..5) los cuadrados de los numeros del 1 al 5, en orden"
 S ^SELF("n")=5
 S ^SELF("exp",1)=1,^SELF("exp",2)=4,^SELF("exp",3)=9,^SELF("exp",4)=16,^SELF("exp",5)=25
 D ^%SELF
 W "TBAT1 fin: estado=",$G(^SELF("estado"))," en it=",$G(^SELF("it")),!
 Q
