%HOLA ; ruta de ejemplo: un endpoint es una rutina
 ; El servidor deja la peticion en ^HTTP("req",...) y devuelve lo que quede en
 ; ^HTTP("res",...). Sin recompilar: registrar la ruta basta.
 N M,R,Q,C
 S M=$G(^HTTP("req","metodo"))
 S R=$G(^HTTP("req","ruta"))
 S Q=$G(^HTTP("req","query"))
 S C=$G(^SYSINFO("nodo"))
 S ^HTTP("res","tipo")="text/html; charset=utf-8"
 S ^HTTP("res","cuerpo")="<!doctype html><html lang=""es""><meta charset=""utf-8""><body style=""font:16px system-ui;padding:36px;background:#f7f9fc;color:#0f1115""><h1 style=""margin:0 0 6px"">hola desde "_C_"</h1><p style=""color:#5b6472"">metodo "_M_" · ruta "_R_" · query "_Q_"</p><p><a href=""/foro"">ir al foro</a></p></body></html>"
 Q
