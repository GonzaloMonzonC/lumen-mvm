MAXLEN ; longitud del texto mas largo del corpus
 S K="",MX=0
 F  S K=$O(^RAG("doc",K)) Q:K=""  S T=$G(^RAG("doc",K,"texto")) I $L(T)>MX S MX=$L(T)
 S ^EVO("mx")=MX
 Q
