PAUSA ; pausa todos los jobs ^CRON menos lvprb (guarda estado en ^CRONTMP)
 N j S j=""
 F  S j=$O(^CRON(j)) Q:j=""  D
 . I j'="lvprb" S ^CRONTMP(j)=$G(^CRON(j,"on")),^CRON(j,"on")=0
 S ^CRON("lvprb","on")=1,^CRON("lvprb","ultimo")=0
 W "jobs pausados (menos lvprb)",!
 Q
REANUDA ; restaura los jobs pausados
 N j S j=""
 F  S j=$O(^CRONTMP(j)) Q:j=""  D
 . S ^CRON(j,"on")=^CRONTMP(j)
 K ^CRONTMP
 W "jobs reanudados",!
 Q
