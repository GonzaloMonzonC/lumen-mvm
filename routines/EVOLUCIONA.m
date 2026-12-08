EVOLUCIONA ; El nodo PROPONE una rutina M con su propio LLM. NO la ejecuta ni la promueve.
 ;
 ; Entrada:  ^EVO("objetivo")   texto de lo que se quiere
 ; Salida:   ^EVO("prop",<objetivo>,"fuente"|"modelo"|"ts"|"estado")
 ;
 ; ⚠️ IDEMPOTENCIA (hallazgo 7-dic-2026, medido): `llm:call` CEDE y el MVM
 ; REEJECUTA el programa completo de 1 a 3 veces (se veía "R>[] R>[] R>[hola]").
 ; Por eso el id de la propuesta es el propio objetivo: si el cuerpo se repite,
 ; reescribe la MISMA clave con el MISMO valor y no duplica nada.
 ; Y nunca se guarda una fuente vacía (el primer pase suele venir vacío).
 ;
 ; La promoción es un acto aparte y explícito: copiar la fuente a ^RUTINAS.
 ; ⚠️ SIN `N` (NEW) a propósito: cuando `llm:call` cede, el MVM reanuda y las
 ; locales creadas con NEW quedan indefinidas → "undefined variable". Las
 ; rutinas de producción que llaman al LLM (%DIAG, %ARB) tampoco lo usan.
 S obj=$G(^EVO("objetivo"))
 I obj="" W "sin objetivo: S ^EVO(""objetivo"")=""...""",! Q
 ; Proveedor y modelo por configuración: cada nodo usa SU cadena (el NAS tiene
 ; free+ds; el Asus solo free).
 S prov=$G(^CONFIG("evo_provider"),"deepseek")
 S mod=$G(^CONFIG("evo_model"),"deepseek-flash")
 ;
 S sys="Eres programador de M (MUMPS/M-Light). Devuelve SOLO codigo M, sin explicaciones ni vallas de codigo. La primera linea debe ser MCPG_GEN ; y una descripcion corta. Puedes usar globales de la PDB y, si hace falta, $DEVICE(""llm:call"",prompt,system,provider,model). NO uses http. NO escribas en ^CONFIG, ^SYS, ^FLOTA ni ^NODOS. Termina con Q. IMPORTANTE: tu rutina se puede REEJECUTAR si usa devices que ceden; escribela IDEMPOTENTE (que repetirla no duplique datos)."
 S pr="Escribe la rutina M MCPG_GEN que haga esto: "_obj
 ;
 W "generando con el LLM del nodo...",!
 S r=$DEVICE("llm:call",pr,sys,prov,mod)
 ; El device devuelve el ERROR como texto que empieza por "!" (convención MVM).
 ; Sin este filtro se guardaba un mensaje de fallo como si fuera una propuesta.
 I $E(r,1)="!" W "el LLM devolvio error: ",r,! Q
 I $F(r,"MCPG_GEN")=0 W "la respuesta no contiene la rutina MCPG_GEN",! Q
 I r="" Q
 ;
 S id=obj
 S ^EVO("prop",id,"fuente")=r
 S ^EVO("prop",id,"objetivo")=obj
 S ^EVO("prop",id,"modelo")="deepseek-flash"
 S ^EVO("prop",id,"ts")=$H
 S ^EVO("prop",id,"estado")="propuesta"
 ;
 W "propuesta: ^EVO(""prop"",""",id,""")",!
 W "lineas=",$L(r,$C(10)),!
 Q
