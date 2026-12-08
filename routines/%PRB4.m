%PRB4 ; replica del parse de %ME con fix $E(v,1,1) (18-sep) — D ^%PRB4
 S hdr="{""User-Agent"":""Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1"",""Accept-Language"":""es-ES,es;q=0.9""}"
 S r=$DEVICE("http:get","https://libros.cadenceslab.com/modelos-free/cadena.json",hdr)
 S pos=$F(r,"cadena_pipe") W "pos=",pos,!
 S v=$E(r,pos,$L(r)),c=$F(v,":") W "c=",c,!
 S v=$E(v,c,$L(v))
 I $E(v,1,1)=$C(92) S v=$E(v,2,$L(v))
 I $E(v,1,1)=$C(34) S v=$E(v,2,$L(v))
 S lista=$P(v,$C(92),1)
 W "lista=[",$E(lista,1,130),"]",!
 S n=$L(lista)-$L($TR(lista,"|",""))+1 W "n=",n,!
 W "modelo1=[",$P(lista,"|",1),"] modelo7=[",$P(lista,"|",7),"]",!
 Q
