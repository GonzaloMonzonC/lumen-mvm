%HB ; %HB · Latido del nodo (F4) — sella el heartbeat y lo empuja al hub
 TS
 S ^TNODO("corazon","latido")=$H
 S ^TNODO("corazon","origen")=$G(^SYSINFO("nodo"))
 S ^TNODO("corazon","version")=$G(^SYSINFO("version"))
 TC
 I $G(^CONFIG("ddp_peer"))="" W "latido ",$G(^TNODO("corazon","latido"))," (sin hub — solo local)",! Q
 D ^%DS("TNODO","U")
 W "latido ",$G(^TNODO("corazon","latido"))," -> hub",!
 Q
