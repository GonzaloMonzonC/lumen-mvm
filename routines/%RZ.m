%RZ ; mini-arbol: aisla COLA/WA — D ^%RZ
 S root="ARB",fase="A",max=12
 W "[RZ] antes de COLA",!
 D COLA^%ARB(root,max)
 W "[RZ] tras COLA",!
 S ^ARB("_ok")=0,^ARB("_sk")=0
 S na=+$G(^ARB("_n")) F i=1:1:na D
 . S id=$G(^ARB("_p",i))
 . W "[RZ] pendiente ",i," = [",id,"]",!
 W "[RZ] fin",!
 Q
