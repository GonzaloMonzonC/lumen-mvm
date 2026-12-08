T10 ; T10 · La Herencia (idea del equipo · Zalo) — el nodo sella su memoria
 W "── T10 · La Herencia (sello) ────────────────────",!
 S ^HERENCIA("vida",1)="El nodo estuvo aquí."
 S ^HERENCIA("vida",2)=$H
 S ^HERENCIA("vida",3)=$G(^SYSINFO("nodo"))
 W "Memoria sellada en ^HERENCIA (",$G(^HERENCIA("vida",2)),").",!
 W "«LUMEN no olvida aunque su casa duerma.» — Zalo",!
 Q
T10V ; verificación desde un PROCESO NUEVO (simula reinicio del nodo)
 W "── T10 · Herencia verificada en proceso nuevo ───",!
 W "Sigue aquí: ",$G(^HERENCIA("vida",1)),!
 W "Sellada el: ",$G(^HERENCIA("vida",2)),"  ·  por: ",$G(^HERENCIA("vida",3)),!
 W "La herencia persiste en la PDB del nodo.",!
 Q
