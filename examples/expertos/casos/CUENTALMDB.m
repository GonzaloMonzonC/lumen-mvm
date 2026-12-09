CUENTALMDB ; cuantos documentos mencionan LMDB
 S K="",N=0
 F  S K=$O(^RAG("doc",K)) Q:K=""  I $F($G(^RAG("doc",K,"texto")),"LMDB")>0 S N=N+1
 S ^EVO("lm")=N
 Q
