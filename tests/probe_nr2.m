%NR2(N) ; probe: loop con recursion dentro
 N k
 S k="" F  S k=$O(^KANBAN("niche_nas","task","t1",k)) Q:k=""  D
 . W "NR2 N=",N," k=",k,!
 . I N=0 D %NR2^PROBE_NR2(1)
 Q
