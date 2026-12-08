%LSV4 ; lista los scores v4 guardados por modelo
 S k=""
 F  S k=$O(^LCOG("v4",k)) Q:k=""  D
 . W k," | global=",$G(^LCOG("v4",k,"global"))," code=",$G(^LCOG("v4",k,"code"))," tools=",$G(^LCOG("v4",k,"tools"))," prosa=",$G(^LCOG("v4",k,"prosa"))," math=",$G(^LCOG("v4",k,"math"))," json=",$G(^LCOG("v4",k,"json")),!
 W "---FIN---",!
 Q
