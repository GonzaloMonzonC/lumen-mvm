%NR(N) ; probe: NEW con recursion
 N k
 S k=1
 I N>0 D %NR^PROBE_NR(N-1)
 W "NR N=",N," k=[",k,"]",!
 Q
