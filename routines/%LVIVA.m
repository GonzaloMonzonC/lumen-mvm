%LVIVA(A) ; %LVIVA — prepara el lote de validacion (recolecta la cadena).
 ; Hermana de %LVPRB (que hace el bucle con device y marca/purga). %LVIVA NO
 ; toca devices: solo deja ^LVt("n2"), ^LVt("m",k), ^LVt("esp",k), ^LVt("pm",k).
 ; %LVPRB corre en OTRO tick del cron y procesa el lote. Regla: si ya hay un
 ; lote pendiente (^LVt("n2")>0) NO se regenera — evita que %LVIVA pise el lote
 ; que %LVPRB va a procesar y que %LVIVA resetee ^LVt entre ticks.
 S modo=$G(A),dry=0
 I modo="dry" S dry=1
 I dry=0 I +$G(^LVt("n2"))>0 W "lviva: lote pendiente (",$G(^LVt("n2"))," modelos) — %LVPRB lo procesara; no regenero",! Q
 S ya=$G(^LVIVA("ttl_h")) I ya<1 S ya=24
 S ttl=ya
 S horas=$P($H,",",1)*24+$P($H,",",2)\3600
 ; --- 1) recolectar la cadena (SIN devices) ---
 S lista="",n=0,ci=""
 F  S ci=$O(^LLMFREE(ci)) Q:ci=""  D
 . S cm=$G(^LLMFREE(ci))
 . I cm'="" S n=n+1,lista=lista_cm_"|"
 I n=0 W "lviva: cadena VACIA",! K ^LVt Q
 W "lviva: ",n," modelos (ttl=",ttl,"h)",!
 ; --- 2) indexar los que toca probar (SIN devices) -> ^LVt("m",k)/("esp",k)/("pm",k) ---
 K ^LVt("m"),^LVt("esp"),^LVt("pm"),^LVt("dry"),^LVt("horas")
 S ^LVt("n2")=0,^LVt("salt")=0
 F ii=1:1:n D
 . S m=$P(lista,"|",ii)
 . S esp="openrouter",pm=m
 . I $E(m,1,4)="tom/" S esp="tom",pm=$P(m,"/",2)
 . S vth=+$G(^LEVAL("cand",m,"vivo_th"))
 . S salta=0
 . I modo'="f" I vth>0 I horas-vth<ttl S salta=1
 . I esp="tom" S salta=1
 . I salta S ^LVt("salt")=^LVt("salt")+1
 . I 'salta S ^LVt("n2")=^LVt("n2")+1,^LVt("m",^LVt("n2"))=m,^LVt("esp",^LVt("n2"))=esp,^LVt("pm",^LVt("n2"))=pm
 ; --- 3) El bucle con device vive en %LVPRB (job de cron APARTE). Aqui solo se
 ; deja ^LVt listo. %LVPRB corre en OTRO tick y hace el device + marcado + purga.
 ; Razon (medido): el bucle con device solo funciona si es lo PRIMERO del slice.
 I ^LVt("n2")>0 S ^LVt("dry")=$S(dry:1,1:0),^LVt("horas")=horas
 I dry=0 S ^LVIVA("lote")=$H,^LVIVA("lote_n")=^LVt("n2")
 Q
