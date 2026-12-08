%LVPRB ; %LVPRB — bucle de validacion con device (AISLADO en su propia rutina).
 ; Corre como JOB DEL CRON aparte, DESPUES de %LVIVA (que dejo ^LVt listo).
 ; Razon (medido 07-oct-2026): el bucle con $DEVICE solo funciona si es lo
 ; PRIMERO que corre en el slice. Llamado con `D ^%LVPRB` desde %LVIVA hereda
 ; el estado de slices de %LVIVA y el marcado NO ocurre. Como job propio, si.
 ;
 ; Lee de ^LVt: n2, m(k), esp(k), pm(k), horas, dry. Marca ^LEVAL, purga pins.
 ;
 I +$G(^LVt("n2"))<1 W "lvprb: sin lote en ^LVt (ejecuta %LVIVA antes)",! Q
 S dry=+$G(^LVt("dry"))
 K ^LVTOT S ^LVTOT("vivos")=0,^LVTOT("muertos")=0
 F kk=1:1:^LVt("n2") D
 . S m=$G(^LVt("m",kk))
 . I m="" Q
 . S r=$DEVICE("llm:call","ok","",$G(^LVt("esp",kk)),$G(^LVt("pm",kk)))
 . S c=0 I $E(r,1,9)="LLM_ERROR"!($E(r,1,4)="HTTP") S c=9 I $F(r,"API error 404")>0 S c=1 I $F(r,"API error 400")>0 S c=2 I $F(r,"API error 402")>0 S c=1 I $F(r,"API error 429")>0 S c=3 I $F(r,"API error 5")>0 S c=3 I r="" S c=3
 . I 'dry S ^LEVAL("cand",m,"vivo_t")=$H,^LEVAL("cand",m,"vivo_th")=+$G(^LVt("horas"))
 . I c=0 S ^LEVAL("cand",m,"vivo")=1,^ROUTER("stats",m,"vivo")=1,^LVTOT("vivos")=^LVTOT("vivos")+1
 . I c=0,'dry I $G(^LEVAL("cand",m,"estado"))="descartado" S ^LEVAL("cand",m,"estado")="pendiente" W "  + REVIVE ",m,!
 . I c=1!(c=2) S ^LEVAL("cand",m,"estado")="descartado",^LEVAL("cand",m,"muerto")=$H,^LEVAL("cand",m,"muerto_motivo")=$E(r,1,100) S ^ROUTER("stats",m,"vivo")=0,^LVTOT("muertos")=^LVTOT("muertos")+1 W "  X MUERTO ",m,!
 W "lvprb: vivos=",^LVTOT("vivos")," muertos=",^LVTOT("muertos")," probes=",^LVt("n2"),!
 ; --- purga de pins muertos (si un pin apunta a un modelo descartado, fuera) ---
 S pi="",np=0
 F  S pi=$O(^LEVAL("pref",pi)) Q:pi=""  D
 . S pmm=$G(^LEVAL("pref",pi))
 . I pmm'="" I $G(^LEVAL("cand",pmm,"estado"))="descartado" K ^LEVAL("pref",pi) S np=np+1 W "  pin ",pi," PURGADO (",pmm," muerto)",!
 I np>0 W "lvprb: ",np," pin(es) purgado(s)",!
 S ^LVIVA("ultimo")=$H,^LVIVA("ultimo_vivos")=^LVTOT("vivos"),^LVIVA("ultimo_muertos")=^LVTOT("muertos")
 K ^LVt,^LVTOT
 Q
