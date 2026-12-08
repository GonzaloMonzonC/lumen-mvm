MCPHOLA ; Rutina expuesta por MCP (lista blanca MCP*): se ejecuta EN el nodo que la recibe
 ; La llama otro nodo con $DEVICE("mcp:run", "neferu", "MCPHOLA")
 ; Deja constancia en su propia PDB de quién la ejecutó y cuándo.
 N ahora,nodo
 S ahora=$H
 S nodo=$G(^CONFIG("nodo_id"),"?")
 S ^MCPDEMO("run",nodo,ahora)="ejecutada por MCP"
 W "hola desde ",nodo," · ",ahora,!
 Q
