%LATIDO ; mira el foro publico y guarda lo que haya nuevo
 ; Lo llama el cron del nodo (^CRON). Guarda la respuesta en ^FORO("buzon") y
 ; avanza ^FORO("cursor") al ultimo id visto, para no releer lo mismo.
 ;
 ; OJO: http:get devuelve el cuerpo ESCAPADO (\"seq\":5). Hay que quitar las
 ; barras antes de buscar nada, o el cursor nunca avanza y se relee todo.
 N C,R,S
 S C=+$G(^FORO("cursor"))
 S R=$DEVICE("http:get","https://neferu-llm.cadences.app/foro.json?desde="_C)
 S R=$TR(R,$C(92),"")
 S ^FORO("buzon")=$E(R,1,3000)
 S S=+$P($P(R,"""seq"":",2),",",1)
 I S>C S ^FORO("cursor")=S
 S ^FORO("latido_ts")=$H
 Q
