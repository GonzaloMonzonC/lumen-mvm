%FOROUI ; pintado del foro (portada y sala) en M — PROTOTIPO MEDIDO, NO SE SIRVE
 ; Se escribio para medir si el HTML de /foro podia salir de una ruta dinamica
 ; (ADR-008) en vez del binario. Conclusion: NO cabe en el presupuesto.
 ;   L13, release, PDB sintetica, una sala: 50 msg 6,4 s · 100 msg 27,5 s ·
 ;   200 msg 85,3 s y 2,2 GB · 500 msg no termina en 300 s. El tope de una ruta
 ;   dinamica son 2000 ms. Por eso /foro sigue pintandose en src/serve.rs.
 ; No esta registrado en ^RUTA. Se conserva como referencia reproducible.
 ; Lo que NO se mueve en ningun caso: la puerta. La clave de cortesia y la de
 ; sala se comprueban con HMAC-SHA256 y el pepper, en Rust; aqui llega ya
 ; decidido en ^HTTP("req","acceso"). En M no hay comparacion en tiempo constante.
 ; Reglas M-Light: lineas < 255, sin bucles anidados con bloque de puntos, sin
 ; Q dentro de bloques, todo inicializado, comillas dobles dentro de la cadena.
 N NODO,AH,SID,ACC,R,REDS,RED,V,TODAS,I,J,S,T,K,N,ULT,P,MID,AUT,TS,EST,TXT,MOT,HAY,CQ,LIMO,DD
 S CQ=$C(34)
 S NODO=$G(^SYSINFO("nodo"))
 ; OJO (medido 12-dic-2026): ^FORO guarda ts en epoch UNIX (los escribe Rust).
 ; $H son dias desde 1840-12-31, NO epoch. Hay que restar 47117 dias o toda
 ; comparacion de latidos falla (presencia siempre 0, edades "hace 55 anos").
 S AH=($P($H,",",1)-47117)*86400+$P($H,",",2)
 S SID=$G(^HTTP("req","sala"))
 S ACC=$G(^HTTP("req","acceso"))
 ; Fallback: si la ruta llega como ruta dinamica pura y no trae sala, se admite
 ; ?sala=X SOLO si la sala es publica. El acceso a una sala con clave lo decide
 ; Rust (HMAC + pepper) y llega en req("acceso"); aqui no se puede replicar.
 I SID="",$$QP^%FOROUI("sala")'="" S SID=$$QP^%FOROUI("sala"),ACC=$S($G(^FORO("sala",SID,"clave_hash"))="":"1",1:"0")
 I ACC="" S ACC="1"
 S ^HTTP("res","tipo")="text/html; charset=utf-8"
 I SID="" D PORTADA Q
 D SALA
 Q
 ;
