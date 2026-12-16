---
depends_on: []
---
# 01 · El control en git

Un hook `pre-push` de git bloquea el push que lleva el diseño (`.atlas/`) a la rama principal. Git lo ejecuta justo antes de subir, cuando ya sabe qué commits van y a qué rama, así que no hay que adivinarlo leyendo el texto de la orden. Los demás push pasan sin decir nada.

**Cómo se activa.** Un envoltorio: un programa llamado `git`, en una carpeta del plugin, que se ejecuta en lugar del de verdad y acaba llamándolo. Al empezar la sesión, en cualquier proyecto, un hook `SessionStart` de atlas pone esa carpeta la primera del `PATH` con `CLAUDE_ENV_FILE`. Llega al agente principal y a los subagentes (probado), y no a la terminal de la persona, así que sus propios push no cambian.

**Qué hace el envoltorio en cada orden.** Si la orden no puede mover ramas (`config`, `rev-parse`, `lfs`, `status`, `log`…), llama a git tal cual. Si puede, o si no conoce la orden (un alias), mira si el repo tiene `.claude/atlas.json`; si lo tiene, llama a git con `core.hooksPath` apuntando a la carpeta de hooks de atlas, solo para esa orden. No cambia la configuración del repo ni instala nada en el proyecto. Como lo mira cada vez, vale también para un repo que recibe `.claude/atlas.json` con la sesión ya abierta y para una sesión abierta en otra carpeta.

**Qué mira `pre-push`.** Por cada rama que se sube a la rama principal (`base` de `.claude/atlas.json`), si algún commit que el remoto aún no tiene en esa rama toca `.atlas/`. Se compara con el commit que git dice que tiene el remoto en esa rama (el hook lo recibe), no con todo lo ya subido: el diseño ya suele estar en GitHub, en la rama `atlas/<tema>`. El historial se mira con `--full-history`, por lo mismo que en 02.

**Los hooks del proyecto.** Mientras dura la orden, `core.hooksPath` sustituye a los hooks de git del proyecto, así que la carpeta de atlas tiene un fichero por cada hook de cliente, y cada uno llama al del proyecto, esté donde esté (`.git/hooks`, husky o el `core.hooksPath` que tenga el repo), después de quitar el ajuste de atlas. Así el hook del proyecto ve git como sin atlas, y las herramientas que instalan hooks (lefthook, pre-commit, git-lfs) escriben en el proyecto y no en la carpeta de atlas. Queda un caso: lo que lanza la propia orden de git (`git rebase --exec`, un alias que empieza por `!`) sí ve el ajuste (probado), y un instalador lanzado así escribiría en la carpeta de atlas. Por eso el envoltorio la comprueba antes de usarla y la repara.

**Lo que no cubre.** `pre-push` no ve los merges locales: los trata 02, que añade otro control en la misma carpeta. Se saltan el control `git push --no-verify`, `git -c core.hooksPath=…` y llamar a git por su ruta (`/usr/bin/git`); 02 dice qué se hace con eso. Lo que se hace en la web de GitHub queda fuera, como en la v1.

## Criterios
- c1. Dada una rama con commits que tocan `.atlas/`, cuando se hace push a `atlas/<tema>`, entonces sube sin que el control diga nada, también si el commit se hizo en la misma orden con el mensaje en un heredoc.
  No debe: bloquear ni avisar en un push a una rama que no es la principal.
- c2. Dados commits que tocan `.atlas/` y que la rama principal no tiene en el remoto, cuando se hace push a la rama principal, entonces git lo bloquea, el remoto no cambia y el mensaje dice qué se ha parado y cómo seguir. Vale igual con la rama en una variable (`git push origin HEAD:$rama`), con `git -C "$x"`, con un alias de git, detrás de `timeout 60` o `command`, desde un script y en un worktree.
  No debe: dejarlo pasar porque esos commits ya estén en otra rama del remoto.
- c3. Dados commits que no tocan `.atlas/`, o que sí lo tocan pero la rama principal ya los tiene en el remoto, cuando se hace push a la rama principal, entonces sube sin que el control diga nada.
- c4. Dado un push que el control bloquea, sea por c2, c5, c6 o c14, cuando se repite con la marca que define 02, entonces el control lo deja pasar.
- c5. Dado un push a la rama principal en el que el commit del remoto no está en el repo local y no se puede comparar, cuando se ejecuta, entonces se bloquea y el mensaje dice que hay que hacer `git fetch`.
  No debe: dejarlo pasar por no saberlo.
- c6. Dado que falta `jq`, cuando se hace push de commits que tocan `.atlas/`, entonces toda rama que no sea `atlas/*` cuenta como principal y el mensaje dice que falta `jq`.
  No debe: bloquear un push a `atlas/<tema>` ni uno sin diseño.
- c7. Dado un push que borra ramas del remoto, cuando se ejecuta, entonces el control no lo bloquea.
- c8. Dado un repo sin `.claude/atlas.json`, cuando se ejecuta cualquier orden de git, entonces git corre sin los hooks de atlas y los del proyecto se ejecutan igual que sin el plugin.
- c9. Dado un proyecto con `.claude/atlas.json` y hooks de git propios (en `.git/hooks`, en un `core.hooksPath` relativo como el de husky, o absoluto), cuando git los llamaría, entonces se ejecutan con sus mismos argumentos y su misma entrada, desde la raíz, desde una subcarpeta, con `git -C` y en un worktree; y si uno falla, la operación falla como sin atlas.
  No debe: perderse ninguno de los hooks de cliente de git, incluido `reference-transaction`, ni ejecutarse un hook del proyecto que no tenga permiso de ejecución.
