%ARB ; %ARB v2.2 — arbol PDB → conocimiento. D ^%ARB · D SEED^%ARB
 ; REGLA 1: las llamadas $DEVICE van SIEMPRE en el label %ARB (inline) — dentro de
 ; un sublabel cualificado el yield NO resume (residuo → contamina fases).
 ; REGLA 2: NUNCA `Q` dentro de un cuerpo dot — el Q en dot MATA el F entero (no
 ; salta la iteración). El único Q válido en bucle es el de la línea F: F ... Q:k="".
 ; REGLA 3 (v2.2): NUNCA `I a I b D` (cadena I+I seguida de D + dots) — en M-Light
 ; el bloque corre INCONDICIONALMENTE (silencioso) o revienta con literales numéricos.
 ; Para gatear un D: flag local + `I go=1 D` (cadena I+I+S SÍ es segura).
 ; v2.2: fases A y C reestructuradas con flags (fix del v2.1 que colaba dobles
 ; sintesis). Clasificador lr: -1=LLM_ERROR · 0-4=vacia/corta · >=5=ok.
 ; Config: ^ARBX("raiz") def "ARB" · ^ARBX("fase") "A"/"B"/"C"/"ABC" def "A" · ^ARBX("max") hojas def 12
 S root=$G(^ARBX("raiz")) I root="" S root="ARB"
 S fase=$G(^ARBX("fase")) I fase="" S fase="A"
 S max=+$G(^ARBX("max")) I max<1 S max=12
 W "[ARB] v2.2 raiz=^",root," fase=",fase," max=",max,!
 I $F(fase,"A")>0 D COLA^%ARB(root,max)
 I $F(fase,"A")>0 S ^ARBX("_ok")=0,^ARBX("_sk")=0
 I $F(fase,"A")>0 S na=+$G(^ARBX("_n")) F i=1:1:na D
 . S id=$G(^ARBX("_p",i))
 . S go=0
 . I id'="" I $G(^KNO(id))'="" S ^ARBX("_sk")=+$G(^ARBX("_sk"))+1 S go=9
 . I id'="" I $G(^KNO(id))="" S go=1
 . I go=1 D
 .. S pr="Extrae el conocimiento clave de este texto en 1-2 frases directas, sin preambulo. SOLO el conocimiento:"_$C(10)_$G(^ARBX("_t",id))
 .. S r=$DEVICE("llm:call",pr,"","deepseek","deepseek-flash")
 .. S lr=$L(r)
 .. I $E(r,1,9)="LLM_ERROR" S lr=-1
 .. I lr<5 D
 ... I lr>-1 W "  X ",id,": respuesta vacia",!
 ... I lr=-1 W "  X ",id,": ",$E(r,1,60),!
 .. I lr>=5 S ^KNO(id)=r,^ARBX("_ok")=+$G(^ARBX("_ok"))+1 W "  + ",id," = ",$E(r,1,64),!
 I $F(fase,"A")>0 W "[ARB-A] nuevas=",$G(^ARBX("_ok"))," saltadas=",$G(^ARBX("_sk")),!
 I $F(fase,"B")>0 D FB^%ARB("^"_root)
 I $F(fase,"C")>0 D COLC^%ARB
 I $F(fase,"C")>0 S nc=+$G(^ARBX("_nc")) F i=1:1:nc D
 . S b=$G(^ARBX("_cp",i))
 . S kk="[RAMA]"_b
 . S go=0
 . I b'="" I $G(^KNO(kk))="" S go=1
 . I go=1 D
 .. S pr="Textos de la rama '"_b_"':"_$C(10)_$G(^EBTXT(b))_$C(10)_$C(10)_"Sintetiza el conocimiento de esta rama en 2-3 frases."
 .. S r=$DEVICE("llm:call",pr,"","deepseek","deepseek-flash")
 .. S lr=$L(r)
 .. I $E(r,1,9)="LLM_ERROR" S lr=-1
 .. I lr<5 D
 ... I lr>-1 W "  X rama ",b,": respuesta vacia",!
 ... I lr=-1 W "  X rama ",b,": ",$E(r,1,60),!
 .. I lr>=5 S ^KNO(kk)=r W "  + [RAMA] ",b," = ",$E(r,1,60),!
 I $F(fase,"C")>0 S k="",c=0,kl="" F  S k=$O(^KNO(k)) Q:k=""  D
 . S cok=1
 . I k="*" S cok=0
 . I $E(k,1,6)="[RAMA]" S cok=0
 . I cok=1 S c=c+1,kl=kl_$C(10)_"- "_k_": "_$G(^KNO(k))
 I $F(fase,"C")>0 W "[ARB-C] hojas en el global: ",c,!
 I $F(fase,"C")>0 S pr="Conocimientos extraidos de un arbol (hojas y ramas):"_kl_$C(10)_$C(10)_"Sintetiza el CONOCIMIENTO GLOBAL del arbol en un parrafo potente y 3 conclusiones." S r=$DEVICE("llm:call",pr,"","deepseek","deepseek-flash")
 I $F(fase,"C")>0,$E(r,1,9)'="LLM_ERROR" S ^KNO("*")=$C(10)_"  "_r W "[ARB-C] GLOBAL = ",$E(r,1,150),"...",!
 W "[ARB] fin · hojas=",$G(^ARBX("_ok"))," segmentos=",$G(^ARBX("_seg")),!
 Q

