T05 ; T05 · La ventana al mundo — http:get (LAN + Jina)
 W "── T05 · La ventana al mundo ────────────────────",!
 S r=$DEVICE("http:get","http://10.0.0.10:8081/ddp/health")
 W "1) Hub por LAN: ",$E(r,1,110),!
 S r=$DEVICE("http:get","https://r.jina.ai/https://example.com","{""User-Agent"":""curl/8.5.0""}")
 I $F(r,"""ok"":true"){W "2) Internet (Jina): OK — Title",$P($P(r,"Title",2),$C(10),1),!} E {W "2) Internet (Jina): FALLO — ",$E(r,1,150),!}
 W "«El nodo mira por la ventana: el mundo responde.»,",!
 Q
