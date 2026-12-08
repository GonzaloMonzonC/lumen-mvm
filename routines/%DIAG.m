%DIAG ; diagnóstico de %SELF — D ^%DIAG (sin comillas rotas: todo aquí dentro)
 W "it=",$G(^SELF("it"))," est=",$G(^SELF("estado")),!
 W "err=[",$G(^SELF("err")),"]",!
 W "modelo=[",$G(^SELF("modelo")),"] prov=[",$G(^SELF("proveedor")),"]",!
 W "objetivo=",$E($G(^SELF("objetivo")),1,90),!
 ; —— la prueba clave: qué devuelve deepseek-flash AHORA MISMO en este nodo
 S pr="Escribe en M una rutina que ponga los 10 primeros primos en ^TST(1..10) con un bucle FOR. Primera linea exactamente: %AUTO ; primos. SOLO el codigo, sin analisis ni borradores."
 S r=$DEVICE("llm:call",pr,"","deepseek","deepseek-flash")
 W "llm.len=",$L(r),! W "llm=[",$E(r,1,220),"]",!
 Q