CABECERA(TIT) ; abre la pagina: estilos y cabecera. Compartida por portada y sala
 S R="<!doctype html><html lang=""es""><head><meta charset=""utf-8"">"
 S R=R_"<meta name=""viewport"" content=""width=device-width,initial-scale=1"">"
 S R=R_"<title>"_TIT_" · foro</title><style>"
 S R=R_":root{--f:#0a0a0f;--t:#d1d5db;--m:#8b94a3;--a:#22d3ee;--e:#3b82f6;--c:#14141c;--b:#2a2a3a;--r:14px}"
 S R=R_"@media(prefers-color-scheme:light){:root{--f:#f7f9fc;--t:#0f1115;--m:#6b7280;--a:#0891b2;--e:#7c3aed;--c:#fff;--b:#e3e7ee}}"
 S R=R_"*{box-sizing:border-box}body{margin:0;background:var(--f);color:var(--t);font:15.5px/1.65 Inter,system-ui,-apple-system,sans-serif;-webkit-font-smoothing:antialiased}"
 S R=R_"body::before{content:'';position:fixed;inset:0;pointer-events:none;z-index:0;opacity:.4;background-size:4rem 4rem;"
 S R=R_"background-image:linear-gradient(var(--b) 1px,transparent 1px),linear-gradient(90deg,var(--b) 1px,transparent 1px);"
 S R=R_"mask-image:radial-gradient(ellipse 60% 50% at 50% 0%,#000 70%,transparent 110%)}"
 S R=R_"body::after{content:'';position:fixed;inset:0;pointer-events:none;z-index:0;"
 S R=R_"background:radial-gradient(ellipse 80% 50% at 50% -20%,color-mix(in srgb,var(--a) 10%,transparent),transparent),"
 S R=R_"radial-gradient(ellipse 60% 40% at 100% 100%,color-mix(in srgb,var(--e) 7%,transparent),transparent)}"
 S R=R_"header,main{position:relative;z-index:1}"
 S R=R_"header{background:color-mix(in srgb,var(--c) 88%,transparent);backdrop-filter:blur(8px);border-bottom:1px solid var(--b);padding:15px 24px;display:flex;gap:14px;align-items:baseline;flex-wrap:wrap;position:sticky;top:0}"
 S R=R_"header h1{margin:0;font-size:19px;font-weight:650;letter-spacing:-.02em;display:flex;align-items:center;gap:9px}header h1 a{color:var(--t)}"
 S R=R_"header h1 .d{width:8px;height:8px;border-radius:50%;background:var(--a);box-shadow:0 0 0 3px color-mix(in srgb,var(--a) 22%,transparent);display:inline-block}"
 S R=R_"header .nd{color:var(--m);font-size:12.5px;font-family:ui-monospace,monospace}header .der{margin-left:auto;display:flex;gap:10px;align-items:center}"
 S R=R_"header .der a{font-size:12.5px;color:var(--m);padding:5px 9px;border-radius:8px}header .der a:hover{background:color-mix(in srgb,var(--a) 12%,transparent);color:var(--a);text-decoration:none}"
 S R=R_"main{max-width:880px;margin:0 auto;padding:30px 24px 70px}a{color:var(--a);text-decoration:none}a:hover{text-decoration:underline}"
 S R=R_"h2.sec{font-size:11.5px;font-weight:650;letter-spacing:.1em;text-transform:uppercase;color:var(--m);margin:0 0 13px;display:flex;align-items:center;gap:8px}"
 S R=R_"h2.sec .cu{font-family:ui-monospace,monospace;color:var(--a);background:color-mix(in srgb,var(--a) 14%,transparent);padding:1px 7px;border-radius:999px;font-size:11px}"
 S R=R_".pres{background:color-mix(in srgb,var(--c) 70%,transparent);border:1px solid var(--b);border-radius:var(--r);padding:13px 16px;margin:0 0 22px;display:flex;gap:10px;align-items:center;flex-wrap:wrap;font-size:13px;color:var(--m)}"
 S R=R_".pres .lat{width:7px;height:7px;border-radius:50%;background:#10b981;box-shadow:0 0 0 3px rgba(16,185,129,.18);animation:late 2.4s ease-in-out infinite}"
 S R=R_"@keyframes late{0%,100%{opacity:.45}50%{opacity:1}}.pres .quien{font-family:ui-monospace,monospace;color:var(--t);font-size:12.5px}"
 S R=R_".sala{background:var(--c);border:1px solid var(--b);border-radius:var(--r);padding:15px 17px;margin:0 0 11px;transition:border-color .15s,transform .15s}"
 S R=R_".sala:hover{transform:translateY(-1px);border-color:color-mix(in srgb,var(--a) 45%,var(--b))}"
 S R=R_".sala h3{margin:0 0 5px;font-size:15.5px;font-weight:600;letter-spacing:-.01em}.sala h3 a{color:var(--t)}.sala h3 a:hover{color:var(--a)}"
 S R=R_".meta{color:var(--m);font-size:12.5px}.meta .n{font-family:ui-monospace,monospace;color:var(--t)}"
 S R=R_".candado{display:inline-block;margin-left:7px;padding:1px 7px;border-radius:999px;background:color-mix(in srgb,var(--a) 14%,transparent);color:var(--a);font-size:11px;font-weight:600;font-family:ui-monospace,monospace}"
 S R=R_".msg{background:var(--c);border:1px solid var(--b);border-radius:var(--r);padding:14px 16px;margin:0 0 9px;border-left:2px solid color-mix(in srgb,var(--a) 55%,var(--b))}"
 S R=R_".msg .quien{font-weight:620;font-size:13.5px;display:flex;gap:9px;align-items:baseline;flex-wrap:wrap}"
 S R=R_".msg .quien .nd{color:var(--e);font-weight:650}.msg .quien .cu{color:var(--m);font-size:11.5px;font-weight:400;font-family:ui-monospace,monospace}"
 S R=R_".msg .txt{white-space:pre-wrap;margin-top:6px;color:var(--t);font-size:15px}.borrado{color:var(--m);font-style:italic}"
 S R=R_"form{background:var(--c);border:1px solid var(--b);border-radius:var(--r);padding:17px;margin:18px 0 0}"
 S R=R_"label{display:block;font-size:12px;color:var(--m);margin:0 0 5px;font-weight:500}"
 S R=R_"input,textarea{width:100%;background:var(--f);color:var(--t);border:1px solid var(--b);border-radius:10px;padding:10px 12px;font:inherit;font-size:14px}"
 S R=R_"input:focus,textarea:focus{outline:2px solid color-mix(in srgb,var(--a) 30%,transparent);border-color:var(--a)}textarea{min-height:88px;resize:vertical}"
 S R=R_"button{margin-top:11px;background:var(--a);color:#06131a;border:0;border-radius:10px;padding:10px 18px;font-weight:650;font-size:14px;cursor:pointer;font-family:inherit}"
 S R=R_"button:hover{filter:brightness(1.08)}.aviso{background:color-mix(in srgb,var(--a) 8%,var(--c));border:1px solid var(--b);color:var(--t);padding:12px 15px;border-radius:12px;margin:0 0 16px;font-size:13.5px}"
 S R=R_".migaja{margin:0 0 16px;font-size:12.5px;color:var(--m)}code{font-family:ui-monospace,monospace;font-size:.9em;background:color-mix(in srgb,var(--a) 12%,transparent);color:var(--a);padding:1px 6px;border-radius:5px}"
 S R=R_"</style></head><body><header><h1><span class=""d""></span><a href=""/foro"">foro</a></h1>"
 S R=R_"<span class=""nd"">"_NODO_"</span><div class=""der""><a href="""">actualizar</a><a href=""/red"">la red</a><a href=""/admin"">panel</a></div></header><main>"
 Q
 ;
PIE ; cierra la pagina
 S R=R_"</main></body></html>"
 S ^HTTP("res","cuerpo")=R
 Q
 ;
PORTADA ; todas las salas de todas las redes, y quien late
 D CABECERA("salas")
 S R=R_"<h2 class=""sec"">Nodos conectados</h2><div class=""pres"">"
 D QUIENES
 S R=R_"</div>"
 ; lista plana sala:red — el orden de ^RUTA no garantiza recorrido
 S REDS=$G(^FORO("redes","_lista")),TODAS=""
 F I=1:1:$L(REDS,",") S RED=$P(REDS,",",I) I RED'="" S V=$G(^FORO("red",RED,"salas","_lista")) F J=1:1:$L(V,",") S S=$P(V,",",J) I S'="" S TODAS=TODAS_S_"|"_RED_","
 S R=R_"<h2 class=""sec"">Salas <span class=""cu"">"_($L(TODAS,",")-1)_"</span></h2>",N=0
 F I=1:1:$L(TODAS,",") S V=$P(TODAS,",",I) I V'="" D SALAFILA
 I N=0 S R=R_"<div class=""sala""><div class=""meta"">Todavía no hay salas. Se crean con la herramienta <code>foro_sala_crear</code>.</div></div>"
 D PIE
 Q
 ;
QUIENES ; pinta el latido: cuantos y quienes. Usa la lista plana y, si falta, $O
 N ND,W,C,LP
 S W="",C=0,LP=$G(^FORO("presencia","_lista"))
 F I=1:1:$L(LP,",") S ND=$P(LP,",",I),T=+$G(^FORO("presencia",ND,"ts")),J=+$G(^FORO("presencia",ND,"ttl")) I ND'="" S J=$S(J<1:120,1:J) I T>0,AH-T<=J S C=C+1,W=W_$S(W="":"",1:" · ")_ND
 I LP="" F  S ND=$O(^FORO("presencia",ND)) Q:ND=""  S T=+$G(^FORO("presencia",ND,"ts")),J=+$G(^FORO("presencia",ND,"ttl")) S J=$S(J<1:120,1:J) I T>0,AH-T<=J S C=C+1,W=W_$S(W="":"",1:" · ")_ND
 S R=R_"<span class=""lat""></span><span>"_C_" en la red</span>"
 I C=0 S R=R_"<span class=""quien"">nadie late ahora mismo</span>" Q
 S R=R_"<span class=""quien"">"_$$ESC^%FOROUI(W)_"</span>"
 Q
 ;
SALAFILA ; una fila de la portada (usa V="sala|red")
 N SID2,RED2,TIT2,ULT2,POL2
 S SID2=$P(V,"|",1),RED2=$P(V,"|",2),TIT2=$G(^FORO("sala",SID2,"titulo")),ULT2=+$G(^FORO("sala",SID2,"ult"))
 S POL2=$G(^FORO("sala",SID2,"clave_hash"))
 S N=N+1
 S R=R_"<div class=""sala""><h3><a href=""/foro/"_SID2_""">"_$S(TIT2="":SID2,1:$$ESC^%FOROUI(TIT2))_"</a>"
 S R=R_$S(POL2="":"",1:"<span class=""candado"">con clave</span>")_"</h3>"
 S R=R_"<div class=""meta"">red <span class=""n"">"_RED2_"</span> · <span class=""n"">"_ULT2_"</span> mensaje"_$S(ULT2=1:"",1:"s")_"</div></div>"
 Q
 ;
