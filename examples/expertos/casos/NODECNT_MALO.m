NODECNT_MALO ; tal como lo genero Maat el 9-dic-2026 — cuenta subindices, no docs
 N COUNT,SET
 S COUNT=0,SET=""
 F  S SET=$O(^RAG(SET)) Q:SET=""  S COUNT=COUNT+1
 S ^EVO("res")=COUNT
 Q
