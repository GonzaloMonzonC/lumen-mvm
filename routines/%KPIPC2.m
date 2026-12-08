%KPIPC2 ; bisect: baseline + namespaces pequeñas (LMDB local)
 S K="" F  S K=$O(^KANBAN(K)) Q:K=""  S N=$G(N)+1
 W "KANBAN ",N,!
 S K="" F  S K=$O(^PERSONALITY(K)) Q:K=""  S P=$G(P)+1
 W "PERS ",P,!
 Q
