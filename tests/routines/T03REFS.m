T03 ; T03 · Las puertas lejanas — refs DDP sin materializar
 W "── T03 · Las puertas lejanas ────────────────────",!
 S ^CONFIG("mount","KANBAN")="KANBAN"
 W "niche_4 se llama: ",$G(^KANBAN("niche","niche_4","name")),!
 W "Puertas del valle (nidos):",!
 S k="" F  S k=$O(^KANBAN("niche",k)) Q:k=""  W "   → ",k,!
 W "$D(niche_1) = ",$D(^KANBAN("niche","niche_1")),"   (10 = hijos sin valor propio)",!
 W "Caché: ",$DEVICE("ddp:cache"),!
 K ^CONFIG("mount","KANBAN")
 W "«El nodo abre puertas del valle sin traerse el valle.»,",!
 Q
