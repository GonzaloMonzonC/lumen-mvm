%WD ; %WD · Watchdog de salud (F4) — pico RSS + filas -> ^SALUD
 TS
 S ^SALUD($H,"pico_mb")=$G(^SYSINFO("pico_mb"))
 S ^SALUD($H,"filas")=$G(^SYSINFO("filas"))
 S ^SALUD($H,"nodo")=$G(^SYSINFO("nodo"))
 TC
 S F=$DEVICE("sys:top")_";"
 TS
 S dp=$P($P(F,"disk_used_pct=",2),";",1) I dp'="" S ^SALUD($H,"disco_pct")=dp
 S df=$P($P(F,"disk_free_mb=",2),";",1) I df'="" S ^SALUD($H,"disco_free_mb")=df
 S p=+$G(^SYSINFO("pico_mb"))
 I p>64 S ^SALUD($H,"alerta")="PICO ALTO: "_p_" MB"
 TC
 I dp'="" W "salud: pico ",$G(^SYSINFO("pico_mb"))," · ",$G(^SYSINFO("filas"))," filas · disco ",dp,"%",!
 I dp="" W "salud: pico ",$G(^SYSINFO("pico_mb"))," · ",$G(^SYSINFO("filas"))," filas",!
 Q
