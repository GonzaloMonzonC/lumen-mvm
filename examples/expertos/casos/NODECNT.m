NODECNT ; version CORRECTA: recorre los documentos de ^RAG("doc",id)
 S ID="",N=0
 F  S ID=$O(^RAG("doc",ID)) Q:ID=""  S N=N+1
 S ^EVO("res")=N
 Q
