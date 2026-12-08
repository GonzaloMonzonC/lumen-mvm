MCPENTRENODOS ; MCP entre nodos: una rutina M usa la PDB de OTRO nodo
 ;
 ; Escenario: este nodo escribe en SU PDB y, por MCP, ordena al par que
 ; escriba en la suya y se lo devuelva.
 ;
 ; Configuración (opcional, con estos valores por defecto):
 ;   ^MCPDEMO("conf","par")  = nodo remoto            [neferu]
 ;   ^MCPDEMO("conf","url")  = endpoint /mcp del par  [http://10.0.0.14:8140/mcp]
 ;
 ; Uso:
 ;   D ^MCPENTRENODOS                     → contra el par por defecto (neferu)
 ;   S ^MCPDEMO("conf","par")="asus",^MCPDEMO("conf","url")="http://10.0.0.20:8142/mcp" D ^MCPENTRENODOS
 ;
 ; Requisitos: el nodo remoto expone POST /mcp (mvm-nas desde 7-dic-2026).
 ; Si el remoto exige token: S ^SYS("MCP",par,"headers")="{""Authorization"":""Bearer …""}"
 ;
 N ahora,par,url
 S par=$G(^MCPDEMO("conf","par"),"neferu")
 S url=$G(^MCPDEMO("conf","url"),"http://10.0.0.14:8140/mcp")
 S ahora=$H
 ;
 ; ── 1) Trabajo LOCAL: queda apuntado en mi propia base ────────────────────
 S ^MCPDEMO(ahora,"quien")="yo"
 S ^MCPDEMO(ahora,"cuando")=ahora
 S ^MCPDEMO(ahora,"nota")="registro local antes de llamar al par"
 W "local  : ^MCPDEMO(",ahora,",quien) = ",^MCPDEMO(ahora,"quien"),!
 ;
 ; ── 2) Registrar el par como servidor MCP (idempotente) ───────────────────
 S ^SYS("MCP",par,"url")=url
 S ^SYS("MCP",par,"type")="http"
 W "lista  : ",$DEVICE("mcp:list"),!
 ;
 ; ── 3) Handshake y catálogo del par ───────────────────────────────────────
 W "ping   : ",$DEVICE("mcp:ping",par),!
 W "tools  : ",$DEVICE("mcp:tools",par),!
 ;
 ; ── 4) Escritura REMOTA: que el par apunte en SU PDB ──────────────────────
 W "set    : ",$DEVICE("mcp:call",par,"pdb_set","{""ns"":""MCPDEMO"",""subs"":[""desde_par"",""nota""],""value"":""hola desde el otro nodo""}"),!
 ;
 ; ── 5) Lectura de vuelta: confirmar que quedó en la base del par ─────────
 W "get    : ",$DEVICE("mcp:call",par,"pdb_get","{""ns"":""MCPDEMO"",""subs"":[""desde_par"",""nota""]}"),!
 ;
 ; ── 6) Guardarraíl: escribir CONFIG por MCP debe fallar ──────────────────
 W "guard  : ",$DEVICE("mcp:call",par,"pdb_set","{""ns"":""CONFIG"",""subs"":[""nodo_id""],""value"":""secuestrado""}"),!
 Q
