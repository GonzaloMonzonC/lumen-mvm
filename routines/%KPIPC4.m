%KPIPC4 ; tasa de $O sobre ^CHANGES: corte 5000, marca cada 500
 S N=0,K="" F  S K=$O(^CHANGES(K)) Q:K=""  S N=N+1 I N#500=0 W N," " Q:N>=5000
 W " FIN ",N,!
 Q