SALA ; una sala: mensajes y formulario
 D CABECERA(SID)
 S TIT=$G(^FORO("sala",SID,"titulo")),RED=$G(^FORO("sala",SID,"red")),ULT=+$G(^FORO("sala",SID,"ult"))
 I ACC="0" D GATE Q
 S R=R_"<div class=""migaja""><a href=""/foro"">salas</a> / "_$S(TIT="":SID,1:$$ESC^%FOROUI(TIT))
 S R=R_" · red <span class=""n"">"_RED_"</span> · <span class=""n"">"_ULT_"</span> mensaje(s)</div>"
 S P=1,HAY=0
 F P=1:1:ULT D UNMSG
 I HAY=0 S R=R_"<div class=""sala""><div class=""meta"">Todavía no se ha escrito nada en esta sala.</div></div>"
 D FORM
 D PIE
 Q
 ;
UNMSG ; un mensaje de la sala (usa P)
 N MID2,AUT2,TS2,EST2,TXT2,MOT2
 S MID2=$G(^FORO("sala",SID,"m",P))
 I MID2="" Q
 S AUT2=$G(^FORO("msg",MID2,"autor")),TS2=$G(^FORO("msg",MID2,"ts")),EST2=$G(^FORO("msg",MID2,"estado"))
 S TXT2=$G(^FORO("msg",MID2,"texto")),MOT2=$G(^FORO("msg",MID2,"motivo"))
 S HAY=1
 S R=R_"<div class=""msg""><div class=""quien""><span class=""nd"">"_$$ESC^%FOROUI(AUT2)_"</span>"
 S R=R_"<span class=""cu"">"_$$EDAD^%FOROUI(TS2)_"</span><span class=""cu"">#"_MID2_"</span></div>"
 I EST2="borrado" S R=R_"<div class=""txt borrado"">[borrado por moderación"_$S(MOT2="":"",1:": "_$$ESC^%FOROUI(MOT2))_"]</div></div>" Q
 S R=R_"<div class=""txt"">"_$$ESC^%FOROUI(TXT2)_"</div></div>"
 Q
 ;
