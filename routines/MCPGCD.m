MCPGCD ; Enjambre: claves RSA que COMPARTEN PRIMO (n=p*q, juguete 40 bits)
 ;
 ; Ahora con ARRAYS LOCALES multidimensionales (p(i), n(i)): hasta el 7-dic-2026
 ; M-Light no evaluaba el subindice variable y habia que usar globales ^GCD(...).
 ;
 ; Entrada: ^JOB("desde"), ^JOB("hasta")   (shard, 1..8)
 ; Salida:  ^RES("<desde>..<hasta>","hallazgo",k) = "i|j|primo"
 ;          ^RES("<desde>..<hasta>","total")     = pares encontrados
 ;
 ; SIN `N`: si algo cede, el MVM reejecuta y las locales NEW se pierden.
 S desde=$G(^JOB("desde"),1),hasta=$G(^JOB("hasta"),8)
 ;
 ; 12 primos y 8 claves; hay 4 pares vulnerables: (1,2) (1,8) (3,5) (4,8)
 S p(1)=1000003,p(2)=1000033,p(3)=1000037,p(4)=1000039
 S p(5)=1000081,p(6)=1000099,p(7)=1000117,p(8)=1000121
 S p(9)=1000133,p(10)=1000151,p(11)=1000159,p(12)=1000171
 S n(1)=p(1)*p(2),n(2)=p(1)*p(3)
 S n(3)=p(4)*p(5),n(4)=p(6)*p(7)
 S n(5)=p(4)*p(8),n(6)=p(9)*p(10)
 S n(7)=p(11)*p(12),n(8)=p(2)*p(6)
 ;
 S hall=0
 F i=desde:1:hasta  F j=i+1:1:8  S a=n(i),b=n(j)  D
 . F  Q:b=0  S t=a#b,a=b,b=t
 . I a>1 S hall=hall+1  S ^RES(desde_".."_hasta,"hallazgo",hall)=i_"|"_j_"|"_a  W "  par ",i,"-",j," primo=",a,!
 ;
 S ^RES(desde_".."_hasta,"total")=hall
 W "shard ",desde,"..",hasta," -> ",hall," par(es) vulnerable(s)",!
 Q
