%SH(DEST,CMD) ; %SH — manos SSH del nodo (device ssh:exec). Uso: D ^%SH · D ^%SH("host","cmd")
 I $G(DEST)="" D EST^%SH Q
 I $G(CMD)="" W "uso: D ^%SH(""user@host"",""comando"")",! Q
 W $DEVICE("ssh:exec",DEST,CMD),!
 Q
TOP ; demo rapida: uptime en localhost
 W $DEVICE("ssh:exec","localhost","uptime"),!
 Q
EST
 W "== SSH — manos del nodo ==",!
 W "allowlist: ",$G(^CONFIG("ssh_allow")),!
 W "auto:      localhost (siempre permitido)",!
 W "uso:       D ^%SH(""nasdedavid@10.0.0.14"",""uptime"")",!
 W "config:    S ^CONFIG(""ssh_allow"")=""user@host1,user@host2""",!
 W "fase 2:    telnet (legacy LAN) — pendiente",!
 Q
