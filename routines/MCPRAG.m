MCPRAG ; responde con el RAG LOCAL del nodo la pregunta que deje un par
 ; Protocolo (3 pasos, solo con herramientas MCP existentes):
 ;   1) el par escribe la pregunta:  pdb_set  ns=MCPIN subs=[q]
 ;   2) el par ejecuta:              mcp_run  "MCPRAG"
 ;   3) el par lee la respuesta:     pdb_get  ns=MCPOUT subs=[a]
 ; La respuesta la produce el %RAG de ESTE nodo, con SU corpus y SUS citas.
 N Q
 S Q=$G(^MCPIN("q"))
 I Q="" S ^MCPOUT("a")="sin pregunta en ^MCPIN(q)" Q
 D ^%RAG(Q)
 S ^MCPOUT("a")=$G(^ROUTER("ultima","texto"),"(sin respuesta)")
 Q
