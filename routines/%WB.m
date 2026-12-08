%WB(Q) ; %WB v2.1 · BUSCAR en la web (Bing; respaldo DDG lite) -> ^WEB("ultimos",1..N)
 ; uso: D ^%WB("consulta")
 ; v2 (18-sep): DDG lite sirve página VACÍA a clientes automáticos desde nuestra
 ; IP (también desde el taller). Bing responde con hrefs directos (sin ck/a).
 ; v2.1 (18-sep): SANEA la consulta a ASCII antes del fetch (tildes/¿¡«» →
 ;   equivalentes o fuera): http:get con URL no-ASCII «funciona» pero sin el
 ;   dato (0 resultados — cazado en vivo con la propuesta de David).
 ; Reglas M-Light (18-sep): $P para parsear ($F=bytes vs $E=chars) · sin G
 ; adelantado · sin Q en bucles · condiciones simples (las cadenas largas con
 ; varios I se rompen) · D a etiquetas en líneas incondicionales.
 I $G(Q)="" W "uso: D ^%WB(""consulta"")",! Q
 S bs=$C(92),qt=$C(34)
 S hdr="{""User-Agent"":""Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1"",""Accept-Language"":""es-ES,es;q=0.9""}"
 S Qs=$TR(Q,"áéíóúüñÁÉÍÓÚÑçÇ¿¡«»","aeiouunAEIOUNcC?!()")
 K ^WEB("ultimos")
 S ^WEB("ultima","q")=Q,^WEB("ultima","cuando")=$H,n=0
 ; --- 1) Bing ---
 S r=$DEVICE("http:get","https://www.bing.com/search?q="_$TR(Qs," ","+"),hdr)
 D PARSE^%WB
 I n>0 S ^WEB("ultima","motor")="bing" W "fuente: bing",! Q
 ; --- 2) DDG lite (respaldo) ---
 S r=$DEVICE("http:get","https://lite.duckduckgo.com/lite/?q="_$TR(Qs," ","+"),hdr)
 S c2=0,p=0
 F i=1:1:300  S p=$F(r,"href=",$S(i=1:1,1:$S(p>0:p,1:99999999)))  I p>0 S c2=c2+1
 S w=1
 F i=2:1:(c2+1)  S u=$P(r,"href=",i)  D CHK^%WB
 I n>0 S ^WEB("ultima","motor")="ddg" W "fuente: ddg",! Q
 W "busqueda: 0 resultados",!
 Q
PARSE ; URLs de la respuesta bing
 I $F(r,"""ok"":true")=0 Q
 S c=0,p=0
 F i=1:1:400  S p=$F(r,"https://",$S(i=1:1,1:$S(p>0:p,1:99999999)))  I p>0 S c=c+1
 I c=0 Q
 S w=0
 F i=2:1:(c+1)  S u=$P(r,"https://",i)  D CHK^%WB
 Q
CHK ; revisa la pieza u y la registra si vale (w=0 bing, w=1 ddg)
 I w=0 S u="https://"_u
 I w>0 S u=$P($P(u,bs,2),qt,2)
 S u=$P(u,bs,1),u=$P(u,qt,1),u=$P(u," ",1),u=$P(u,$C(9),1),u=$P(u,"<",1),u=$P(u,">",1)
 I $L(u)<9 Q
 I $L(u)>219 Q
 I $F(u,"://")=0 Q
 I $F(u,"bing.com")>0 Q
 I $F(u,"microsoft")>0 Q
 I $F(u,"msn.com")>0 Q
 I $F(u,"live.com")>0 Q
 I $F(u,"go.micro")>0 Q
 I $F(u,"duckduckgo")>0 Q
 I $E(u,$L(u))="." Q
 I $F($P(u,"/",3),".")=0 Q
 I $P(u,"/",3)=$P($G(prev),"/",3) Q
 I u=$G(prev) Q
 S prev=u,n=n+1,^WEB("ultimos",n)=u W n,". ",u,!
 Q
