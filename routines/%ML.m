%ML ; %ML · jalar la CADENA FREE curada (URL de cadences) — SOLO SI ES MAS FRESCA
 ; 🔒 (c) 26-sep-2026: antes escribía SIN mirar fechas y una cadena publicada hacia 6 días
 ; PISABA el veredicto local de %LAPL (medido en neferu: volvió a la cadena del 20-sep con
 ; los pins y el cap del nodo intactos → cualquier arreglo de la cadena duraba <12 h).
 ; Ahora compara el epoch publicado (`fecha_epoch` del JSON) con `^LLMCHAIN("epoch")`, el
 ; sello que deja QUIEN APLICA la cadena en el nodo. Regla: gana el MAS FRESCO.
 ;   · sin sello local (nodo recién nacido) → se aplica (no hay nada que proteger)
 ;   · publicado <= local → NO se toca y se dice por qué
 ; Reloj único: epoch Unix. En M: ($P($H,",",1)-47117)*86400+$P($H,",",2) — la constante
 ; 47117 (días entre 1840-01-01 y 1970-01-01) es la misma que usa el motor Rust.
 ; URL: ^CONFIG("llmfree_url") o por defecto la pública de libros-cadenceslab.
 ; fix 18-sep: $E(x,1) es HASTA-FINAL (M clásico) — primer char = $E(x,1,1)
 S u=$G(^CONFIG("llmfree_url"))
 I u="" S u="https://libros.cadenceslab.com/modelos-free/cadena.json"
 S hdr="{""User-Agent"":""Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1"",""Accept-Language"":""es-ES,es;q=0.9""}"
 S r=$DEVICE("http:get",u,hdr)
 I $F(r,"""ok"":true")=0 W "cadences: sin respuesta del curador",! Q
 S bs=$C(92),qt=$C(34)
 ; --- 1) FRESCURA: epoch publicado ---
 S p="fecha_epoch",pos=$F(r,p) I pos=0 W "cadences: json sin fecha_epoch — NO toco (no puedo comparar)",! Q
 S v=$E(r,pos,$L(r)),c=$F(v,":") I c=0 W "cadences: json sin fecha_epoch",! Q
 S v=$E(v,c,$L(v))
 ; el valor va sin comillas, pero el device puede dejar espacios: se saltan y se leen digitos
 S j=0 F  S j=j+1 Q:j>12  Q:$A($E(v,1,1))>47
 S dig="",j=0
 F  S j=j+1 Q:j>20  D
 . S c1=$E(v,1,1),ac=$A(c1)
 . I ac>47,ac<58 S dig=dig_c1 S v=$E(v,2,$L(v))
 I dig="" W "cadences: fecha_epoch ilegible — NO toco",! Q
 S pub=+dig,loc=+$G(^LLMCHAIN("epoch"))
 ; sin sello local → nada que proteger; publicado < local → el local MANDA (más fresco)
 I loc>0,(pub<loc)=0 W "cadences: publicado ",pub," no es mas fresco que el local ",loc," (",$G(^LLMCHAIN("fuente")),") — NO toco",! Q
 W "cadences: publicado ",pub," > local ",loc," → aplico",!
 ; --- 2) la cadena ---
 S p="cadena_pipe",pos=$F(r,p) I pos=0 W "cadences: json sin cadena",! Q
 ; el device escapa el JSON (bs+qt): tras la clave, al ':' y de ahí al valor
 S v=$E(r,pos,$L(r)),c=$F(v,":") I c=0 W "cadences: json sin cadena",! Q
 S v=$E(v,c,$L(v))
 I $E(v,1,1)=bs S v=$E(v,2,$L(v))
 I $E(v,1,1)=qt S v=$E(v,2,$L(v))
 S lista=$P(v,bs,1)
 ; OJO M-Light: $L 2-arg devuelve LONGITUD (no piezas) → n = pipes+1 vía $TR
 S n=$L(lista)-$L($TR(lista,"|",""))+1
 I n<3 W "cadences: cadena demasiado corta, no toco (",n,")",! Q
 K ^LLMFREE
 F i=1:1:n S ^LLMFREE(i)=$P(lista,"|",i)
 S ^LLMCHAIN("epoch")=pub,^LLMCHAIN("fuente")="cadences:cadena.json",^LLMCHAIN("n")=n
 W "cadena de cadences aplicada: ",n," modelos",!
 F i=1:1:n W i,". ",$P(lista,"|",i),!
 Q
