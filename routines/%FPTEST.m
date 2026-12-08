%FPTEST ; prueba: el fiber persiste en el PDB compartido
 K ^ZT
 S id=$FIBER("bg","S ^ZT(1)=111,^ZT(2)=222")
 S r=$FIBER("join",id)
 W "job=",id," join=[",r,"]",!
 W "desde el mismo proceso: ZT1=",$G(^ZT(1))," ZT2=",$G(^ZT(2)),!
 Q
