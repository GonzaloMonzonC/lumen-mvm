%LLT ; test device llm aislado — D ^%LLT
 S r=$DEVICE("llm:call","Responde exactamente: OK","","deepseek","deepseek-flash")
 W "LLT len=",$L(r)," val=[",r,"]",!
 S r2=$DEVICE("llm:call","Di en una frase que es un mensajero","","deepseek","deepseek-flash")
 W "LLT2 len=",$L(r2)," val=[",$E(r2,1,80),"]",!
 Q
