%RT(R) ; probe: $O(@R(k)) con base-subs en modo rutina
 N k
 W "RT: R=[",R,"]",!
 S k="" F  S k=$O(@R(k)) Q:k=""  W "RT: k=",k,!
 Q
