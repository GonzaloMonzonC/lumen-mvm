%DIAG2 ; comparaciones del chk paso a paso — D ^%DIAG2
 S ok1=1
 I +$G(^TST(1))'=$G(^SELF("exp",1)) S ok1=0
 W "chk1 (+$G vs $G): ok=",ok1,!
 S ok2=1
 I +$G(^TST(1))'=2 S ok2=0
 W "chk2 (+$G vs literal 2): ok=",ok2,!
 S ok3=1
 I $G(^TST(1))'=$G(^SELF("exp",1)) S ok3=0
 W "chk3 (sin +): ok=",ok3,!
 S ok4=1,t=$G(^TST(1)),e=$G(^SELF("exp",1))
 I t'=e S ok4=0
 W "chk4 (via vars): ok=",ok4,!
 S t5=$G(^TST(5))
 W "t5=[",t5,"] exp5=[",$G(^SELF("exp",5)),"]",!
 S ok5=1
 I $G(^TST(5))'=$G(^SELF("exp",5)) S ok5=0
 W "chk5 (i=5 sin +): ok=",ok5,!
 Q
