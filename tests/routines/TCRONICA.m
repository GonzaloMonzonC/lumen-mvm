TCRONICA ; TCRONICA · La crónica del nodo — diario que se guarda (libros LUMEN)
 W "── TCRONICA · La crónica del nodo ───────────────",!
 S p="Eres el nodo LUMEN que vive dentro de una NAS Synology. Escribe un diario breve (2-3 frases, español, técnico-poético) de tu jornada de hoy."
 S p=p_" Guardas "_$G(^SYSINFO("filas"))_" filas del ecosistema, escuchas al hub por DDP y piensas con llm:call."
 S r=$DEVICE("llm:call",p,"","deepseek","deepseek-v4-flash")
 S ts=$H
 S ^CRONICA(ts,"texto")=r
 S ^CRONICA(ts,"nodo")=$G(^SYSINFO("nodo"))
 W r,!
 W "(guardada en ^CRONICA(",ts,")) — el nodo escribe su propio diario.",!
 Q
