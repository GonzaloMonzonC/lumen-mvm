%AUTO ; primeros 10 primos en ^TST(1..10)
 S N=0,C=1
 F  S C=C+1 D AUX Q:N=10
 Q
AUX S P=1
 F I=2:1:C\2 S:C#I=0 P=0 Q:'P
 S:P N=N+1,^TST(N)=C
 Q
