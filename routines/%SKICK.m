%SKICK ; lanzador de demos de %SELF — Uso: S ^SK("demo")=1|2|3  D ^%SKICK
 ; 1) 5 primos (literal)  2) amplía a 10  3) calcula con bucle FOR
 S N=+$G(^SK("demo")) I N<1 S N=1
 I N=1 D OBJ1^%SKICK
 I N=2 D OBJ2^%SKICK
 I N=3 D OBJ3^%SKICK
 ; Reset SOLO la primera vez (nonce): el replay de slices re-ejecuta esta
 ; linea tras cada yield; sin la guarda, el K borraba el progreso a mitad de run.
 I $G(^SK("_last"))'=N S ^SK("_last")=N K ^SELF("it"),^SELF("estado"),^SELF("err"),^SELF("_gm"),^SELF("modelo"),^SELF("proveedor")
 D ^%SELF
 Q
OBJ1 S ^SELF("objetivo")="Escribe la rutina que fije en ^TST(1)..^TST(5) los 5 primeros numeros primos (2,3,5,7,11)"
 S ^SELF("n")=5 S ^SELF("exp",1)=2 S ^SELF("exp",2)=3 S ^SELF("exp",3)=5 S ^SELF("exp",4)=7 S ^SELF("exp",5)=11
 Q
OBJ2 S ^SELF("objetivo")="AMPLIA la rutina para fijar en ^TST(1)..^TST(10) los 10 primeros numeros primos (2,3,5,7,11,13,17,19,23,29)"
 S ^SELF("n")=10 S ^SELF("exp",1)=2 S ^SELF("exp",2)=3 S ^SELF("exp",3)=5 S ^SELF("exp",4)=7 S ^SELF("exp",5)=11 S ^SELF("exp",6)=13 S ^SELF("exp",7)=17 S ^SELF("exp",8)=19 S ^SELF("exp",9)=23 S ^SELF("exp",10)=29
 Q
OBJ3 S ^SELF("objetivo")="REESCRIBE la rutina para CALCULAR los 10 primeros numeros primos con un bucle FOR (nada de valores literales) y volcarlos en ^TST(1)..^TST(10)"
 S ^SELF("n")=10 S ^SELF("exp",1)=2 S ^SELF("exp",2)=3 S ^SELF("exp",3)=5 S ^SELF("exp",4)=7 S ^SELF("exp",5)=11 S ^SELF("exp",6)=13 S ^SELF("exp",7)=17 S ^SELF("exp",8)=19 S ^SELF("exp",9)=23 S ^SELF("exp",10)=29
 Q