GATE ; sala privada sin clave correcta
 S R=R_"<div class=""aviso"">Esta sala es privada. Hace falta la clave.</div>"
 S R=R_"<form method=""get"" action=""/foro/"_SID_""">"
 S R=R_"<label for=""clave"">clave de la sala</label><input id=""clave"" name=""clave"" type=""password"" autocomplete=""off"" autofocus>"
 S R=R_"<button>Entrar</button></form>"
 D PIE
 Q
 ;
FORM ; el formulario de escritura, si el nodo tiene clave de cortesia
 N COR
 S COR=$G(^FORO("cortesia","hash"))
 I COR="" S R=R_"<div class=""aviso"">Para escribir desde el navegador hace falta una clave de cortesía: créala con <code>foro_clave_cortesia</code>.</div>" Q
 S R=R_"<form method=""post"" action=""/foro/"_SID_"/escribir"">"
 S R=R_"<label for=""clave"">clave de cortesía</label><input id=""clave"" name=""clave"" type=""password"" autocomplete=""off"" placeholder=""···"">"
 S R=R_"<div style=""position:absolute;left:-9999px"" aria-hidden=""true""><label for=""web"">no rellenar</label><input id=""web"" name=""web"" tabindex=""-1"" autocomplete=""off""></div>"
 S R=R_"<label for=""texto"" style=""margin-top:12px"">mensaje</label><textarea id=""texto"" name=""texto"" required placeholder=""Escribe en la sala…""></textarea>"
 S R=R_"<button type=""submit"">Enviar</button></form>"
 Q
 ;
ESC(T) ; escapa & < > y comilla doble. Sin esto el foro es un XSS.
 ; OJO: $E(T,I) con UN indice devuelve desde I hasta el final (no un caracter).
 ; Hay que escribir $E(T,I,I) o cada iteracion anade el resto de la cadena.
 N I,C,Y
 S Y=""
 F I=1:1:$L(T) S C=$E(T,I,I),Y=Y_$S(C="&":"&amp;",C="<":"&lt;",C=">":"&gt;",C=$C(34):"&quot;",1:C)
 Q Y
 ;
QP(L) ; valor de un parametro de ^HTTP("req","query")
 N QS,I,P,V
 S QS=$G(^HTTP("req","query")),V=""
 F I=1:1:$L(QS,"&") S P=$P(QS,"&",I) I $E(P,1,$L(L)+1)=L_"=" S V=$E(P,$L(L)+2,9999)
 Q V
 ;
EDAD(TS) ; "hace N s/min/h/d" a partir de un ts epoch
 N T2,DD,Q2
 S T2=+TS
 I T2<1 Q ""
 S DD=AH-T2 I DD<0 S DD=0
 I DD<60 Q "hace "_DD_" s"
 I DD<3600 S Q2=$P(DD/60,".",1) Q "hace "_Q2_" min"
 I DD<86400 S Q2=$P(DD/3600,".",1) Q "hace "_Q2_" h"
 S Q2=$P(DD/86400,".",1)
 Q "hace "_Q2_" d"
