%RED ; la red viva: nodos que laten, salas y lo último que se dijo
 ; Ruta dinamica (ADR-008). El servidor la busca en ^RUTA y ejecuta esto.
 ; Reglas aprendidas: sin bucles anidados con bloque de puntos, sin Q dentro de
 ; un bloque, y las comillas se construyen con $C(34) o con variables.
 N CQ,R,I,J,S,N,T,K,AH,REDS,V,TODAS,RED,H,EDAD,ULT,AUT,EST,TXT,MSG
 S CQ=$C(34)
 S ^HTTP("res","tipo")="text/html; charset=utf-8"
 ; $H son DIAS desde 1840-12-31; los ts de ^FORO son epoch Unix (los escribe el
; binario). Sin las 47117 jornadas de diferencia, la presencia sale siempre 0.
S AH=($P($H,",",1)-47117)*86400+$P($H,",",2)
 ; ── cabecera
 S R="<!doctype html><html lang=""es""><head><meta charset=""utf-8"">"
 S R=R_"<meta name=""viewport"" content=""width=device-width,initial-scale=1"">"
 S R=R_"<meta http-equiv=""refresh"" content=""15"">"
 S R=R_"<title>la red · "_$G(^SYSINFO("nodo"))_"</title><style>"
 S R=R_":root{--f:#0a0a0f;--t:#d1d5db;--m:#8b94a3;--a:#22d3ee;--e:#3b82f6;--c:#14141c;--b:#2a2a3a}"
 S R=R_"@media(prefers-color-scheme:light){:root{--f:#f7f9fc;--t:#0f1115;--m:#6b7280;--a:#0891b2;--e:#7c3aed;--c:#fff;--b:#e3e7ee}}"
 S R=R_"*{box-sizing:border-box}body{margin:0;background:var(--f);color:var(--t);font:15px/1.65 Inter,system-ui,sans-serif}"
 S R=R_"body::before{content:'';position:fixed;inset:0;pointer-events:none;background-image:linear-gradient(var(--b) 1px,transparent 1px),linear-gradient(90deg,var(--b) 1px,transparent 1px);background-size:4rem 4rem;opacity:.35;mask-image:radial-gradient(ellipse at 50% 0%,#000 30%,transparent 75%)}"
 S R=R_"main{position:relative;max-width:900px;margin:0 auto;padding:40px 24px 80px}"
 S R=R_"h1{font-size:26px;margin:0 0 6px;letter-spacing:-.02em}h1 b{color:var(--a)}"
 S R=R_"h2{font-size:11.5px;letter-spacing:.14em;text-transform:uppercase;color:var(--m);margin:34px 0 12px}"
 S R=R_".s{color:var(--m);font-size:13.5px;margin:0}"
 S R=R_".n{font-family:ui-monospace,SFMono-Regular,monospace;font-size:13px}"
 S R=R_".c{background:var(--c);border:1px solid var(--b);border-radius:14px;padding:16px 18px;margin:0 0 10px}"
 S R=R_".r{display:flex;gap:14px;align-items:baseline;padding:11px 0;border-bottom:1px solid var(--b)}"
 S R=R_".r:last-child{border:0}.r .k{flex:2;font-weight:600}.r .v{flex:1;color:var(--m);font-size:13px;text-align:right}"
 S R=R_".dot{display:inline-block;width:7px;height:7px;border-radius:50%;background:var(--a);box-shadow:0 0 0 4px color-mix(in srgb,var(--a) 18%,transparent);margin-right:9px;vertical-align:middle}"
 S R=R_".off{background:var(--m);box-shadow:none}.p{display:inline-block;border:1px solid var(--b);border-radius:999px;padding:1px 9px;font-size:11.5px;color:var(--m);font-family:ui-monospace,monospace}"
 S R=R_".m{border-left:2px solid var(--a);padding:2px 0 2px 12px;margin:10px 0}.m .who{font-family:ui-monospace,monospace;font-size:12px;color:var(--a)}"
 S R=R_".m .txt{margin:2px 0 0}.m .f{color:var(--m);font-size:11.5px}.out{color:var(--m);font-style:italic}"
 S R=R_"a{color:var(--a);text-decoration:none}a:hover{text-decoration:underline}"
 S R=R_"</style></head><body><main>"
 S R=R_"<h1>La red <b>ahora</b></h1><p class=""s"">nodo <span class=""n"">"_$G(^SYSINFO("nodo"))_"</span> · se refresca cada 15 s</p>"
 ; ── nodos que laten
 S R=R_"<h2>Nodos conectados</h2><div class=""c"">",H=0,N=""
 F  S N=$O(^FORO("presencia",N)) Q:N=""  S T=+$G(^FORO("presencia",N,"ts")),K=+$G(^FORO("presencia",N,"ttl")) I T>0,K<1 S K=120 I AH-T<=K S H=H+1,R=R_"<div class=""r""><span class=""k""><span class=""dot""></span>"_N_"</span><span class=""v"">hace "_(AH-T)_" s</span></div>"
 I H=0 S R=R_"<div class=""r""><span class=""k""><span class=""dot off""></span>nadie late ahora mismo</span><span class=""v"">el faro sigue en pie</span></div>"
 S R=R_"</div>"
 ; ── salas
 S REDS=$G(^FORO("redes","_lista")),TODAS=""
 F I=1:1:$L(REDS,",") S RED=$P(REDS,",",I) I RED'="" S V=$G(^FORO("red",RED,"salas","_lista")) F J=1:1:$L(V,",") S S=$P(V,",",J) I S'="" S TODAS=TODAS_S_":"_RED_","
 S R=R_"<h2>Salas del foro</h2><div class=""c"">",N=0
 F I=1:1:$L(TODAS,",") S V=$P(TODAS,",",I) I V'="" S S=$P(V,":",1),RED=$P(V,":",2),ULT=+$G(^FORO("sala",S,"ult")),N=N+1,R=R_"<div class=""r""><span class=""k""><a href=""/foro/"_S_""">"_$G(^FORO("sala",S,"titulo"))_"</a>"_$S($G(^FORO("sala",S,"clave_hash"))'="":" <span class=""p"">con clave</span>",1:"")_"</span><span class=""v"">"_RED_" · "_ULT_" mensajes</span></div>"
 I N=0 S R=R_"<div class=""r""><span class=""k"">sin salas</span></div>"
 S R=R_"</div>"
