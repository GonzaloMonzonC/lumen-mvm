%ADMIN ; panel del foro, servido por el propio nodo
 ; Ruta dinamica: el servidor la busca en ^RUTA y ejecuta esto. Devuelve HTML en
 ; ^HTTP("res","cuerpo"). Sin recompilar nada.
 ; NOTA: sin bucles anidados con bloque de puntos (el parser se atraganta) y sin
 ; Q dentro de un bloque: todo va en linea o con I.
 N R,REDS,V,I,J,RED,S,T,K,N,H,AH,ULT,TODAS
 S ^HTTP("res","tipo")="text/html; charset=utf-8"
 S R="<!doctype html><html lang=""es""><meta charset=""utf-8""><title>panel</title>"
 S R=R_"<style>body{margin:0;background:#f7f9fc;color:#0f1115;font:15.5px/1.6 Inter,system-ui,sans-serif}"
 S R=R_"header{background:#fff;border-bottom:1px solid #e3e7ee;padding:16px 24px}h1{margin:0;font-size:18px}"
 S R=R_"main{max-width:820px;margin:0 auto;padding:26px 24px}h2{font-size:12px;letter-spacing:.1em;text-transform:uppercase;color:#8b94a3;margin:26px 0 10px}"
 S R=R_".f{display:flex;gap:12px;padding:9px 0;border-bottom:1px solid #eef1f6}.f span{flex:1}"
 S R=R_".f b{flex:2;font-weight:600}.n{font-family:ui-monospace,monospace;color:#37424f}"
 S R=R_".p{display:inline-block;background:#e0f5fa;color:#0e7490;border-radius:999px;padding:1px 8px;font-size:11.5px}"
 S R=R_"a{color:#0891b2;text-decoration:none}.v{color:#8b94a3;font-style:italic}</style>"
 S R=R_"<header><h1>panel del foro · "_$G(^SYSINFO("nodo"))_"</h1></header><main>"
 ; ── presencia
 S R=R_"<h2>Ahora en la red</h2>",AH=$P($H,",",1)*86400+$P($H,",",2),N="",H=0
 F  S N=$O(^FORO("presencia",N)) Q:N=""  S T=+$G(^FORO("presencia",N,"ts")),K=+$G(^FORO("presencia",N,"ttl")) I T>0,K<1 S K=120 I AH-T<=K S H=H+1,R=R_"<div>· <span class=""n"">"_N_"</span> <span class=""p"">hace "_(AH-T)_" s</span></div>"
 I H=0 S R=R_"<div class=""v"">nadie late ahora mismo</div>"
 ; ── salas: primero una lista plana "sala:red," y luego se pinta
 S REDS=$G(^FORO("redes","_lista")),TODAS=""
 F I=1:1:$L(REDS,",") S RED=$P(REDS,",",I) I RED'="" S V=$G(^FORO("red",RED,"salas","_lista")) F J=1:1:$L(V,",") S S=$P(V,",",J) I S'="" S TODAS=TODAS_S_":"_RED_","
 S R=R_"<h2>Salas</h2>",N=0
 F I=1:1:$L(TODAS,",") S V=$P(TODAS,",",I) I V'="" S S=$P(V,":",1),RED=$P(V,":",2),ULT=+$G(^FORO("sala",S,"ult")),N=N+1,R=R_"<div class=""f""><b><a href=""/foro/"_S_""">"_$G(^FORO("sala",S,"titulo"))_"</a></b><span class=""n"">"_S_"</span><span class=""n"">"_RED_"</span><span class=""n"">"_ULT_" msg</span><span>"_$S($G(^FORO("sala",S,"clave_hash"))'="":"<span class=""p"">con clave</span>",1:"")_"</span></div>"
 I N=0 S R=R_"<div class=""v"">sin salas</div>"
 ; ── rutas
 S R=R_"<h2>Rutas registradas</h2>",V=$G(^RUTA("_lista"))
 S R=R_$S(V="":"<div class=""v"">ninguna</div>",1:"")
 F I=1:1:$L(V,",") S S=$P(V,",",I) I S'="" S R=R_"<div class=""f""><b class=""n"">"_S_"</b><span class=""n"">%"_$G(^RUTA(S,"rutina"))_"</span><span>"_$G(^RUTA(S,"auth"))_"</span></div>"
 S R=R_"<p style=""margin-top:26px""><a href=""/foro"">ir al foro</a></p></main></html>"
 S ^HTTP("res","cuerpo")=R
 Q
