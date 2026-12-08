COLAB1 ; Colaboracion C: cada nodo aporta SU modelo. L13 recoge; neferu sintetiza.
 ;
 ; 1) ASUS responde (modelo free distinto)
 ; 2) NEFERU responde (free+ds)
 ; 3) NEFERU sintetiza las dos respuestas (otra vez SU modelo, otro rol)
 ; Resultado en ^COLAB. No se ejecuta nada.
 ;
 ; SIN `N`: los devices ceden y el MVM reanuda; las locales NEW se pierden.
 S preg="En una sola frase: que ventaja real tiene usar entropia cuantica para repartir trabajos entre nodos?"
 S ^COLAB("pregunta")=preg
 ;
 S resp=$DEVICE("mcp:call","asus","llm_chat","{""prompt"":"""_preg_"""}") 
 S ^COLAB("asus","respuesta")=resp
 W "asus   -> ",resp,!
 ;
 S resu=$DEVICE("mcp:call","neferu","llm_chat","{""prompt"":"""_preg_"""}") 
 S ^COLAB("neferu","respuesta")=resu
 W "neferu -> ",resu,!
 ;
 S sint="Sintetiza en dos frases estas dos respuestas a la pregunta: "_preg_" RESPUESTA A: "_resp_" RESPUESTA B: "_resu
 S fin=$DEVICE("mcp:call","neferu","llm_chat","{""prompt"":"""_sint_"""}") 
 S ^COLAB("sintesis")=fin
 W "sintesis -> ",fin,!
 W "guardado en ^COLAB",!
 Q
