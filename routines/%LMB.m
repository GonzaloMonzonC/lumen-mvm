%LMB ; diagnostico del fallo M1 (math) — 24-sep-2026
 ; Pregunta lo mismo que ^LCOG("b4","m",1,"q") y ENSENA la respuesta cruda,
 ; para ver si el modelo falla el calculo o solo el formato.
 S r=$DEVICE("llm:call",$G(^LCOG("b4","m",1,"q")),"","deepseek","deepseek-v4-flash")
 W "=== prompt ===",!
 W $G(^LCOG("b4","m",1,"q")),!
 W "=== respuesta cruda (len=",$L(r),") ===",!
 W "[",r,"]",!
 W "=== el scorer busca '157.5' -> ",$S($F(r,"157.5")>0:"LO TIENE",1:"NO LO TIENE"),!
 W "=== busca '157,5' -> ",$S($F(r,"157,5")>0:"LO TIENE",1:"NO LO TIENE"),!
 Q
