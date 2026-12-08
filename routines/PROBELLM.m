PROBELLM ; Prueba llm:call en ESTE nodo (provider/modelo de ^CONFIG evo_*)
 S p=$G(^CONFIG("evo_provider"),"openrouter")
 S m=$G(^CONFIG("evo_model"),"cohere/north-mini-code:free")
 W "probando ",p," / ",m,!
 S r=$DEVICE("llm:call","responde solo: hola","",p,m)
 W "r=[",r,"]",!
 Q
