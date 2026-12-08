%SS ; %SS · SYSTEM STATUS del nodo (estilo MSM — vista top) · D ^%SS
 ; Fuentes: $DEVICE("sys:top") (proceso/OS) + globals del nodo.
 N F,K,N,NR,NA,NE,SK,PK,CK,CK2,JK,JJ
 S F=$DEVICE("sys:top")_";"
 W "─────────── %SS · SYSTEM STATUS ───────────",!
 W "NODO ..... ",$G(^SYSINFO("nodo"))," · v",$G(^SYSINFO("version")),!
 W "HORA ..... ",$H,"   arranque: ",$G(^SYSINFO("arranque")),!
 W "-- PROCESO (top) --",!
 W "  pid ....... ",$$V^%SS("pid"),"   uptime: ",$$V^%SS("uptime_s")," s",!
 W "  RSS ....... ",$$V^%SS("rss_kb")," KB   pico: ",$$V^%SS("hwm_kb")," KB (",$G(^SYSINFO("pico_mb")),")",!
 W "  CPU ....... ",$$V^%SS("cpu_pct")," % (media desde arranque)   ticks: ",$$V^%SS("cpu_ticks"),!
 W "  threads ... ",$$V^%SS("threads"),"   fds: ",$$V^%SS("fds"),!
 W "-- SISTEMA --",!
 W "  RAM ....... ",$$V^%SS("mem_avail_kb")," KB libres de ",$$V^%SS("mem_total_kb")," KB",!
 W "  load ...... ",$$V^%SS("load1")," ",$$V^%SS("load5")," ",$$V^%SS("load15"),!
 W "-- NAS --",!
 W "  disco ..... ",$$V^%SS("disk_free_mb")," MB libres de ",$$V^%SS("disk_total_mb")," MB (",$$V^%SS("disk_used_pct"),"% usado) ",$$V^%SS("disk_path"),!
 W "-- PDB --",!
 W "  base ...... ",$G(^SYSINFO("pdb")),"   filas: ",$G(^SYSINFO("filas")),!
 S N=0,K="" F  S K=$O(^SYSINFO("ns",K)) Q:K=""  S N=N+1
 S NR=0,K="" F  S K=$O(^SYSINFO("rtn",K)) Q:K=""  S NR=NR+1
 W "  ns/rtn .... ",N," ns · ",NR," rutinas",!
 W "-- JOBS DEL NODO (programados) --",!
 S SK="" F  S PK=SK,SK=$O(^SALUD(SK)) Q:SK=""
 W "  salud %WD . pico ",$G(^SALUD(PK,"pico_mb"))," · filas ",$G(^SALUD(PK,"filas")),!
 S CK="" F  S CK2=CK,CK=$O(^CRONICA(CK)) Q:CK=""
 I CK2="" W "  cronica %SY . (vacia)",!
 I CK2'="" W "  cronica %SY ultima @",CK2,!
 W "  latido %HB  ",$G(^TNODO("corazon","latido"))," -> hub",!
W "-- CRON (interno) --",!
I $D(^CRONX("tick")) W "  runner .... activo @",^CRONX("tick")," (",$G(^CRONX("modo")),")",!
E  W "  runner .... sin arrancar · mvm-nas --cron",!
S JK=0,JJ="" F  S JJ=$O(^CRON(JJ)) Q:JJ=""  S JK=JK+1
W "  jobs ...... ",JK," en ^CRON (D ^%CRON para la lista)",!
 W "-- DDP --",!
 W "  peer ...... ",$G(^CONFIG("ddp_peer")),!
 W "-- LLM / ROUTER --",!
 W "  gratis .... ok=",$G(^ROUTER("stats","free","ok"))," fail=",$G(^ROUTER("stats","free","fail")),"   modelo: ",$G(^LLMFREE(1)),!
 W "-- AGENTES --",!
 S NA=0,K="" F  S K=$O(^AGENTES("routing",K)) Q:K=""  I $G(^AGENTES("routing",K))="local" S NA=NA+1
 S K="" F  S K=$O(^AGENTES("routing",K)) Q:K=""  I $G(^AGENTES("routing",K))="nodo" S NA=NA+1
 S NE=0,K="" F  S K=$O(^AGENTES("routing",K)) Q:K=""  I $G(^AGENTES("routing",K))'="local",$G(^AGENTES("routing",K))'="nodo" S NE=NE+1
 W "  en el nodo ",NA," · otras MVM ",NE," · D ^%AG para la lista",!
 W "───── /top en el chat = esta vista viva (2 s) ─────",!
 Q
V(K) ; valor de "k=" dentro de F (formato k=v;k=v;…); "n/d" si no está
 N T S T=$G(F) I $P(T,K_"=",1)=T Q "n/d"
 S T=$P(T,K_"=",2) Q $P(T,";",1)
