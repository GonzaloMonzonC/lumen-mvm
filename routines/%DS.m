%DS(NS,MODO) ; %DS — DDP sync con el hub. Uso: D ^%DS · D ^%DS("NS") pull · D ^%DS("NS","U") push
 I $G(NS)="" D EST^%DS Q
 I $G(MODO)="U" D PUSH^%DS(NS) Q
 D PULL^%DS(NS) Q
PUSH(NS)
 W "push ^",NS," -> hub...",!
 W $DEVICE("ddp:push",NS),!
 Q
PULL(NS)
 W "pull ^",NS," <- hub...",!
 W $DEVICE("ddp:pull",NS),!
 Q
EST
 W "== DDP — hub configurado ==",!
 W "peer:  ",$G(^CONFIG("ddp_peer")),!
 W "hmac:  "
 I $G(^CONFIG("ddp_hmac_key"))="" W "(sin clave)",!
 I $G(^CONFIG("ddp_hmac_key"))'="" W "(clave configurada)",!
 W "health: ",$DEVICE("ddp:health"),!
 W "uso:   D ^%DS(""KANBAN"") pull · D ^%DS(""NS"",""U"") push",!
 I $G(^CONFIG("ddp_peer"))="" W "config: S ^CONFIG(""ddp_peer"")=""http://IP:8081"" · S ^CONFIG(""ddp_hmac_key"")=""...""",!
 Q
