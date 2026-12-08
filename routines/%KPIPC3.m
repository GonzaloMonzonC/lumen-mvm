%KPIPC3 ; scan CHANGES con progreso cada 10k (mide la tasa real)
 S N=0,K="" F  S K=$O(^CHANGES(K)) Q:K=""  S N=N+1 I N#10000=0 W N," "
 W " FIN ",N,!
 Q
