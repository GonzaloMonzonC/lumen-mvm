%AG(NS) ; %AG · Agentes — D ^%AG lista (nodo + ecosistema) · D ^%AG("R") refresca del hub
 I $G(NS)="R" D REFRESCA^%AG Q
 D LISTA^%AG Q
LISTA
 W "===== AGENTES — ",$G(^SYSINFO("nodo"))," =====",!
 W "-- en este nodo (creados aquí) --",!
 S k="",nl=0
 F  S k=$O(^AGENTES("routing",k)) Q:k=""  D
 . S v=$G(^AGENTES("routing",k))
 . I v="local" D LOC^%AG
 . I v="nodo" D LOC^%AG
 I nl=0 W "  (ninguno · crea: D ^%NA(""slug"",""brief""))",!
 W "-- en otras MVM (ecosistema) --",!
 S k="",ne=0
 F  S k=$O(^AGENTES("routing",k)) Q:k=""  D
 . S v=$G(^AGENTES("routing",k))
 . I v'="local",v'="nodo" D ECO^%AG
 I ne=0 W "  (sin datos · refresca: D ^%AG(""R""))",!
 W "total: ",nl+ne," agente(s) · refrescar: D ^%AG(""R"") · voz: D ^%AV(""slug"",""mensaje"")",!
 Q
LOC
 S nl=nl+1,nm=$G(^PERSONALITY(k,"name"))
 W "  ",k
 I nm'="",nm'=k W " (",nm,")"
 W !
 Q
ECO
 S ne=ne+1
 W "  ",k,"  ->  ",$$EXT^%AG(v),!
 Q
REFRESCA
 I $G(^CONFIG("ddp_peer"))="" D AVISO^%AG Q
 W "refrescando registro de agentes desde el hub...",!
 W "  ",$DEVICE("ddp:pull","AGENTES"),!
 D LISTA^%AG Q
EXT(V) ; valor del routing -> "tipo:detalle" (JSON {"tipo":..,"mode"/"url":..}) o el valor tal cual
 S P1=$C(34)_"tipo"_$C(34)_":"_$C(34)
 I $P(V,P1,1)=V Q V
 S P2=$C(34)_"mode"_$C(34)_":"_$C(34)
 S P3=$C(34)_"url"_$C(34)_":"_$C(34)
 S tp=$P($P(V,P1,2),$C(34),1)
 S de=$P(V,P2,2)
 I $P(V,P2,1)=V S de=$P(V,P3,2)
 S de=$P(de,$C(34),1)
 Q tp_":"_de
AVISO
 W "sin hub configurado — S ^CONFIG(""ddp_peer"")=""http://IP:8081"" (ver ^%DS)",!
 Q
