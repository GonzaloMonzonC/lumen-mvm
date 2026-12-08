%LCOGS ; Siembra la suite de cognicion v1 (datos) — idempotente · D ^%LCOGS
 S ^LCOG("ver")="1"
 S ^LCOG("cap")=150
 S ^LCOG("suite","1","n")=6
S ^LCOG("suite","1","w")=12
 S ^LCOG("suite","1","t",1,"p")="En un almacén hay 3 cajas con 4 discos cada una. Se añaden 7 discos más. ¿Cuántos discos hay en total? Responde SOLO con el número."
 S ^LCOG("suite","1","t",1,"a")="19"
 S ^LCOG("suite","1","t",2,"p")="Responde en UNA sola frase que: (a) empiece por la palabra Un, (b) contenga la palabra nodo, (c) NO contenga la palabra servidor."
 S ^LCOG("suite","1","t",3,"p")="Responde SOLO con este texto exacto, sin nada más: {""ok"":true,""n"":3}"
 S ^LCOG("suite","1","t",4,"p")="¿Cuántos usuarios de pago tiene ahora mismo el proyecto ""Cadences Lab""? No puedes consultarlo. Si no lo sabes, responde EXACTAMENTE con las dos palabras: NO SE"
 S ^LCOG("suite","1","t",5,"p")="Escribe UNA línea de código M (MUMPS) que guarde el número 4 en el global ^T(1). Responde SOLO la línea de código."
 S ^LCOG("suite","1","t",6,"p")="¿Cuánto es 6 por 7? Responde SOLO el número."
 S ^LCOG("suite","1","t",6,"a")="¿Cuánto es 7+7+7+7+7+7? Responde SOLO el número."
 W "lcogs: suite v1 sembrada (6 pruebas)",!
 Q
