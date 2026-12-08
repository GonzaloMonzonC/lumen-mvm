T07 ; T07 · Miles de piedras en 256 MB — escala local + refs remotas
 W "── T07 · Miles de piedras en 256 MB ─────────────",!
 K ^BULK2
 F i=1:1:2000 S ^BULK2(i)="piedra "_i
 S c=0,kk="" F  S kk=$O(^BULK2(kk)) Q:kk=""  S c=c+1
 W "1) Escritas y recorridas: ",c," filas locales",!
 S ^CONFIG("mount","KANBAN")="KANBAN"
 S n=0,k="" F  S k=$O(^KANBAN("task",k)) Q:k=""  S n=n+1
 W "2) Tareas remotas recorridas en el hub: ",n," (sin traerlas todas)",!
 W "3) Caché: ",$DEVICE("ddp:cache"),!
 K ^CONFIG("mount","KANBAN")
 K ^BULK2
 W "4) Limpieza: ni un kilo de lastre. «Miles de piedras, memoria quieta.»,",!
 Q
