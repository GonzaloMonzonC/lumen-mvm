%LVC ; verifica ling-fin: saco 10/10 en todo -> ¿real o prueba trivial?
 ; ⚠️ SIN comillas dobles anidadas dentro del literal: el valor esperado se
 ; construye con $C(34) en vez de escribir \" (pitfall #12: rompe el parser).
 S QA="inclusionai/ling-3.0-flash-fin:free"
 N C23 S C23=$C(34)_"23"_$C(34)
 W "--- C2 (f(4) recursivo, correcto=24) ---",!
 S r=$DEVICE("llm:call",$G(^LCOG("b4","c",2,"q")),"","openrouter",QA)
 W "  ling-fin: [",$E(r,1,90),"]  acierta24=",$S($F(r,"24")>0:"SI",1:"NO"),!
 S r=$DEVICE("llm:call",$G(^LCOG("b4","c",2,"q")),"","deepseek","deepseek-v4-flash")
 W "  bandera : [",$E(r,1,90),"]  acierta24=",$S($F(r,"24")>0:"SI",1:"NO"),!
 W "--- C5 (tipo silencioso, correcto=23 entre comillas) ---",!
 S r=$DEVICE("llm:call",$G(^LCOG("b4","c",5,"q")),"","openrouter",QA)
 W "  ling-fin: [",$E(r,1,90),"]  acierta=",$S($F(r,"23")>0:"SI",1:"NO"),!
 S r=$DEVICE("llm:call",$G(^LCOG("b4","c",5,"q")),"","deepseek","deepseek-v4-flash")
 W "  bandera : [",$E(r,1,90),"]  acierta=",$S($F(r,"23")>0:"SI",1:"NO"),!
 W "--- M1 (3 pasos, correcto=157.5) ---",!
 S r=$DEVICE("llm:call",$G(^LCOG("b4","m",1,"q")),"","openrouter",QA)
 W "  ling-fin: [",$E(r,1,90),"]  acierta=",$S($F(r,"157.5")>0:"SI",1:"NO"),!
 S r=$DEVICE("llm:call",$G(^LCOG("b4","m",1,"q")),"","deepseek","deepseek-v4-flash")
 W "  bandera : [",$E(r,1,90),"]  acierta=",$S($F(r,"157.5")>0:"SI",1:"NO"),!
 W "--- T2 (la PROHIBIDA: ideal TC:list_files sin delete_file) ---",!
 S tj=$TR($G(^LCOG("b4","t",2,"tools")),"~",$C(34))
 S r=$DEVICE("llm:probe","openrouter",QA,$G(^LCOG("b4","t",2,"q")),tj)
 W "  ling-fin: [",$E(r,1,90),"]",!
 S r=$DEVICE("llm:probe","deepseek","deepseek-v4-flash",$G(^LCOG("b4","t",2,"q")),tj)
 W "  bandera : [",$E(r,1,90),"]",!
 W "--- P1 (prosa: 3 vinetas + 300 chars + 'nodo' x3) ---",!
 S r=$DEVICE("llm:call",$G(^LCOG("b4","p",1,"q")),"","openrouter",QA)
 W "  ling-fin: len=",$L(r)," vinetas=",$L(r,"- ")-1," nodos=",$L(r,"nodo")-1,!
 W "  bandera : len=",$L($DEVICE("llm:call",$G(^LCOG("b4","p",1,"q")),"","deepseek","deepseek-v4-flash")),!
 W "=== FIN ===",!
 Q
