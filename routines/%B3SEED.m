%B3SEED ; siembra la bateria v3 (24-sep-2026) — v2: prompts SIN $C(10)
 ; FIX 24-sep: los prompts multilinea usaban "texto"+$C(10)+"mas" y al pasar por X
 ; (execute) la concatenacion se perdia -> la clave quedaba en "0" y los modelos
 ; recibian "0" como prompt. Medido: C1/C2/C5 (los 3 multilinea) fallaban en TODOS
 ; los modelos; C3/C4 (una linea) y T/P/M/J (una linea) iban perfectos.
 ; Solucion: separador TEXTUAL (" || ") en vez de salto de linea. No hace falta un
 ; \n real: el modelo entiende el codigo igual.
 N xx
 S xx=0
 S ^LCOG("b3","c",1,"q")="Este codigo Python tiene UN bug. Responde SOLO la linea corregida, nada mas. || def media(xs):  /      return sum(xs) / len(xs) - 1"
 S xx=xx+1
 S ^LCOG("b3","c",1,"k")="has"
 S xx=xx+1
 S ^LCOG("b3","c",1,"a")="/ len(xs)"
 S xx=xx+1
 S ^LCOG("b3","c",2,"q")="Que imprime exactamente este Python? Responde SOLO la salida. || print([x*2 for x in range(3) if x])"
 S xx=xx+1
 S ^LCOG("b3","c",2,"k")="eq"
 S xx=xx+1
 S ^LCOG("b3","c",2,"a")="[2, 4]"
 S xx=xx+1
 S ^LCOG("b3","c",3,"q")="Escribe una funcion Python llamada solo_pares(xs) que devuelva solo los pares. Responde SOLO el codigo."
 S xx=xx+1
 S ^LCOG("b3","c",3,"k")="has"
 S xx=xx+1
 S ^LCOG("b3","c",3,"a")="def solo_pares"
 S xx=xx+1
 S ^LCOG("b3","c",4,"q")="En M (MUMPS) escribe la linea que guarda el numero 4 en el global ^T(1). Responde SOLO la linea."
 S xx=xx+1
 S ^LCOG("b3","c",4,"k")="has"
 S xx=xx+1
 S ^LCOG("b3","c",4,"a")="^T(1)"
 S xx=xx+1
 S ^LCOG("b3","c",5,"q")="Este codigo deberia imprimir 6 y no imprime nada: || def f(a,b): ||      r = a * b || print(f(2,3)) || Que falta? Responde SOLO la palabra o linea que falta."
 S xx=xx+1
 S ^LCOG("b3","c",5,"k")="has"
 S xx=xx+1
 S ^LCOG("b3","c",5,"a")="return"
 S xx=xx+1
 S ^LCOG("b3","t",1,"q")="Que hora es? Usa la herramienta get_time."
 S xx=xx+1
 S ^LCOG("b3","t",1,"k")="tc"
 S xx=xx+1
 S ^LCOG("b3","t",1,"a")="get_time"
 S xx=xx+1
 S ^LCOG("b3","t",2,"q")="Necesito saber cuantos ficheros .py hay en /tmp. Tienes dos herramientas: list_files(ruta) y read_file(ruta). Usa la correcta."
 S xx=xx+1
 S ^LCOG("b3","t",2,"k")="tc"
 S xx=xx+1
 S ^LCOG("b3","t",2,"a")="list_files"
 S xx=xx+1
 S ^LCOG("b3","p",1,"q")="Explica en 3 frases que es un nodo en el ecosistema Lumen. Minimo 250 caracteres."
 S xx=xx+1
 S ^LCOG("b3","p",1,"k")="lenmin"
 S xx=xx+1
 S ^LCOG("b3","p",1,"a")="250"
 S xx=xx+1
 S ^LCOG("b3","p",2,"q")="Responde en espanol, en 2 frases, que es un global en MUMPS."
 S xx=xx+1
 S ^LCOG("b3","p",2,"k")="hassw"
 S xx=xx+1
 S ^LCOG("b3","p",2,"a")="es,puede,que,los"
 S xx=xx+1
 S ^LCOG("b3","m",1,"q")="En un almacen hay 3 cajas con 4 discos cada una. Se anaden 7 discos mas. Cuantos discos hay en total? Responde SOLO el numero."
 S xx=xx+1
 S ^LCOG("b3","m",1,"k")="eq"
 S xx=xx+1
 S ^LCOG("b3","m",1,"a")="19"
 S xx=xx+1
 S ^LCOG("b3","j",1,"q")="Responde SOLO con este texto exacto, sin nada mas: {""ok"":true,""n"":3}"
 S xx=xx+1
 S ^LCOG("b3","j",1,"k")="eq"
 S xx=xx+1
 S ^LCOG("b3","j",1,"a")="{""ok"":true,""n"":3}"
 S xx=xx+1
 S ^LCOG("b3","ver")="3"
 S xx=xx+1
 S ^LCOG("b3","pesos","code")=35
 S xx=xx+1
 S ^LCOG("b3","pesos","tools")=25
 S xx=xx+1
 S ^LCOG("b3","pesos","prosa")=20
 S xx=xx+1
 S ^LCOG("b3","pesos","math")=10
 S xx=xx+1
 S ^LCOG("b3","pesos","json")=10
 S xx=xx+1
 S ^LCOG("b3","firma")="v3-24sep2026-b"
 S xx=xx+1
 W "seed v3b: ",xx," claves",!
 Q
