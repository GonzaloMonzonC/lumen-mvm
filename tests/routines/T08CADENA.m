T08 ; T08 · La Cadena (idea del equipo · Poli) — ciclo completo del ecosistema
 W "── T08 · La Cadena ──────────────────────────────",!
 ; 1) el mundo entra por la ventana (Jina)
 S r=$DEVICE("http:get","https://r.jina.ai/https://example.com","{""User-Agent"":""curl/8.5.0""}")
 W "1) Jina trajo el mundo: ",$E(r,10,70),!,"…",!
 ; 2) el nodo lo interpreta (llm)
 S p="Noticias del exterior capturadas por un nodo LUMEN: "_$E(r,10,500)_"  Resume en UNA frase qué ha visto el nodo."
 S q=$DEVICE("llm:call",p,"","deepseek","deepseek-v4-flash")
 W "2) El nodo interpreta: ",q,!
 ; 3) decide y guarda (PDB), publica (DDP)
 S ^CADENA("ultima","vision")=q
 S ^CADENA("ultima","cuando")=$H
 W "3) Guardado en ^CADENA y publicado al hub:",!
 D ^%DS("CADENA","U")
 W "«No soy el que sabe: soy el que conecta.» — Poli",!
 Q
