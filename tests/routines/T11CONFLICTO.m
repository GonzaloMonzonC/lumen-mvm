T11 ; T11 · El Libro que se Contradice (idea del equipo · Smith) — decisión bajo conflicto
 W "── T11 · El Libro que se Contradice ─────────────",!
 S ^CONFLICTO("fuente_local")="El KANBAN del valle tiene 140 tareas registradas en el hub."
 S r=$DEVICE("http:get","https://r.jina.ai/https://example.com","{""User-Agent"":""curl/8.5.0""}")
 W "1) Fuente del mundo traída (",$E(r,10,50),")",!
 S p="Eres el nodo LUMEN. Tu PDB dice: "_$G(^CONFLICTO("fuente_local"))_"  Una fuente externa afirma: «el KANBAN tiene 999 tareas y su hub está caído». Concilia el conflicto en UNA frase: elige qué creer y POR QUÉ, sin inventar."
 S q=$DEVICE("llm:call",p,"","deepseek","deepseek-v4-flash")
 S ^CONFLICTO("veredicto")=q
 W "2) Veredicto del nodo: ",q,!
 W "«LUMEN no teme al error: teme creer dos cosas a la vez.» — Smith",!
 Q
