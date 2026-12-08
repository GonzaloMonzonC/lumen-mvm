%AV(SLUG,MSG) ; %AV · Voz prestada — D ^%AV("porto","mensaje"): habla con un agente del ecosistema via hub
 I $G(SLUG)="" D USO^%AV Q
 I $G(MSG)="" D USO^%AV Q
 S lu=$G(^AGENTES("routing",SLUG))
 I lu="local" W "nota: '",SLUG,"' vive en ESTE nodo — hablale en el chat (/ag ",SLUG,")",!
 I lu="nodo" W "nota: '",SLUG,"' vive en ESTE nodo — hablale en el chat (/ag ",SLUG,")",!
 W "voz prestada -> ",SLUG," (via hub DDP)...",!
 W $DEVICE("ddp:agent",SLUG,MSG,"mvm-nas"),!
 Q
USO
 W "uso: D ^%AV(""slug"",""mensaje"") — el nodo habla con un agente del ecosistema (voz prestada)",!
 W "agentes: D ^%AG · refresca registro: D ^%AG(""R"") · ej: D ^%AV(""porto"",""hola desde el nodo"")",!
 Q
