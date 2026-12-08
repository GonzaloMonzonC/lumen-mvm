MAIN ; sonda 2: recursión + @R(k) con subs base
S R="^KANBAN("_$C(34)_"niche_nas"_$C(34)_")"
S k2="" F  S k2=$O(@R(k2)) Q:k2=""  W "Q1: ",k2,!
W "Q2: [",@R("task"),"]",!
S Q=$C(34) W "Q4: [",Q,"a",Q,"]",!
S RC=$E(R,1,$L(R)-1)_","_$C(34)_"task"_$C(34)_")"
W "Q5 RC=[",RC,"]",!
S t="" F  S t=$O(@RC(t)) Q:t=""  W "Q6: task/",t,!
D SUB("uno",2)
W "Q7 tras SUB",!
Q
SUB(X,N)
W "Q3: X=",X," N=",N,!
I N>1 D SUB("dos",N-1)
Q
