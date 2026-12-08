 ; %ERRLLM — clasifica la respuesta de un llm:call (muerte de modelo vs temporal)
 ; (07-oct-2026, bug 404 de neferu: la cadena probaba modelos muertos y gastaba
 ;  pacing + llamadas. Este clasificador distingue "el modelo ya no existe/esta
 ;  retirado" (DESCARTAR) de "rate-limit / saturado" (NO descartar, reintentar).
 ;
 ; Firma real medida contra OpenRouter (07-oct-2026):
 ;   404 -> LLM_ERROR: API error 404: {"error":{"message":"This model is
 ;           unavailable for free. The paid version is available now..."}}
 ;   400 -> LLM_ERROR: API error 400: {"error":{"message":"<id> is not a valid model ID"}}
 ;   429 -> LLM_ERROR: API error 429: ...   (rate-limit, TEMPORAL)
 ;   OK  -> texto normal, NO empieza por LLM_ERROR ni HTTP
 ;
 ; Uso:
 ;   S c=$$CLASE^%ERRLLM(RESP)    ; 0=ok 1=muerto(404) 2=invalido(400) 3=temporal 9=?
 ;   I $$MUERTO^%ERRLLM(RESP) D ...marcar descartado...
 ; Reglas M-Light: sin `Q` dentro de dots (Q=break); aqui no hay dots.
 ; Parseo con $F (buscar substring), NO con $P 2-arg: en M-Light $P/$L de 2
 ; argumentos tienen semantica distinta y `+$P(...)` sobre un error daba basura.
 ; El label contenedor se OMITE: M-Light confunde `$$^%X` con label = fichero.
CLASE(RESP) ; clase del error de un llm:call
 N r
 S r=$G(RESP)
 I r="" Q 3
 I $E(r,1,9)'="LLM_ERROR",$E(r,1,4)'="HTTP" Q 0
 I $F(r,"API error 404")>0 Q 1
 I $F(r,"API error 400")>0 Q 2
 I $F(r,"API error 402")>0 Q 1
 I $F(r,"API error 429")>0 Q 3
 I $F(r,"API error 403")>0 Q 3
 I $F(r,"API error 5")>0 Q 3
 Q 9
 ;
MUERTO(RESP) ; 1 si el modelo esta MUERTO (404/400/402) -> descartar
 N c
 S c=$$CLASE^%ERRLLM(RESP)
 I c=1 Q 1
 I c=2 Q 1
 Q 0
