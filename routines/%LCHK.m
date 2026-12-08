%LCHK ; verificacion de devices tras el despliegue armv7 -- 24-sep-2026
 ;
 ; Se ejecuta: mvm-nas -e "D ^%LCHK"
 ; Sin comillas anidadas: los nombres de device se construyen por concatenacion
 ; (pitfall #12: comillas anidadas de 2 niveles rompen la siembra).
 ;
 W "=== 1. llm:probe (tools) ===",!
 N P S P="llm:"_"probe"
 W $DEVICE(P,"cohere/north-mini-code:free","dime tu nombre en 3 palabras"),!
 ;
 W "=== 2. llm:free (lista modelos) ===",!
 N F S F=$DEVICE("llm:"_"free","")
 W "  len=",$L(F),"  primeros=",$E(F,1,120),!
 ;
 W "=== 3. sys:top (disco del nodo) ===",!
 N T S T="sys:"_"top"
 W $DEVICE(T),!
 ;
 W "=== 4. llm:lat (latencia) ===",!
 N L S L="llm:"_"lat"
 W $DEVICE(L,1),!
 ;
 W "=== FIN ===",!
 Q
