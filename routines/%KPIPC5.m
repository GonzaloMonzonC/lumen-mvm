%KPIPC5 ; caracteriza: 100 claves de CHANGES, marca cada 10
 S N=0,K="" F  S K=$O(^CHANGES(K)) Q:K=""  S N=N+1 I N#10=0 W N," " Q:N>=100
 W " FIN ",N,!
 Q
