%NA(SLUG,BRIEF) ; %NA · Nuevo agente nativo del nodo. D ^%NA("slug","brief") crea · D ^%NA("slug") ficha
 I $G(SLUG)="" D USO^%NA Q
 I $G(BRIEF)="" D FICHA^%NA(SLUG) Q
 ; ¿ya existe en el ecosistema? (no pisar agentes de otras MVM)
 S ex=$G(^AGENTES("routing",SLUG))
 I ex'="",ex'="local",ex'="nodo" D AVISO^%NA Q
 ; identidad via router gratis (%MR)
 W "creando agente '",SLUG,"' — identidad via %MR (gratis)...",!
 S SYS="Eres un disenador de agentes M-native del ecosistema Cadences Lab. Recibes un brief y devuelves SOLO la identidad del agente: un texto en espanol de 500-900 caracteres, en segunda persona (empieza 'Eres X, ...'), con proposito, estilo de comunicacion, criterio y limites. Sin titulos ni markdown."
 S PR="Brief del agente '"_SLUG_"': "_BRIEF_"  Devuelve solo la identidad."
 D ^%MR(PR,SYS)
 S ID=$G(^ROUTER("ultima","texto"))
 I ID="" W "sin respuesta del LLM — agente NO creado",! Q
 I $E(ID,1,9)="LLM_ERROR" W "error LLM: ",$E(ID,1,140)," — agente NO creado",! Q
 I $E(ID,1,4)="HTTP" W "sin conexion LLM: ",$E(ID,1,140)," — agente NO creado",! Q
 ; registrar (convencion ecosistema: ^PERSONALITY + routing)
 S ^PERSONALITY(SLUG,"name")=SLUG
 S ^PERSONALITY(SLUG,"identity")=ID
 S ^PERSONALITY(SLUG,"brief")=BRIEF
 S ^PERSONALITY(SLUG,"is_active")=1
 S ^PERSONALITY(SLUG,"creado")=$H
 S ^PERSONALITY(SLUG,"creado_por")="mvm-nas"
 S ^PERSONALITY(SLUG,"via")=$G(^ROUTER("ultima","via"))
 S ^AGENTES("routing",SLUG)="nodo"
 W "agente '",SLUG,"' creado · ",$L(ID)," chars · via ",$G(^ROUTER("ultima","via")),!
 W "hablarle: /ag ",SLUG," (chat) · ficha: D ^%NA(", $C(34), SLUG, $C(34), ")",!
 Q
FICHA(SLUG)
 S ID=$G(^PERSONALITY(SLUG,"identity"))
 I ID="" W "no hay agente '",SLUG,"' en este nodo — crea: D ^%NA(", $C(34), SLUG, $C(34), ",""brief"")",! Q
 W "===== AGENTE ",SLUG," =====",!
 W "nombre:  ",$G(^PERSONALITY(SLUG,"name")),!
 W "creado:  ",$G(^PERSONALITY(SLUG,"creado"))," · por ",$G(^PERSONALITY(SLUG,"creado_por")),!
 W "via LLM: ",$G(^PERSONALITY(SLUG,"via")),!
 W "brief:   ",$G(^PERSONALITY(SLUG,"brief")),!
 W "identidad (extracto):",!
 W "  ",$E(ID,1,300),!
 I $L(ID)>300 W "  ... (",$L(ID)," chars)",!
 W "routing: ",$G(^AGENTES("routing",SLUG))," · hablar: /ag ",SLUG,!
 Q
AVISO
 W "ya existe '",SLUG,"' en el ecosistema (",$$EXT^%AG(ex),") — elige otro slug",!
 Q
USO
 W "uso: D ^%NA(""slug"",""brief"") — crea un agente nativo del nodo (identidad via %MR gratis)",!
 W "     D ^%NA(""slug"") — ficha · queda en ^PERSONALITY + ^AGENTES(routing)=nodo",!
 Q
