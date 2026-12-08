%PRB3 ; mapea el bug de comparaciones con $C() (18-sep) — D ^%PRB3
 S x=$C(92) W "1 bs=bs:",(x=$C(92)),!
 S y=$C(34) W "2 qt=qt:",(y=$C(34)),!
 S z=$C(65) W "3 A=A:",(z=$C(65)),!
 S w="back"_$C(92)_"slash" W "4 $F bs:",($F(w,$C(92))>0),!
 S v=$C(92)_"X" W "5 E1=bs:",($E(v,1)=$C(92))," codes ",$A($E(v,1)),"/",$A($C(92)),!
 S a=$C(92),b=$C(92) W "6 a=b:",(a=b),!
 S c1=$C(92) I c1=$C(92) W "7 if-true",!
 E  W "7 if-false",!
 S d=$C(34) I d=$C(34) W "8 if-true-qt",!
 E  W "8 if-false-qt",!
 S e="abc" W "9 lit:",(e="abc"),!
 S f=$C(34)_"x" W "10 first-qt:",($E(f,1)=$C(34)),!
 S g=$C(92) W "11 str:",(g=$C(92)),!
 K h S h=$C(92) W "12 from-global:",(h=$C(92)),!
 Q