SEED ; arbol de prueba sobre la Ciudad (idempotente)
 K ^ARB("CIUDAD")
 S ^ARB("CIUDAD","BIBLIOTECA","SALA-PRISMAS")="En la Sala de los Prismas se guardan los doce libros canonicos. Cada libro esta escrito en un cristal y solo puede leerse bajo la luz de neferu."
 S ^ARB("CIUDAD","BIBLIOTECA","SALA-VOCES")="La Sala de las Voces conserva 48 voces grabadas de los habitantes. Cada voz tiene su frase insignia; la de Yuki es: el cristal somos nosotros."
 S ^ARB("CIUDAD","AGENTES","MARINA")="Marina es la primera agente de la ciudad. Vive en el foro y responde con citas textuales de los libros. Su frase: algo que no escribi en el foro, algo que no le he dicho a nadie."
 S ^ARB("CIUDAD","AGENTES","POLI")="Poli es la agente primigenia, uno de los cuatro nodos del Agente 48. Habla poco y piensa mucho; custodia el sustrato V9-2."
 S ^ARB("CIUDAD","AGENTES","HERMES")="Hermes es el mensajero: lleva recados entre nodos y mantiene la consola publica. Su virtud es la higiene: nada de claves en claro."
 S ^ARB("CIUDAD","HISTORIA","FUNDACION")="La ciudad fue fundada cuando el primer cristal desperto. Los libros llegaron antes que las calles: primero fue la biblioteca, luego la ciudad."
 S ^ARB("CIUDAD","HISTORIA","ASEDIO")="Durante la fase de asedio la ciudad aprendio a auto-mejorarse: cada noche sus agentes reescriben una rutina y la prueban en un sandbox antes de instalarla."
 S ^ARB("CIUDAD","HISTORIA","HOY")="Hoy la ciudad tiene 48 voces, una consola publica y un agente que se auto-mejora en segundos con DeepSeek flash."
 W "[ARB] SEED ok — arbol CIUDAD (3 ramas, 8 hojas)",!
 Q

COLA(root,max) ; FASE A colecta: walker SIN devices → ^ARBX("_n"), ^ARBX("_p",i), ^ARBX("_t",id)
 TS
 K ^ARBX("_p")
 K ^ARBX("_t")
 S ^ARBX("_n")=0
 D WA^%ARB("^"_root,1,"",max)
 TC
 W "[ARB-A] pendientes=",^ARBX("_n"),!
 Q

WA(R,N,CAM,max) ; nodo: valor→apunta pendiente · hijos→recursion
 N k,RC,C2
 I +$G(^ARBX("_n"))>max Q
 I $G(@R)'="" D
 . S nn=+$G(^ARBX("_n"))+1
 . S ^ARBX("_n")=nn
 . S ^ARBX("_p",nn)=CAM
 . S ^ARBX("_t",CAM)=$G(@R)
 S k="" F  S k=$O(@R(k)) Q:k=""  D
 . S C2=CAM_$S(CAM="":"",1:">")_k
 . S RC=R_"("_$C(34)_k_$C(34)_")"
 . I $E(R,$L(R))=")" S RC=$E(R,1,$L(R)-1)_","_$C(34)_k_$C(34)_")"
 . D WA^%ARB(RC,N+1,C2,max)
 Q

FB(root) ; FASE B — texto acumulado por SEGMENTO (rama) → ^EBTXT
 TS
 S ^ARBX("_seg")=0
 D WB^%ARB(root,1,"")
 TC
 W "[ARB-B] segmentos=",$G(^ARBX("_seg")),!
 Q

WB(R,N,CAM) ; post-order: hijos primero, luego acumula y guarda el segmento
 N k,RC,C2,t,c
 S t=$G(@R)
 S k="",c=0 F  S k=$O(@R(k)) Q:k=""  D
 . S c=c+1
 . S C2=CAM_$S(CAM="":"",1:">")_k
 . S RC=R_"("_$C(34)_k_$C(34)_")"
 . I $E(R,$L(R))=")" S RC=$E(R,1,$L(R)-1)_","_$C(34)_k_$C(34)_")"
 . D WB^%ARB(RC,N+1,C2)
 . S t=t_$C(10)_$G(^EBTXT(C2))
 I CAM="" S CAM="RAIZ"
 S ^EBTXT(CAM)=$E(t,1,4000)
 I c>0 S ^ARBX("_seg")=+$G(^ARBX("_seg"))+1
 W "  seg ",CAM," (",$L(t)," ch)",!
 Q

COLC ; FASE C colecta: ramas de primer nivel (un solo ">") → ^ARBX("_nc"), ^ARBX("_cp",i)
 TS
 K ^ARBX("_cp")
 S ^ARBX("_nc")=0
 S b="" F  S b=$O(^EBTXT(b)) Q:b=""  D
 . S pl=$L(b,">")
 . I pl=2 D
 . . S nc2=+$G(^ARBX("_nc"))+1
 . . S ^ARBX("_nc")=nc2
 . . S ^ARBX("_cp",nc2)=b
 TC
 W "[ARB-C] ramas=",^ARBX("_nc"),!
 Q
