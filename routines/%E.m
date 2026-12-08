%E(NAME) ; %E — editor de lineas (v1). Uso: D ^%E("NOMBRE") → editar ^EDIT("NOMBRE",n) → :save NOMBRE
 I $G(NAME)="" W "uso: D ^%E(""NOMBRE"") · guardar: :save NOMBRE",!
 Q:$G(NAME)=""
 I $D(^SYSINFO("fuente",NAME))=0 W "no existe la rutina ",NAME,!
 Q:$D(^SYSINFO("fuente",NAME))=0
 I $D(^EDIT(NAME))=0 D COPIA^%E(NAME)
 W "== RUTINA ",NAME," · ^EDIT(",NAME,",n) ==",!
 S i=0 F  S i=$O(^EDIT(NAME,i)) Q:i=""  W i,": ",^EDIT(NAME,i),!
 W "-----------------------------------",!
 W "editar:   S ^EDIT(""",NAME,""",2)=""nuevo texto""    (n NUMERICO: usa 2, no ""2"")",!
 W "insertar: S ^EDIT(""",NAME,""",n+1)=""...""  (desplaza los siguientes)",!
 W "borrar:   K ^EDIT(""",NAME,""",n)   ·   rever: D ^%E(""",NAME,""")",!
 W "guardar:  :save ",NAME,"  (consola: /m :save ",NAME,")  →  routines/",NAME,".m + recarga",!
 Q
COPIA(NAME) ; copia ^SYSINFO("fuente",NAME,j) → ^EDIT(NAME,c) con sub numerico
 ; OJO: el cursor j NO se convierte a numero (si no, $O repite String("1")
 ; por la dualidad Number/String) — el contador c va aparte.
 W "copiando fuente a ^EDIT(",NAME,",n)...",!
 S c=0,j=""
 F  S j=$O(^SYSINFO("fuente",NAME,j)) Q:j=""  S c=c+1 S ^EDIT(NAME,c)=^SYSINFO("fuente",NAME,j)
 Q
