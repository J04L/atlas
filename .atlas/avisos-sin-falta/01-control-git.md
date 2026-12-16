---
depends_on: []
---
# 01 · El control en git

Un hook `pre-push` de git bloquea el push que lleva el diseño (`.atlas/`) a la rama principal. Git lo ejecuta justo antes de subir, cuando ya sabe qué commits van y a qué rama, así que no hay que adivinarlo leyendo el texto de la orden. Los demás push pasan sin decir nada.

**Cómo se activa.** Al empezar la sesión, un hook `SessionStart` de atlas escribe en `CLAUDE_ENV_FILE` las variables `GIT_CONFIG_COUNT`, `GIT_CONFIG_KEY_n` y `GIT_CONFIG_VALUE_n`, que apuntan `core.hooksPath` a una carpeta del plugin. No toca la configuración del repo ni instala nada en el proyecto. Llega a las órdenes de Bash del agente principal, de los subagentes y de las sesiones retomadas (probado). No llega a la terminal de la persona, así que sus propios push no cambian.

**Qué mira.** Por cada rama que se sube a la rama principal (`base` de `.claude/atlas.json`), si algún commit que el remoto aún no tiene en esa rama toca `.atlas/`. Se compara con el commit que git dice que tiene el remoto en esa rama (el hook lo recibe), no con todo lo ya subido: el diseño ya suele estar en GitHub, en la rama `atlas/<tema>`.

**Los hooks del proyecto.** `core.hooksPath` sustituye a todos los hooks de git del proyecto, así que la carpeta de atlas tiene un fichero por cada hook de cliente, y cada uno llama al del proyecto, esté donde esté (`.git/hooks`, husky o el `core.hooksPath` que tenga el repo). Los hooks de servidor no están en la carpeta: git no pasa estas variables al repo que recibe el push (probado).

**Lo que no cubre.** `git push --no-verify` se lo salta, y `pre-push` no ve los merges locales: los dos se tratan en 02, que añade otro control en la misma carpeta. Lo que se hace en la web de GitHub queda fuera, como en la v1.

## Criterios
- c1. Dada una rama con commits que tocan `.atlas/`, cuando se hace push a `atlas/<tema>`, entonces sube sin que el control diga nada, también si el commit se hizo en la misma orden con el mensaje en un heredoc.
  No debe: bloquear ni avisar en un push a una rama que no es la principal.
- c2. Dados commits que tocan `.atlas/` y que la rama principal no tiene en el remoto, cuando se hace push a la rama principal, entonces git lo bloquea, el remoto no cambia y el mensaje dice qué se ha parado y cómo seguir. Vale igual con la rama en una variable (`git push origin HEAD:$rama`), con `git -C "$x"`, desde un script y en un worktree.
  No debe: dejarlo pasar porque esos commits ya estén en otra rama del remoto.
- c3. Dados commits que no tocan `.atlas/`, o que sí lo tocan pero la rama principal ya los tiene en el remoto, cuando se hace push a la rama principal, entonces sube sin que el control diga nada.
- c4. Dado el push de c2 con la marca que define 02, cuando se ejecuta, entonces el control lo deja pasar.
- c5. Dado un push a la rama principal en el que no se puede comparar con el commit del remoto, cuando se ejecuta, entonces se bloquea y el mensaje dice que hay que hacer `git fetch`.
  No debe: dejarlo pasar por no saberlo.
- c6. Dado que falta `jq`, cuando se hace push de commits que tocan `.atlas/`, entonces toda rama que no sea `atlas/*` cuenta como principal y el mensaje dice que falta `jq`.
  No debe: bloquear un push a `atlas/<tema>` ni uno sin diseño.
- c7. Dado un push que borra ramas del remoto, cuando se ejecuta, entonces el control no lo bloquea.
- c8. Dado un repo sin `.claude/atlas.json`, cuando se hace push a cualquier rama, entonces el control no lo bloquea y el hook del proyecto se ejecuta igual.
- c9. Dado un proyecto con hooks de git propios (en `.git/hooks`, en un `core.hooksPath` relativo como el de husky, o absoluto), cuando git los llamaría, entonces se ejecutan con sus mismos argumentos y su misma entrada, desde la raíz, desde una subcarpeta, con `git -C` y en un worktree; y si uno falla, la operación falla como sin atlas.
  No debe: perderse ninguno de los hooks de cliente de git, incluido `reference-transaction`, ni ejecutarse un hook del proyecto que no tenga permiso de ejecución.
