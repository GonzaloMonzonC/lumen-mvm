%COGEV ; Estado para el pipeline de auto-mejora (SOLO lectura) — D ^%COGEV
 S v=$G(^LCOG("ver"))
 W "VER ",v,!
 W "N ",+$G(^LCOG("suite",v,"n")),!
 S k="" F  S k=$O(^LLMFREE(k)) Q:k=""  S mm=$G(^LLMFREE(k)) W "CH ",mm," ",+$G(^LCOG("res",v,mm,"sc"))," ",+$G(^LEVAL("cand",mm,"latn")),!
 Q
