SALUDO W "Hola desde ",$G(^SYS("NODO"))," · M-Light ",$G(^SYS("VER")),! Q
HB S ^SYS("HB")=$G(^SYS("HB"))+1 W "heartbeat #",^SYS("HB"),! Q
RESUMEN D SALUDO^NAS W "POLI: ",$G(^POLI("FRASE")),! S k="",c=0 F  S k=$O(^KANBAN("niche_nas","task",k)) Q:k=""  S c=c+1 W " - ",k,": ",$G(^KANBAN("niche_nas","task",k,"titulo"))," [",$G(^KANBAN("niche_nas","task",k,"estado")),"]",!
 W "tareas: ",c,!
