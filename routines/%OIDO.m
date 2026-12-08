%OIDO(A,B) ; escribir TODOS los libros en version para el OIDO (rutina PLANA)
 ; Idea de Gonzalo: la flota escribe los 12 libros, asincrono y registrado.
 ;
 ;   D ^%OIDO                  -> escribe lo que falte
 ;   D ^%OIDO("estado")        -> progreso
 ;   D ^%OIDO("reset")         -> borra los resultados
 ;
 ; PLANA A PROPOSITO: en M-Light el alcance de variables entre subrutinas da
 ; problemas (L se perdia al entrar en la siguiente). Aqui TODO va en un bucle
 ; unico sobre una lista de trabajo ^OIDO("cola",n)="libro;cap".
 ;
 I $G(A)="reset" K ^OIDO("out") W "resultados borrados",! Q
 I $G(A)="estado" D EST Q
 S SYS="Eres un novelista espanol. Escribes prosa para ser ESCUCHADA, no leida. Cercano, emocional, sin experimentalismos. Devuelve el texto con cada parrafo separado por la barra doble."
 ; --- construir la lista de trabajo (solo lo que falte) ---
 TS
 K ^OIDO("cola")
 S QQ=0
 S LL=""
 F  S LL=$O(^OIDO("src",LL)) Q:LL=""  S CC=""  F  S CC=$O(^OIDO("src",LL,CC)) Q:CC=""  I $D(^OIDO("out",LL,CC))=0  S QQ=QQ+1 S ^OIDO("cola",QQ)=LL_";"_CC
 TC
 W "capitulos a escribir: ",QQ,!
 ; --- bucle unico ---
 S EE=0,FF=0
 S QQ=""
 F  S QQ=$O(^OIDO("cola",QQ)) Q:QQ=""  D PROC
 W !,"TERMINADO: ",EE," escritos, ",FF," fallos",!
 Q
 ;
PROC ; procesa la entrada QQ de la lista de trabajo
 S LL=$P($G(^OIDO("cola",QQ)),";",1)
 S CC=$P($G(^OIDO("cola",QQ)),";",2)
 I LL="" Q
 I CC="" Q
 I $D(^OIDO("out",LL,CC))>0 Q
 ; recomponer el original DENTRO (aqui no hay limite)
 S SRC=""
 I $D(^OIDO("src",LL,CC,1)) S II="" F  S II=$O(^OIDO("src",LL,CC,II)) Q:II=""  S SRC=SRC_$G(^OIDO("src",LL,CC,II))
 I SRC="" S SRC=$G(^OIDO("src",LL,CC))
 I SRC="" Q
 S ^OIDO("estado",LL,CC)="escribiendo "_$L(SRC)_" chars"
 S PP=$G(^OIDO("reglas"))_"   REFERENCIA DE ESTILO, imita su ritmo: "_$G(^OIDO("ref"))_"   AHORA REESCRIBE ESTE CAPITULO PARA EL OIDO, conservando la historia y los personajes. Puedes inventar detalles y escenas que enriquezcan. CAPITULO ORIGINAL: "_SRC
 ; El proveedor gratuito devuelve VACIO una de cada dos veces SIN dar error.
 S RR="",KK=0
 F KK=1:1:5  Q:$L(RR)>=1500  S RR=$DEVICE("llm:call",PP,SYS)
 I $L(RR)<1500 S ^OIDO("estado",LL,CC)="FALLO" S FF=$G(FF)+1 W "   ",LL," cap ",CC," FALLO",! Q
 S ^OIDO("out",LL,CC)=RR
 S ^OIDO("estado",LL,CC)="hecho "_$L(RR)_" chars ("_KK_" intentos)"
 S ^OIDO("intentos",LL,CC)=KK
 S EE=$G(EE)+1
 W "   ",LL," cap ",CC,": ",$L(RR)," chars (",KK,")",!
 Q
 ;
EST ; progreso por libro (plano: sin bucles anidados, que en M-Light se estorban)
 N X,Y,HE,TOT
 S HE=0,TOT=0
 S X="" F  S X=$O(^OIDO("src",X)) Q:X=""  S Y=""  F  S Y=$O(^OIDO("src",X,Y)) Q:Y=""  S TOT=TOT+1 I $D(^OIDO("out",X,Y))>0 S HE=HE+1
 W "escritos: ",HE," de ",TOT,!
 Q