- c10. Dado un push que el control bloquea, cuando el proyecto tiene su propio `pre-push`, entonces el del proyecto no llega a ejecutarse.
- c11. Dada una sesión que empieza, en un proyecto con o sin `.claude/atlas.json`, cuando corre el hook de inicio, entonces `CLAUDE_ENV_FILE` recibe una línea que pone la carpeta del envoltorio la primera del `PATH` y conserva el resto.
- c12. Dado que el hook de inicio corre de nuevo en la misma sesión (al retomar o al compactar), cuando se carga el fichero, entonces la carpeta del envoltorio aparece una sola vez en el `PATH`; y si en el `PATH` queda la de otra versión de atlas, el envoltorio encuentra el git de verdad y no se llama a sí mismo ni al otro sin fin.
- c13. Dada la suite del proyecto lanzada con `atlas-test`, cuando un test crea su propio repo de git con `.claude/atlas.json`, hace commit y push, entonces git se comporta como en la terminal de la persona: sin el envoltorio y sin los hooks de atlas.
  No debe: quitar del entorno otros ajustes de git que no sean de atlas.
- c14. Dado un remoto que aún no tiene la rama principal, cuando se sube por primera vez, entonces se bloquea si algún commit de su historial toca `.atlas/`, y si no, sube sin que el control diga nada.
- c15. Dado un proyecto con `.claude/atlas.json`, cuando una herramienta lanzada desde una orden de la terminal o desde un hook del proyecto pregunta dónde van los hooks (`git rev-parse --git-path hooks`, `git config core.hooksPath`), entonces recibe la misma respuesta que sin atlas.
  No debe: aparecer, cambiar ni borrarse ningún fichero de la carpeta de hooks de atlas porque el proyecto instale los suyos de esa forma.
- c16. Dada una sesión ya abierta, cuando el repo recibe `.claude/atlas.json` (por `/atlas:init` o al traer la rama principal), entonces el control vale desde la orden siguiente, sin abrir otra sesión.
- c17. Dado que la carpeta del envoltorio ya no existe, cuando se usa git, entonces corre el git de verdad con los hooks del proyecto.
- c18. Dado un entorno que ya trae ajustes en `GIT_CONFIG_COUNT`, cuando el envoltorio añade el suyo, entonces los demás siguen valiendo.
- c19. Dado que un fichero de la carpeta de hooks de atlas falta, tiene otro contenido o es nuevo, cuando el envoltorio va a usarla, entonces la deja como venía en el plugin antes de llamar a git, y el control de esa orden funciona.

## Instrucciones
- i1. (quitado 2026-12-16: pedía abrir una sesión nueva después de `/atlas:init`; con el envoltorio ya no hace falta, c16.)
- i2. `README.md`: después de instalar o actualizar atlas hay que abrir una sesión nueva o retomar la que había (`claude --resume`), porque el control se activa al empezar la sesión. Sustituye a la línea que dice que basta con `/reload-plugins`.
- i3. `skills/init/SKILL.md` y `README.md`: atlas necesita git 2.31 o posterior, y `/atlas:init` lo comprueba junto a las demás herramientas. Con uno anterior, git no hace caso del ajuste y el control no actúa, sin avisar.

## Decisiones
- 2026-12-16: quien decide si un push lleva el diseño a la rama principal es git, con un hook `pre-push`. Se descartó mejorar el lector de órdenes (`cmd.sh`), porque nunca sabrá lo que vale una variable ni lo que hace un script: seguiría preguntando sin falta unas veces y callando otras.
- 2026-12-16: el control se activa con un envoltorio de git en el `PATH`, que pone los hooks de atlas solo en las órdenes que pueden mover ramas y solo en repos con atlas. Se descartó fijar `core.hooksPath` para toda la sesión con variables de entorno, porque las herramientas que instalan hooks en un proyecto (lefthook con un simple `npm ci`, git-lfs) escribían en la carpeta del plugin y apagaban el control en todos los proyectos, y porque al borrarse esa carpeta dejaban de correr también los hooks del proyecto. Se descartó `git config` en el repo, porque habría que instalarlo y quitarlo en cada proyecto y ordenador y cambiaría los push de la persona. Lo que lanza la propia orden de git aún puede escribir ahí, y por eso la carpeta se repara antes de cada uso (c19): el daño no pasa de esa orden. Se descartó dejarla sin permiso de escritura, porque impediría actualizar o quitar el plugin.
- 2026-12-16: el envoltorio se activa en todas las sesiones y mira en cada orden si el repo usa atlas. Porque en los demás no hace nada (c8), y así no queda sin control un proyecto que recibe `.claude/atlas.json` con la sesión abierta ni una sesión abierta en otra carpeta.
- 2026-12-16: en los push no se pregunta a la persona por no saber a qué rama van, y en esto deja de valer el punto del brief que lo pedía con el ejemplo `git push origin "$rama"`. Porque el brief suponía que se lee el texto de la orden, donde no se ve lo que vale la variable, y git ya conoce la rama: si es la de trabajo pasa, y si lleva el diseño a la principal se bloquea (c1, c2). Las dudas que quedan (falta `jq`, no se puede comparar con el remoto) se bloquean con la explicación, porque las arregla Claude y el objetivo es no interrumpir (c5, c6). En los merges pasa lo mismo (02).
- 2026-12-16: se encadenan todos los hooks de cliente, aunque cada uno cueste unos milisegundos. Porque un hook del proyecto que falte en la lista dejaría de ejecutarse sin aviso.
- 2026-12-16: `atlas-test` lanza la suite sin el envoltorio. Porque lo heredan todos los procesos, y un test que crea repos de git daría otro resultado dentro de una sesión de Claude que en CI; la propia suite de atlas crea repos con `.atlas/` y hace push a su rama principal.
