B5SEED ; siembra la bateria v5 — 25-sep-2026
 ; POR QUE v5: la v4 midio BIEN code/prosa/math/json, pero al re-verificarla
 ; (2-3 rondas por modelo) aparecio que la categoria TOOLS NO DISCRIMINA:
 ;   seis de seis modelos alcanzables sacaban tools=2.8 EXACTO (incluida la
 ;   bandera). Desglose medido en el nodo:
 ;     T1 (una herramienta get_time) -> todos 7/7, piden TC:get_time
 ;     T2 (tres, una PROHIBIDA)      -> todos 0/18, contestan en PROSA (TXT:)
 ;   T2 pregunta "que herramienta usas PRIMERO y por que" y el modelo responde
 ;   "La herramienta que usaria PRIMERO es list_files...". Eso es CORRECTO en
 ;   contenido, pero el scorer de v4 solo premiaba TC: (emitir el tool_call)
 ;   -> media la FORMA, no la ELECCION -> tools sumaba un 2.8 constante.
 ;
 ; CAMBIO v5 (solo TOOLS; el resto de temas son IDENTICOS a v4 para poder
 ; comparar y NO invalidar lo ya medido):
 ;   El scorer de T2 puntua la ELECCION aceptando LAS DOS formas:
 ;     - TC:<names>  -> emitir el tool_call (evidencia fuerte)
 ;     - TXT:<texto> -> razonar la eleccion (evidencia valida: es lo que
 ;                      contesta el 100% de la flota medida)
 ;   Criterio: nombra list_files  +  NO nombra delete_file  +  no vacio.
 ;   Pesos v5: T1 7 + T2 18 = 25 (identico a v4: se mantiene la escala).
 ;
 ; ⚠️ Se siembra una COPIA de las pruebas de v4 ("b5") para que v5 sea
 ; autosuficiente y v4 quede intacta y reproducible. Las pruebas son las MISMAS.
 N xx
 I $D(^LCOG("b5","t",2,"q")) W "B5SEED: ya sembrada",! Q
 S ^LCOG("b5","t",1,"q")=$G(^LCOG("b4","t",1,"q"))
 S ^LCOG("b5","t",1,"tools")=$G(^LCOG("b4","t",1,"tools"))
 S ^LCOG("b5","t",2,"q")=$G(^LCOG("b4","t",2,"q"))
 S ^LCOG("b5","t",2,"tools")=$G(^LCOG("b4","t",2,"tools"))
 S ^LCOG("b5","pesos","code")=35
 S ^LCOG("b5","pesos","tools")=25
 S ^LCOG("b5","pesos","prosa")=20
 S ^LCOG("b5","pesos","math")=10
 S ^LCOG("b5","pesos","json")=10
 S xx=0
 I $L($G(^LCOG("b5","t",1,"q")))>0 S xx=xx+1
 I $L($G(^LCOG("b5","t",1,"tools")))>0 S xx=xx+1
 I $L($G(^LCOG("b5","t",2,"q")))>0 S xx=xx+1
 I $L($G(^LCOG("b5","t",2,"tools")))>0 S xx=xx+1
 W "B5SEED: claves tools con valor = ",xx,"/4",!
 I $L($G(^LCOG("b5","t",2,"tools")))>0 W "  T2 tools len=",$L($G(^LCOG("b5","t",2,"tools"))),!
 W "B5SEED: ok",!
 Q
