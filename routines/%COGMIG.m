%COGMIG ; Migra ^LCOG de version numerica 1 -> string "1" (una vez, 21-sep-2026)
 ; res: valor directo de cada modelo (sc/dia) + subarbol T1..T6 (p/d)
 S mk="" F  S mk=$O(^LCOG("res",1,mk)) Q:mk=""  D
 . S ^LCOG("res","1",mk)=$G(^LCOG("res",1,mk))
 . S j="" F  S j=$O(^LCOG("res",1,mk,j)) Q:j=""  D
 . . S ^LCOG("res","1",mk,j)=$G(^LCOG("res",1,mk,j))
 . . S z="" F  S z=$O(^LCOG("res",1,mk,j,z)) Q:z=""  S ^LCOG("res","1",mk,j,z)=^LCOG("res",1,mk,j,z)
 ; hist: modelo/dia
 S mk="" F  S mk=$O(^LCOG("hist",1,mk)) Q:mk=""  D
 . S dd="" F  S dd=$O(^LCOG("hist",1,mk,dd)) Q:dd=""  S ^LCOG("hist","1",mk,dd)=^LCOG("hist",1,mk,dd)
 ; anc
 S j="" F  S j=$O(^LCOG("anc",1,j)) Q:j=""  S ^LCOG("anc","1",j)=^LCOG("anc",1,j)
 W "cogmig: ok",!
 Q
