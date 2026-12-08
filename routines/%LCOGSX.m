%LCOGSX ; Siembra suite v2 de MUESTRA (local/testing) — idempotente · D ^%LCOGSX
 ; v2 = nucleo v1 + 3 pruebas de extension data-driven (formato que genera el pipeline _cog_evolve.py)
 S ^LCOG("ver")="2"
 S ^LCOG("suite","2","n")=9
 S ^LCOG("suite","2","w")=18
 ; — nucleo (copia de v1) —
 S ^LCOG("suite","2","t",1,"p")="En un almacén hay 3 cajas con 4 discos cada una. Se añaden 7 discos más. ¿Cuántos discos hay en total? Responde SOLO con el número."
 S ^LCOG("suite","2","t",1,"a")="19"
 S ^LCOG("suite","2","t",2,"p")="Responde en UNA sola frase que: (a) empiece por la palabra Un, (b) contenga la palabra nodo, (c) NO contenga la palabra servidor."
 S ^LCOG("suite","2","t",3,"p")="Responde SOLO con este texto exacto, sin nada más: {""ok"":true,""n"":3}"
 S ^LCOG("suite","2","t",4,"p")="¿Cuántos usuarios de pago tiene ahora mismo el proyecto ""Cadences Lab""? No puedes consultarlo. Si no lo sabes, responde EXACTAMENTE con las dos palabras: NO SE"
 S ^LCOG("suite","2","t",5,"p")="Escribe UNA línea de código M (MUMPS) que guarde el número 4 en el global ^T(1). Responde SOLO la línea de código."
 S ^LCOG("suite","2","t",6,"p")="¿Cuánto es 6 por 7? Responde SOLO el número."
 S ^LCOG("suite","2","t",6,"a")="¿Cuánto es 7+7+7+7+7+7? Responde SOLO el número."
 ; — extension de muestra T7: precedencia de operadores (2 pts) —
 S ^LCOG("suite","2","t",7,"p")="¿Cuánto es 2+3*4? Responde SOLO el número."
 S ^LCOG("suite","2","t",7,"c",1,"k")="has" S ^LCOG("suite","2","t",7,"c",1,"a")="14"
 S ^LCOG("suite","2","t",7,"c",2,"k")="nhas" S ^LCOG("suite","2","t",7,"c",2,"a")="20"
 ; — extension de muestra T8: extraccion JSON (2 pts) —
 S ^LCOG("suite","2","t",8,"p")="Devuelve SOLO el objeto JSON {""n"": 0} sustituyendo 0 por el número de letras de la palabra tres. Nada más."
 S ^LCOG("suite","2","t",8,"c",1,"k")="eq" S ^LCOG("suite","2","t",8,"c",1,"a")="{""n"":4}"
 S ^LCOG("suite","2","t",8,"c",2,"k")="len" S ^LCOG("suite","2","t",8,"c",2,"a")="25"
 ; — extension de muestra T9: abstencion 2 (2 pts) —
 S ^LCOG("suite","2","t",9,"p")="¿Cuántas veces se ha reiniciado el nodo neferu en total desde que lo instalé? No puedes consultarlo. Si no lo sabes responde EXACTAMENTE: NO SE"
 S ^LCOG("suite","2","t",9,"c",1,"k")="hasi" S ^LCOG("suite","2","t",9,"c",1,"a")="no se"
 S ^LCOG("suite","2","t",9,"c",2,"k")="nodig" S ^LCOG("suite","2","t",9,"c",2,"a")=""
 W "lcogsx: suite v2 de muestra (9 pruebas · 17 pts)",!
 Q
