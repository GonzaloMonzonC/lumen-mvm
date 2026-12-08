%GD ; %GD — directorio de globals (namespaces + rutinas)
 W "GLOBAL DIRECTORY — ",$G(^SYSINFO("nodo")),!
 W "----------------------------------",!
 S t=0,k="" F  S k=$O(^SYSINFO("ns",k)) Q:k=""  S c=+$G(^SYSINFO("ns",k)) S t=t+c W "  * ",k," = ",c," entradas",!
 W "----------------------------------",!
 W "TOTAL: ",t," entradas",!
 W "RUTINAS: "
 S k="" F  S k=$O(^SYSINFO("rtn",k)) Q:k=""  W k,"(",$G(^SYSINFO("rtn",k)),") "
 W !
 Q
