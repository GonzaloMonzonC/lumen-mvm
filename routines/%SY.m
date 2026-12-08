%SY ; %SY · Sync del nodo (F4) — bandeja de salida + crónica al hub
 I $G(^CONFIG("ddp_peer"))="" W "sync: sin hub configurado — nada que empujar",! Q
 W "sync: TNODO + CRONICA -> hub",!
 D ^%DS("TNODO","U")
 I $D(^CRONICA)>1 D ^%DS("CRONICA","U")
 W "sync hecho",!
 Q
