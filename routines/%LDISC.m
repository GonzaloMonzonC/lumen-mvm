%LDISC(A) ; Lista los modelos FREE de OpenRouter → alta en ^LEVAL (task_206-bis F1)
 ; D ^%LDISC        → descubre y da de alta los nuevos
 ; D ^%LDISC(1)     → además imprime la lista completa
 ; Device: llm:free (Rust) · URL: ^CONFIG("llm_models_url") o la pública de OpenRouter
 S u=$G(^CONFIG("llm_models_url"))
 S l=$DEVICE("llm:free",u)
 I l="" W "ldisc: lista vacía",! Q
 S n=$L(l)-$L($TR(l,"|",""))+1
 S nuevos=0
 F i=1:1:n D
 . S m=$P(l,"|",i)
 . S nw=0
 . I m'="",$D(^LEVAL("cand",m))=0 S nw=1
 . I nw=1 S ^LEVAL("cand",m,"visto")=$P($H,",",1),^LEVAL("cand",m,"estado")="pendiente",^LEVAL("cand",m,"prov")="openrouter",nuevos=nuevos+1
 ; --- fuente 2 (F4.2): tiers de Tom/Workers AI (si ^PROV(2) es tipo tom) ---
 S ntier=0
 I $P($G(^PROV(2)),";",4)="tom" S ntier=4
 F tj=1:1:ntier D
 . S tm="tom/"_$P("FAST|CHEAP|GRANITE|QWEN","|",tj)
 . S nw2=0
 . I $D(^LEVAL("cand",tm))=0 S nw2=1
 . I nw2=1 S ^LEVAL("cand",tm,"visto")=$P($H,",",1),^LEVAL("cand",tm,"estado")="pendiente",^LEVAL("cand",tm,"prov")="tom",nuevos=nuevos+1
 W "ldisc: ",n," free · ",nuevos," nuevos → ^LEVAL",!
 I $G(A)=1 W "  ",$TR(l,"|",$C(10)),!
 Q
