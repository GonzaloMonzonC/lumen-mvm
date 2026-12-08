CHK ; ver que quedo en ^LEVAL tras lviva
 W "=== estados de los candidatos (los 10 de la cadena) ===",!
 N k S k=0 F  S k=k+1 Q:k>10  D
 . S m=""
 . ; leer la cadena
 W "---"
 S ci="" F  S ci=$O(^LLMFREE(ci)) Q:ci=""  W "  ",ci,": ",$G(^LLMFREE(ci)),"  estado=",$G(^LEVAL("cand",$G(^LLMFREE(ci)),"estado")),"  vivo=",$G(^LEVAL("cand",$G(^LLMFREE(ci)),"vivo")),!
 W "=== pins actuales ===",!
 S pi="" F  S pi=$O(^LEVAL("pref",pi)) Q:pi=""  W "  pin ",pi,": ",$G(^LEVAL("pref",pi)),!
 W "=== ultimo lviva ===",!
 W "  ultimo=",$G(^LVIVA("ultimo")),"  vivos=",$G(^LVIVA("ultimo_vivos")),"  muertos=",$G(^LVIVA("ultimo_muertos")),!
 Q
