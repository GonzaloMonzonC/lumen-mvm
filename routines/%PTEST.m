%PTEST ; variante E: label separado con Q en líneas propias — D ^%PTEST
 S cod="%AUTO ; PRIMEROS 10 PRIMOS EN ^TST(1..10)"_$C(10)_" S N=0,C=1"_$C(10)_" F  S C=C+1 Q:N=10  D  Q:N=10"_$C(10)_" . S P=1"_$C(10)_" . I P S N=N+1,^TST(N)=C"_$C(10)_" Q."
 S nom="%AUTO"
 S n=$L(cod,$C(10))
 S k=0,emp=0,ini=0 F i=1:1:n S ln=$P(cod,$C(10),i) I emp=0,$L(ln)>0 S ln2=$P(ln," ",1) I ln2=nom!(ln2="%AUTO") S emp=1,ini=i
 I emp=1 F i=ini:1:n S ln=$P(cod,$C(10),i) D COL^%PTEST
 W "E (label) emp=",emp," n=",n," k=",k,!
 Q
COL ; recoge ln para ^EDIT(nom): corta en prosa (punto/colon final) y capa a 80
 I $L(ln)=0 Q
 S L2=$L(ln),ln3=$E(ln,L2,L2)
 I ln3="." Q
 I ln3=":" Q
 I k'<80 Q
 S k=k+1 S ^EDIT(nom,k)=ln
 Q
