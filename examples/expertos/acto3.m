ACTO3 ; Thot delega en Seshat con EJECUCION REMOTA FIRMADA (mcp:run)
 ; 1) dejar la pregunta en la PDB del par
 S J="{""ns"":""MCPIN"",""subs"":[""q""],""value"":""Que pasa cuando LMDB se queda sin mapa""}"
 W "1 pdb_set  : ",$E($DEVICE("mcp:call","seshat","pdb_set",J),1,110),!
 ; 2) que Seshat ejecute SU rutina MCPRAG (firma ed25519 + ^FLOTA + anti-replay)
 W "2 mcp:run  : ",$E($DEVICE("mcp:run","seshat","MCPRAG"),1,300),!
 ; 3) leer la respuesta que Seshat produjo con SU corpus
 S J3="{""ns"":""MCPOUT"",""subs"":[""a""]}"
 S R=$DEVICE("mcp:call","seshat","pdb_get",J3)
 W "3 pdb_get  : ",$E($P($P(R,"""value"":""",2),"""",1),1,420),!
 Q