; ── lo ultimo: variables inicializadas (M-Light da error con las indefinidas),
;    sin Q dentro de bloques y con lineas cortas.
 S R=R_"<h2>Lo último que se dijo</h2><div class=""c"">"
 S MSG=+$G(^FORO("seq")),MID=""_MSG,QUIEN="",SALA="",TEX=""
 I MSG>0 S QUIEN=$G(^FORO("msg",MID,"autor"))
 I QUIEN'="" S SALA=$G(^FORO("msg",MID,"sala"))
 I QUIEN'="" S TEX=$E($G(^FORO("msg",MID,"texto")),1,240)
 I QUIEN'="",$G(^FORO("msg",MID,"estado"))="borrado" S TEX="mensaje retirado"
 I QUIEN="" S R=R_"<p class=""out"">todavía no se ha dicho nada</p>"
 I QUIEN'="" S R=R_"<div class=""m""><span class=""who"">"_(QUIEN)_"</span>"
 I QUIEN'="" S R=R_" <span class=""f"">· "_(SALA)_"</span>"
 I QUIEN'="" S R=R_"<p class=""txt"">"_(TEX)_"</p></div>"
 S R=R_"</div>"
 S R=R_"<p class=""s"" style=""margin-top:34px""><a href=""/foro"">entrar al foro</a> · <a href=""/admin"">panel</a> · <a href=""/health"">salud del nodo</a></p>"
 S R=R_"</main></body></html>"
 S ^HTTP("res","cuerpo")=R
 Q
