%ZTEST ; E2E ZL/ZS estilo MSM — D ^%ZTEST · crea %ZDEMO.m (se puede borrar)
W "1) ZL: fuente %Z → buffer ^EDIT(""%Z"")",!
D ZL^%Z("%Z")
W "2) editar el GLOBAL ^EDIT(""%Z"",1) y (2)",!
S ^EDIT("%Z",1)="%ZDEMO ; v2 creada por ZL/ZS (MSM-style)"
S ^EDIT("%Z",2)="ZTDEMO W ""ZTDEMO v2 · hot-reload OK"",!"
S ^EDIT("%Z",3)="Q"
W "3) ZS con OTRO nombre: %ZDEMO",!
D ZS^%Z("%Z","%ZDEMO")
W "4) llamada EN CALIENTE (mismo proceso):",!
D ^%ZDEMO
W "5) fin · fuente espejo ^SYSINFO(""fuente"",""%ZDEMO"",1): ",$G(^SYSINFO("fuente","%ZDEMO",1)),!
Q
