%AUDITA ; %AUDITA — contraste entre el mapa documentado y el censo real
 ; ^MAPA se genera del documento (tools/mapa_pdb.py); el censo sale del nodo.
 ;   OK / DRIFT / NO DOCUMENTADO, por espacio.
 ; Sin Q dentro del bucle: en M-Light un Q en un bloque de puntos corta el FOR.
 ; Uso:  D ^%AUDITA
 ;
AUDITA ; recorre el censo y compara con ^MAPA
 N C,L,J,NS,PR,MP,ND,DR,OK
 S C=$DEVICE("pdb:censo"),ND=0,DR=0,OK=0
 W "== mapa documentado vs censo real",!
 F J=1:1:$L(C,$C(10)) S L=$P(C,$C(10),J),NS=$P($P(L,"ns=",2)," ",1),PR=+$P($P(L,"prof=",2)," ",1),MP=+$G(^MAPA(NS,"prof")) I NS'="" S:MP=0 ND=ND+1 S:(MP>0)&(MP'=PR) DR=DR+1 S:(MP>0)&(MP=PR) OK=OK+1 W:MP=0 "  NO DOCUMENTADO ",NS," · prof=",PR,! W:(MP>0)&(MP'=PR) "  DRIFT ",NS," · doc=",MP," real=",PR,!
 W "  ok: ",OK," · drift: ",DR," · no documentados: ",ND,!
 Q
