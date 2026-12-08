%TMIN(A) ; test minimo EXACTO del test del motor: F var=1:1:n D con device+marcado
 K ^CT
 S ^CT=0
 F i=1:1:3 D
 . S r=$DEVICE("llm:call","ok","","openrouter","inclusionai/ling-3.0-flash-sante:free")
 . S ^CT=^CT+1
 W "CT=",^CT,!
 Q
