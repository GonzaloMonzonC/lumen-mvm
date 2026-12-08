%Z ; %Z — ZL/ZS estilo MSM: el buffer ^EDIT es un GLOBAL; ZS graba a routines/
 ; Uso (Gonzalo, 17-sep-2026 — «en MSM se hacía ZL de una y ZS con otro nombre»):
 ;   D ZL^%Z("NOMBRE")           ; fuente ^SYSINFO → buffer ^EDIT(NOMBRE,n)
 ;   S ^EDIT("NOMBRE",2)="..."   ; editar el GLOBAL (como el ^ROUTINE de MSM)
 ;   D ZS^%Z("NOMBRE")           ; graba routines/NOMBRE.m + recarga en caliente
 ;   D ZS^%Z("NOMBRE","OTRO")    ; graba COMO OTRO nombre (ZSave As) + recarga
ZL(N) I $G(N)="" W "uso: D ZL^%Z(""NOM"") · D ZS^%Z(""NOM""[,""OTRO""])",! Q
 I $D(^SYSINFO("fuente",N))=0 W "no existe la fuente ",N," — ¿D ^%GL lista rutinas?",!
 Q:$D(^SYSINFO("fuente",N))=0
 K ^EDIT(N)
 S c=0,j="" F  S j=$O(^SYSINFO("fuente",N,j)) Q:j=""  S c=c+1 S ^EDIT(N,c)=^SYSINFO("fuente",N,j)
 W "ZL ",N," → ^EDIT(",N,",",c," lineas) · edita y D ZS^%Z(",N,")",!
 Q
ZS(N,D) I $G(N)="" W "uso: D ZS^%Z(""NOM""[,""OTRO""])",! Q
 S N=$TR(N,"abcdefghijklmnopqrstuvwxyz","ABCDEFGHIJKLMNOPQRSTUVWXYZ")
 I $G(D)="" S D=N
 S D=$TR(D,"abcdefghijklmnopqrstuvwxyz","ABCDEFGHIJKLMNOPQRSTUVWXYZ")
 I $D(^EDIT(N))=0 W "no hay ^EDIT(",N,") — usa D ZL^%Z(""",N,""") antes",! Q
 W $DEVICE("zroutines:save",N,D),!
 ; espejo ^EDIT(N) → ^SYSINFO("fuente",D) para que el nombre nuevo ya converse
 K ^SYSINFO("fuente",D)
 S c=0,j="" F  S j=$O(^EDIT(N,j)) Q:j=""  S c=c+1 S ^SYSINFO("fuente",D,c)=^EDIT(N,j)
 Q
