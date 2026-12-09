MCPRAG ; devuelve la EVIDENCIA del RAG local (trozos con [id]) al par que pregunte
 ; Protocolo: el par deja la pregunta en ^MCPIN("q") y lee ^MCPOUT("a").
 ; NO llama al LLM a proposito: %RAG cede el turno en la llamada al modelo, asi que
 ; una rutina remota devolveria antes de tener la respuesta (medido 9-dic-2026:
 ; mcp:run respondia [Yielded] y ^MCPOUT quedaba en «(sin respuesta)»).
 ; Devolver los trozos es mas rapido, determinista y deja que responda el nodo que
 ; pregunto, citando el [id] de este.
 S Q=""
 S Q=$G(^MCPIN("q"))
 I Q="" S ^MCPOUT("a")="sin pregunta en ^MCPIN(q)" Q
 S MS=$G(^CONFIG("rag_min_score"),0.70)
 S ^MCPOUT("a")=$DEVICE("rag:query",Q,"RAG",4,"",MS)
 Q
