%RC ; extract flujo completo — D ^%RC
 S hdr="{""User-Agent"":""LumenMVM/1.0"",""Accept-Language"":""es-ES""}"
 S u2="https://es.wikipedia.org/w/api.php?action=query&prop=extracts&explaintext=1&redirects=1&format=json&titles=1%20de%20enero"
 S r2=$DEVICE("http:get",u2,hdr)
 W "r2 len=",$L(r2),!
 S c1=$P(r2,"""body"":""",2)
 W "c1 len=",$L(c1),!
 S cl=$L(c1)-2
 S c1=$E(c1,1,cl)
 S np=$L(c1,"\n"),c2=$P(c1,"\n",1)
 I np>1 F i=2:1:np S c2=c2_$C(10)_$P(c1,"\n",i)
 S c1=c2
 S nb=$L(c1,"\"),c2=$P(c1,"\",1)
 I nb>1 F i=2:1:nb S c2=c2_$P(c1,"\",i)
 S c1=c2
 W "c1 des-esc len=",$L(c1),!
 S me=$C(34)_"extract"_$C(34)_":"_$C(34)
 W "F(me)=",$F(c1,me),!
 S txt=$P($P(c1,me,2),$C(34),1)
 W "txt len=",$L(txt),!
 W "txt=[",$E(txt,1,140),"]",!
 Q
