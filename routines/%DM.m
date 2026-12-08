%DM(NS,OFF) ; %DM — referencias DDP (mounts). D ^%DM · D ^%DM("KANBAN") monta · D ^%DM("KANBAN",0) desmonta
 I $G(NS)="" D LIST^%DM Q
 I $G(OFF)=0 K ^CONFIG("mount",NS) W "desmontado ^",NS,! D LIST^%DM Q
 S ^CONFIG("mount",NS)=NS
 W "montado ^",NS," -> hub (",$G(^CONFIG("ddp_peer")),")",!
 W "lecturas: fetch bajo demanda + cache acotada (sin cargar la PDB local)",!
 D LIST^%DM Q
LIST
 W "== Referencias DDP (mounts) ==",!
 S k="",n=0 F  S k=$O(^CONFIG("mount",k)) Q:k=""  S n=n+1 W "  ^",k," -> hub",!
 I n=0 W "  (ninguno)",!
 W "cache: ",$DEVICE("ddp:cache"),!
 W "uso: D ^%DM(""NS"") monta · D ^%DM(""NS"",0) desmonta · $DEVICE(""ddp:cache"",""clear"") limpia",!
 Q
