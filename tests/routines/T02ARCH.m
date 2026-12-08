T02 ; T02 · La biblioteca del sótano — la PDB del nodo
 W "── T02 · La biblioteca del sótano ───────────────",!
 K ^T2
 S ^T2("capitulo",1)="El nodo guarda la memoria del ecosistema."
 S ^T2("capitulo",2)="Cada fila una piedra; cada subíndice, una puerta."
 W "Leído: ",$G(^T2("capitulo",1)),!
 S c=0,k="" F  S k=$O(^T2("capitulo",k)) Q:k=""  S c=c+1
 W "Capítulos recorridos con $O: ",c,!
 W "$D(capitulo,2) = ",$D(^T2("capitulo",2)),"   (1 = existe con valor)",!
 W "«El sótano guarda más de lo que la RAM puede soñar.»,",!
 Q
