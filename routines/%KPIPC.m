%KPIPC ; KPI escaneo PC-PDB (comparativa SQLite vs LMDB) — 22-sep-2026
 ; cuenta hijos de las dos namespaces grandes; el tiempo lo da [completed · N ms]
 S N=0,K="" F  S K=$O(^CHANGES(K)) Q:K=""  S N=N+1
 W "CHANGES ",N,!
 S M=0,K="" F  S K=$O(^HISTORY(K)) Q:K=""  S M=M+1
 W "HISTORY ",M,!
 S P=0,K="" F  S K=$O(^PERSONALITY(K)) Q:K=""  S P=P+1
 W "PERSONALITY ",P,!
 Q
