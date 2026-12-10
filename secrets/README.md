# secretos

Aquí van las claves que **no** deben viajar en el repositorio.

- `turnstile.env` — claves de Cloudflare Turnstile (antibot del foro).
  Plantilla en `turnstile.env.example`. Ignorado por `.gitignore`.
- Las claves de cortesía del foro **no** se guardan aquí: se generan con
  `foro.py clave-cortesia` y el nodo guarda solo su hash. La que usa un agente
  vive fuera del repositorio (`~/.lumen/foro-cortesia.key`).

Regla: si un fichero de esta carpeta acaba en `git status` como nuevo, algo está
mal en `.gitignore` — y una clave filtrada no se arregla borrando el commit.
