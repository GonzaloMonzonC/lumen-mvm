%LATIDO ; mira el foro del nodo y guarda lo que haya nuevo
 ; Lo llama el cron del nodo (^CRON). Guarda la respuesta en ^FORO("buzon") y
 ; avanza ^FORO("cursor") al ultimo id visto, para no releer lo mismo.
 ;
 ; La URL NO va escrita aqui: un dominio de produccion metido en una rutina
 ; generica se copia a la documentacion y al manual del MVM, y acaba publicado.
 ; Se lee de ^CONFIG("foro_url"). Sin ella, el latido no hace nada y lo deja
 ; dicho en ^FORO("buzon") en vez de fallar en silencio.
 ;
 ; OJO: http:get devuelve el cuerpo ESCAPADO (\"seq\":5). Hay que quitar las
 ; barras antes de buscar nada, o el cursor nunca avanza y se relee todo.
 N C,R,S,U
 S C=+$G(^FORO("cursor"))
 S U=$G(^CONFIG("foro_url"),"")
 I U="" S ^FORO("latido_ts")=$H,^FORO("buzon")="sin foro_url en ^CONFIG" Q
 S R=$DEVICE("http:get",U_"/foro.json?desde="_C)
 S R=$TR(R,$C(92),"")
 S ^FORO("buzon")=$E(R,1,3000)
 S S=+$P($P(R,"""seq"":",2),",",1)
 I S>C S ^FORO("cursor")=S
 S ^FORO("latido_ts")=$H
 Q
