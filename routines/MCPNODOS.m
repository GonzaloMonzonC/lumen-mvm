MCPNODOS ; Recorre la tabla de pares de OTRO nodo usando las primitivas MCP
 ;
 ; Demuestra que un nodo puede consultar la PDB del par con las mismas
 ; primitivas que en local: $O (pdb_order), $D (pdb_data) y get.
 ;
 N par
 S par=$G(^MCPDEMO("conf","par"),"neferu")
 W "nodo remoto: ",par,!
 ;
 ; ¿Qué pares ve él?  (pdb_order sobre ^NODOS(""))
 W "order ^NODOS: ",$DEVICE("mcp:call",par,"pdb_order","{""ns"":""NODOS"",""subs"":[]}"),!
 ;
 ; ¿Tiene hijos o valor?  (pdb_data, como $D)
 W "data  ^NODOS(par): ",$DEVICE("mcp:call",par,"pdb_data","{""ns"":""NODOS"",""subs"":[""asus""]}"),!
 ;
 ; Un campo concreto
 W "get   cap_txt: ",$DEVICE("mcp:call",par,"pdb_get","{""ns"":""NODOS"",""subs"":[""asus"",""cap_txt""]}"),!
 ;
 ; Y que no puede escribir en NODOS (namespace del sistema)
 W "veto  NODOS: ",$DEVICE("mcp:call",par,"pdb_set","{""ns"":""NODOS"",""subs"":[""asus"",""ip""],""value"":""1.2.3.4""}"),!
 Q
