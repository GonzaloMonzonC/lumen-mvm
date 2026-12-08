%LE5(A,B) ; lanzadera de rondas v5 (plana, sin comillas anidadas)
 ; D ^%LE5("a")        -> ancla de bandera (PAGA)
 ; D ^%LE5("m",MODELO) -> ronda de un modelo
 ; ⚠️ NO usar %F5: ese nombre YA ESTA OCUPADO por el seeder de ficcion
 ; "La Ciudad" (elenco de 32 voces). Comprobado el 25-sep: lo iba a
 ; sobrescribir. Regla: antes de crear una rutina %X, `git cat-file -e
 ; HEAD:routines/%X.m` — el repo tiene ~90 rutinas y los nombres cortos chocan.
 D ^%LV5($G(A),$G(B))
 Q
