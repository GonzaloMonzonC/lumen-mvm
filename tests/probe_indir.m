S R="^KANBAN" W "A0 @R -> ",$O(@R),!
S R="^KANBAN" S k="" F  S k=$O(@R(k)) Q:k=""  W "A1 @R(k) -> k=",k,!
S R="KANBAN" S k="" F  S k=$O(^@R(k)) Q:k=""  W "A2 ^@R(k) -> k=",k,!
S k="" F  S k=$O(@("^KANBAN(k)")) Q:k=""  W "A3 @(expr) -> k=",k,!
W "B concat -> [","^"_"KANBAN"_"(x)","]",!
S R="^KANBAN(""niche_nas"")" W "C $G(@R) -> [",$G(@R),"]",!
W "D @literal -> [",@("^SYS(""NODO"")"),"]",!
S R="^SYS" W "E subs -> [",$G(@R@("NODO")),"]",!
