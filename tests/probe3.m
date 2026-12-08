MAIN ; sonda 3: NEW, doble Q en FOR, $J, $D(@), $TR
S C=5 D SUB
W "V1 C visible+mod: C=",C,!
S k=1 D SUB2
W "V2 k intacto tras SUB2: ",k,!
S X="" F  S X=$O(^KANBAN(X)) Q:X=""  Q:X="zzz"  W "V3 loop X=",X,!
W "V4 J=[",$J("",4),"]",!
W "V5 D=",$D(^KANBAN("niche_nas")),"|",!
S R="^KANBAN" W "V6 E=[" ,$E($G(@R("niche_nas")),1,5),"]",!
S Q=$C(34) W "V7 TR=[",$TR("a"_Q_"b",Q,Q_Q),"]",!
S RX="^KANBAN("_Q_"niche_nas"_Q_")" S t="" F  S t=$O(@RX(t)) Q:t=""  W "V8 tsk=",t,!
Q
SUB S C=C+10 W " V0 SUB ve C=",C,!
 Q
SUB2 N k S k=99 W " V0b SUB2 k=",k,!
 Q