- c10. Dado un push que el control bloquea, cuando el proyecto tiene su propio `pre-push`, entonces el del proyecto no llega a ejecutarse.
- c11. Dada una sesión que empieza en un proyecto con `.claude/atlas.json`, cuando corre el hook de inicio, entonces `CLAUDE_ENV_FILE` recibe las variables que apuntan `core.hooksPath` a la carpeta del plugin. Si la sesión empieza en un proyecto sin ese fichero, no escribe nada.
- c12. Dado un entorno que ya trae `GIT_CONFIG_COUNT` con otros ajustes, cuando corre el hook de inicio, entonces los conserva y añade el suyo detrás.
  No debe: añadirlo dos veces si el hook corre de nuevo en la misma sesión (al retomar o al compactar).
- c13. Dada la suite del proyecto lanzada con `atlas-test` desde una sesión con el control activo, cuando un test crea su propio repo de git, hace commit y push, entonces git se comporta como en la terminal de la persona: sin los hooks de atlas.
  No debe: quitar otros ajustes que el entorno traiga en `GIT_CONFIG_COUNT`.

## Instrucciones
- i1. `skills/init/SKILL.md`: al terminar, dice a la persona que abra una sesión nueva antes de seguir, porque el control de los push se activa al empezar la sesión y en la actual aún no protege.
- i2. `README.md`: tras actualizar atlas hay que abrir una sesión nueva, porque la sesión abierta apunta a la carpeta de la versión anterior; si esa carpeta se borra, git no ejecuta ningún hook, tampoco los del proyecto, y no avisa.

## Decisiones
- 2026-12-16: quien decide si un push lleva el diseño a la rama principal es git, con un hook `pre-push`. Se descartó mejorar el lector de órdenes (`cmd.sh`), porque nunca sabrá lo que vale una variable ni lo que hace un script: seguiría preguntando sin falta unas veces y callando otras.
- 2026-12-16: el control se activa con variables de entorno al empezar la sesión, no con `git config` en el repo. Porque así no hay nada que instalar ni que quitar en cada proyecto y ordenador, y los push de la persona desde su terminal no cambian.
- 2026-12-16: se activa solo en proyectos con `.claude/atlas.json`. Porque sustituye a los hooks de git, y un fallo de atlas no debe afectar a repos que no lo usan. Cuesta tener que abrir una sesión nueva después de `/atlas:init`.
- 2026-12-16: en los push no se pregunta a la persona por no saber a qué rama van, y en esto deja de valer el punto del brief que lo pedía con el ejemplo `git push origin "$rama"`. Porque el brief suponía que se lee el texto de la orden, donde no se ve lo que vale la variable, y git ya conoce la rama: si es la de trabajo pasa, y si lleva el diseño a la principal se bloquea (c1, c2). Las dudas que quedan (falta `jq`, no se puede comparar con el remoto) se bloquean con la explicación, porque las arregla Claude y el objetivo es no interrumpir (c5, c6). En los merges pasa lo mismo (02).
- 2026-12-16: se acepta que, si la carpeta del plugin desaparece con una sesión abierta, dejen de correr los hooks de git hasta la sesión siguiente. Porque solo pasa si se borra la versión instalada mientras se trabaja, y se avisa en el README.
- 2026-12-16: se encadenan todos los hooks de cliente, aunque cada uno cueste unos milisegundos (medido: unos 25 ms más por commit, nada en `git status`). Porque un hook del proyecto que falte en la lista dejaría de ejecutarse sin aviso.
- 2026-12-16: `atlas-test` quita las variables del control antes de lanzar la suite. Porque las heredan todos los procesos, y un test que crea repos de git daría otro resultado dentro de una sesión de Claude que en CI; la propia suite de atlas crea repos con `.atlas/` y hace push a su rama principal.
