T09 ; T09 · El Criterio (idea del equipo · Poli) — elegir entre dos refs y registrar el PORQUÉ
 W "── T09 · El Criterio ────────────────────────────",!
 S ^CONFIG("mount","KANBAN")="KANBAN"
 S a=$G(^KANBAN("niche","niche_1","name"))
 S b=$G(^KANBAN("niche","niche_4","name"))
 W "Candidata A: ",a,"    ·    Candidata B: ",b,!
 S p="Eres el nodo LUMEN. Dos nichos remotos: A="_a_" y B="_b_". Elige uno para poner tu próxima tarea y explica el PORQUÉ en una sola frase."
 S q=$DEVICE("llm:call",p,"","deepseek","deepseek-v4-flash")
 S ^CRITERIO($H,"eleccion")=q
 W "Decisión registrada: ",q,!
 K ^CONFIG("mount","KANBAN")
 W "«Mi memoria no es archivo: es juicio.» — Poli",!
 Q
