PROBEMCP ; Sonda del estado MCP (sin comillas ni $ que el shell pueda expandir)
 W "nodo=",$G(^CONFIG("nodo_id"),"?"),!
 W "D_MCPSEQ=",$D(^MCPSEQ),!,"O_MCPSEQ=",$O(^MCPSEQ("")),!
 W "D_DEMO=",$D(^MCPDEMO),!,"O_DEMO=",$O(^MCPDEMO("")),!
 W "O_RUN=",$O(^MCPDEMO("run","")),!
 W "O_PRUEBA=",$O(^MCPDEMO("prueba_herramientas")),!
 Q
