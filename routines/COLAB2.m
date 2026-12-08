COLAB2 ; Enjambre de 4: L13 plantea, los tres nodos responden con SU modelo
 ;
 ; Problema real: reparto de la auditoria RSA (primos compartidos) de 1M de
 ; claves entre 4 nodos, con verificacion y tolerancia a fallos.
 ;
 ; SIN `N`: los devices ceden y el MVM reanuda.
 S preg="Problema: auditar 1.000.000 de claves RSA publicas buscando primos compartidos entre 4 nodos (uno ARM lento, uno sin GPU, dos portatiles), con resultado verificable y tolerancia a un nodo caido. Responde en 3 lineas maximo, solo el diseno: 1) como repartes el trabajo, 2) como verificas, 3) que haces si un nodo falla."
 ;
 S ^SYS("MCP","nodo-c","url")="http://10.0.0.21:8143/mcp"
 S ^SYS("MCP","nodo-c","headers")=""
 ;
 S ^COLAB2("pregunta")=preg
 ;
 S r1=$DEVICE("mcp:call","asus","llm_chat","{""prompt"":"""_preg_"""}") 
 S ^COLAB2("asus")=r1
 W "== ASUS ==",!
 S r2=$DEVICE("mcp:call","nodo-c","llm_chat","{""prompt"":"""_preg_"""}") 
 S ^COLAB2("nodo-c")=r2
 W "== SURFACE6 ==",!
 S r3=$DEVICE("mcp:call","neferu","llm_chat","{""prompt"":"""_preg_"""}") 
 S ^COLAB2("neferu")=r3
 W "== NEFERU ==",!
 W "guardado en ^COLAB2",!
 Q
