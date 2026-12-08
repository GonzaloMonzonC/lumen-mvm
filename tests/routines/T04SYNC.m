T04 ; T04 · Los mensajeros — el latido va al hub (DDP push)
 W "── T04 · Los mensajeros ─────────────────────────",!
 S ^TNODO("corazon","latido")=$H
 S ^TNODO("corazon","origen")=$G(^SYSINFO("nodo"))
 W "Latido local: ",$G(^TNODO("corazon","latido")),!
 W "Health del hub: ",$DEVICE("ddp:health"),!
 D ^%DS("TNODO","U")
 W "«Lo que el nodo late, el hub lo sabrá.»,",!
 Q
