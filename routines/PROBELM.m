PROBELM ; Sonda: cadena free y claves (sin comillas ni $ en la linea de comandos)
 N k
 W "nodo=",$G(^CONFIG("nodo_id"))," or_len=",$L($G(^CONFIG("llm_key_openrouter"))),!
 S k=""
 F  S k=$O(^LLMFREE(k)) Q:k=""  W "free ",k," = ",^LLMFREE(k),!
 W "evo_provider=[",$G(^CONFIG("evo_provider")),"] evo_model=[",$G(^CONFIG("evo_model")),"]",!
 W "objetivo=[",$G(^EVO("objetivo")),"]",!
 S k=$O(^EVO("prop",""))
 W "prop_id=[",k,"] estado=[",$G(^EVO("prop",k,"estado")),"] lineas=[",$L($G(^EVO("prop",k,"fuente")),$C(10)),"]",!
 Q
