%G ; %G — menu de utilidades MVM (estilo MSM)
 W "===== UTILIDADES MVM — ",$G(^SYSINFO("nodo"))," =====",!
 W "  %SS  estado del sistema        ->  D ^%SS",!
 W "  %GD  directorio de globals     ->  D ^%GD",!
 W "  %GL  listar un global          ->  D ^%GL(""NS"")",!
 W "  %GS  volcar global como M      ->  D ^%GS(""NS"")",!
 W "  %E   editor de lineas          ->  D ^%E(""NS"")  +  :save NS",!
 W "  %DS  sync DDP con el hub       ->  D ^%DS  ·  D ^%DS(""NS"")",!
 W "  %DM  refs DDP (montar ns)      ->  D ^%DM(""NS"")",!
 W "  %AG  agentes (nodo+eco)        ->  D ^%AG  ·  D ^%AG(""R"")",!
 W "  %NA  crear agente nativo       ->  D ^%NA(""slug"",""brief"")",!
 W "  %AV  voz prestada (hub)        ->  D ^%AV(""slug"",""mensaje"")",!
 W "  %HB  latido al hub (F4)        ->  D ^%HB",!
 W "  %SY  sync salida+cronica (F4)  ->  D ^%SY",!
 W "  %WD  watchdog salud (F4)       ->  D ^%WD",!
 W "  REPL: :help · :info · :routines · :vars · :mem",!
 W "=================================",!
 Q
