%USU ; el usuario del nodo: con quien habla LUMEN. Vive en ^USUARIO (PDB persistente).
 ; Objetivo: que el nodo SEPA como te llamas y no lo olvide entre sesiones. Hoy el chat
 ; respondia «encantado, Gonza» y no apuntaba nada (24-sep-2026).
 ;
 ; Datos:
 ;   ^USUARIO("nombre")      el nombre con el que se trata al humano
 ;   ^USUARIO("desde")       cuando se supo por primera vez
 ;   ^USUARIO("notas",n)     cosas que ha contado (opcional, para no preguntar dos veces)
 ;
 ; API:
 ;   $$NOMBRE^%USU              devuelve el nombre, o "" si no se sabe
 ;   D PON^%USU("Gonza")        apunta el nombre (y avisa)
 ;   D NOTA^%USU("texto")       apunta una nota suelta
 ;   D SALUDO^%USU              saluda si lo sabe, o pregunta el nombre si no
 ;   D VER^%USU                 muestra la ficha
 ;
NOMBRE() ; nombre del humano ("" si no se sabe)
 Q $G(^USUARIO("nombre"))
 ;
SABE() ; 1 si sabemos su nombre
 Q $$NOMBRE^%USU]""
 ;
PON(N) ; apunta el nombre. Se puede llamar desde el chat cuando diga «me llamo X».
 N A,T
 S N=$P($G(N)," ",1,99)
 Q:N=""               ; no apuntamos vacios
 S A=$G(^USUARIO("nombre"))
 S ^USUARIO("nombre")=N
 I A="" S ^USUARIO("desde")=$H
 W "  [nodo] apuntado: te llamas ",N," (lo recordare la proxima vez)",!
 Q
 ;
NOTA(T) ; apunta una nota suelta sobre el humano
 N I
 Q:$G(T)=""
 S I=$G(^USUARIO("notas","n"))+1
 S ^USUARIO("notas",I)=T,^USUARIO("notas","n")=I
 Q
 ;
SALUDO ; primera linea del chat: saluda si lo sabe, pregunta si no
 N N
 S N=$$NOMBRE^%USU
 I N="" W "  [nodo] aun no se como te llamas. Dime «me llamo ...» y lo apunto.",!
 E  W "  [nodo] hola de nuevo, ",N,".",!
 Q
 ;
VER ; ficha del usuario
 N N,I
 S N=$$NOMBRE^%USU
 I N="" W "USUARIO: (no se sabe el nombre)",!
 E  W "USUARIO: ",N,!
 ; Del «desde» NO se muestra el $H crudo: 67837,15279 no le dice nada a un humano.
 S I=0 F  S I=$O(^USUARIO("notas",I)) Q:I=""  W "  nota ",I,": ",$G(^USUARIO("notas",I)),!
 Q
 ;
BORRA ; olvida al humano (por si se equivoca de nombre)
 K ^USUARIO
 W "  [nodo] olvidado.",!
 Q
