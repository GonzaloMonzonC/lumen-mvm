SONDEO
 ; Sonda de la forma canonica del subindice (MUMPS X11.1 3.1)
 ;
 W "1) nodo unico .......... "
 S ^T(1)="num"
 S ^T("1")="str"
 W "$D(1)=",$D(^T(1))," $D(""1"")=",$D(^T("1"))," val=",$G(^T(1)),!
 ;
 W "2) ceros a la izquierda . "
 S ^T("014")="cero"
 W "$D(14)=",$D(^T(14))," val=",$G(^T(14)),!
 ;
 W "3) forma canonica ...... "
 S ^T("+14")="mas"
 W "$G(^T(14))=",$G(^T(14)),!
 S ^T("1.0")="uno"
 W "$G(^T(1))=",$G(^T(1)),!
 ;
 W "4) orden $O ............. "
 K ^O
 S ^O(2)="dos"
 S ^O(10)="diez"
 S ^O("1")="uno"
 S ^O("014")="catorce"
 S ^O("alfa")="a"
 S ^O("-3")="menos"
 S X="" F  S X=$O(^O(X)) Q:X=""  W X," "
 W !
 ;
 ; Lo que NO es numero: se escribe el texto raro y se comprueba que NO ha
 ; aparecido el nodo numerico en el que se convertiria si el motor fuera laxo.
 W "5) lo que NO es numero ... "
 S ^N("2026-12-10")="fecha"
 S ^N("14a")="letras"
 S ^N("1,5")="coma"
 S ^N("1e")="sin exponente"
 W "^N(14)=",$D(^N(14))," (debe 0)  "
 W "^N(15)=",$D(^N(15))," (debe 0)  "
 W "^N(1)=",$D(^N(1))," (debe 0)",!
 ;
 W "6) $O los devuelve como texto, en orden de bytes ... "
 W !
 W "   "
 S Y="" F  S Y=$O(^N(Y)) Q:Y=""  W "[",Y,"] "
 W !
 ;
 ; Y el caso que SI tiene que plegarse, para contrastar en la misma sonda.
 W "7) contraste: ""15"" SI pliega a 15 ... "
 S ^N("15")="quince"
 W "$D(^N(15))=",$D(^N(15))," val=",$G(^N(15)),!
 Q
