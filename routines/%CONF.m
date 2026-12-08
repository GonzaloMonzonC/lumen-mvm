%CONF ; %CONF — suite de conformidad del dialecto (M clasico vs M-Light) · D ^%CONF
 ; Cada T() = 1 asercion: N total, F fallos. Los tests "sospechosos" (anidados)
 ; van AL FINAL para que un fallo duro no oculte el resto.
 S N=0,F=0
 W "===== %CONF suite =====",!
 ; ---------- aritmetica ----------
 D T^%CONF("5*5+5*5=50",5*5+5*5,50)
 D T^%CONF("7/2=3.5",7/2,3.5)
 D T^%CONF("(2+3)*4=20",(2+3)*4,20)
 D T^%CONF("2**3=8",2**3,8)
 D T^%CONF("suma neg -5+3=-2",-5+3,-2)
 ; ---------- $L ----------
 D T^%CONF("$L(ABC)=3",$L("ABC"),3)
 D T^%CONF("$L(vacio)=0",$L(""),0)
 D T^%CONF("$L(A:B:C,:)=3",$L("A:B:C",":"),3)
 D T^%CONF("$L(A:,:)=2",$L("A:",":"),2)
 ; ---------- $P ----------
 D T^%CONF("$P(2)=B",$P("A:B:C",":",2),"B")
 D T^%CONF("$P(1,2)=A:B",$P("A:B:C",":",1,2),"A:B")
 D T^%CONF("$P(2,9)=B:C",$P("A:B:C",":",2,9),"B:C")
 D T^%CONF("$P(5)=vacio",$P("A:B:C",":",5),"")
 ; ---------- $E ----------
 D T^%CONF("$E(2,3)=BC",$E("ABCDE",2,3),"BC")
 D T^%CONF("$E(2)=BCDE",$E("ABCDE",2),"BCDE")
 D T^%CONF("$E(9)=vacio",$E("ABCDE",9),"")
 ; ---------- $G / $D ----------
 K ^ZZT
 D T^%CONF("$G(nx)=vacio",$G(^ZZT),"")
 D T^%CONF("$G(nx,def)=def",$G(^ZZT,"def"),"def")
 S ^ZZT(1)="hola"
 D T^%CONF("$G(existe)",$G(^ZZT(1)),"hola")
 D T^%CONF("$D(nx)=0",$D(^ZZT(9)),0)
 D T^%CONF("$D(valor)=1",$D(^ZZT(1)),1)
 D T^%CONF("$D(raiz)=10",$D(^ZZT),10)
 S ^ZZT(1,2)="sub"
 D T^%CONF("$D(val+hijos)=11",$D(^ZZT(1)),11)
 ; ---------- strings / concat ----------
 D T^%CONF("concat ab","a" _ "b","ab")
 D T^%CONF("$TR(abc,b,-)",$TR("abc","b","-"),"a-c")
 D T^%CONF("$C(65)=A",$C(65),"A")
 D T^%CONF("$F(abcde,c)=4",$F("abcde","c"),4)
 D T^%CONF("$P(4)=vacio",$P("A:B:C",":",4),"")
 ; ---------- control ----------
 S s=0 F i=1:1:10 S s=s+i
 D T^%CONF("F suma 1..10=55",s,55)
 S c=0,j="" F  S j=$O(^ZZT(j)) Q:j=""  S c=c+1
 D T^%CONF("$O primer nivel=1",c,1)
 S x=1 I 1 S x=2
 D T^%CONF("I ejecuta",x,2)
 S y=1 I 0 S y=2
 D T^%CONF("I salta",y,1)
 ; ---------- multiples / multivalor ----------
 S a=1,b=2
 D T^%CONF("S multiple",a+b,3)
 ; ================= SOSPECHOSOS (anidados) — al final =================
 D T^%CONF("$L($G)=4",$L($G(^ZZT(1))),4)
 D T^%CONF("$E($G,1,2)=ho",$E($G(^ZZT(1)),1,2),"ho")
 D T^%CONF("$P($G,:,1)=hola",$P($G(^ZZT(1)),":",1),"hola")
 D T^%CONF("$L($G(nx,def))",$L($G(^ZZT(8),"def")),3)
 ; ---------- resumen ----------
 W "===== FIN: ",N-F,"/",N," OK",!
 K ^ZZT
 Q
T(NAME,GOT,WANT) ; UNA asercion: compara GOT vs WANT (string/numerico)
 S N=N+1
 I GOT'=WANT W "FAIL ",NAME," · got=[",GOT,"] want=[",WANT,"]",! S F=F+1 Q
 W "ok   ",NAME,!
 Q
