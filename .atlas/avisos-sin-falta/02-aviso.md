---
depends_on: [01-control-git]
---
# 02 · Cuándo y cómo pregunta atlas

La persona solo ve una pregunta de atlas cuando una feature va a entrar en la rama principal: al guardar el merge y al subirlo. En la rama de trabajo no se le pregunta nada. Quien para lo que no toca es git, con 01 para los push y con el control de esta parte para la rama principal local; `approval.sh` deja de interpretar órdenes y solo busca una marca.

**El control de la rama principal local.** En la misma carpeta de hooks de 01, `reference-transaction` corre cada vez que git va a mover una rama. Si la que se mueve es la principal y entran commits que tocan `.atlas/` y que no están ni en la rama principal local ni en la de un remoto, lo para antes de moverla. Da igual la orden: merge, fast-forward, `git pull`, squash, `git reset` o `git branch -f`. El historial se mira con `--full-history`: sin él, git simplifica y no ve los commits del diseño en el merge del cierre, que deja la carpeta fuera.

**La marca.** `ATLAS_TO_MAIN=1` delante de la orden (`ATLAS_TO_MAIN=1 git push origin main`). Los dos controles la dejan pasar, y `approval.sh`, al verla en el texto de la orden, pregunta a la persona.

**El cierre.** `git merge --no-ff --no-commit` no mueve la rama principal, así que no se para ni pregunta. La primera pregunta llega en el `git commit` que guarda el merge, y la segunda en el push.

## Criterios
- c1. Dada la rama principal y una rama con commits que tocan `.atlas/`, cuando se intenta meterla en la rama principal local (merge con y sin fast-forward, con la rama en una variable, `git pull origin atlas/<tema>`, squash y commit, o detrás de un heredoc con un apóstrofo), entonces la rama principal no se mueve y el mensaje dice qué se ha parado.
- c2. Dado un merge parado por c1 y un cambio sin guardar en otro fichero, cuando se ejecuta la orden que indica el mensaje (`git reset --merge`), entonces no queda ningún merge a medias y el cambio sin guardar sigue ahí.
- c3. Dado el merge del cierre, con `.atlas/<tema>/` ya quitada, cuando se guarda con `git commit` sin la marca, entonces se para y el merge sigue a medias, listo para repetir el commit; con la marca, se guarda con sus dos padres y sin `.atlas/`.
- c4. Dado el merge del cierre ya guardado, cuando se hace push a la rama principal sin la marca, entonces se bloquea; con la marca, sube.
- c5. Dada la rama principal, cuando se hace un commit normal, se actualiza desde el remoto con `git pull --ff-only` trayendo una feature ya cerrada en otro ordenador, o se suben commits hechos después de un cierre ya subido, entonces no se para nada.
- c6. Dadas ramas `atlas/<tema>` y `worktree-agent-*` con diseño, cuando se crean, se hace commit en ellas, se juntan entre sí o traen la rama principal, entonces no se para nada.
- c7. Dado un repo sin `.claude/atlas.json`, cuando se mueve cualquier rama, entonces el control no para nada.
- c8. Dado que falta `jq`, cuando se mueve una rama local y entran commits que tocan `.atlas/`, entonces toda rama que no sea `atlas/*` ni `worktree-agent-*` cuenta como principal, se para y el mensaje dice que falta `jq`.
  No debe: parar una rama `atlas/*` ni `worktree-agent-*`.
- c9. Dado que no se puede leer el historial para comparar, cuando se mueve la rama principal, entonces se para y el mensaje lo dice.
- c10. Dada una orden que contiene `ATLAS_TO_MAIN`, cuando llega a `approval.sh`, entonces pregunta a la persona y la pregunta dice que esa orden va a meter una feature en la rama principal. Vale también sin `jq`, con un heredoc en la orden y con la marca escrita de otra forma (`export ATLAS_TO_MAIN=1`, `ATLAS_TO_MAIN="1"`).
- c11. Dada una orden sin la marca, cuando llega a `approval.sh`, entonces no pregunta nunca, aunque contenga "push", "merge" o "emergencia", un heredoc, un `$(…)`, un cambio de rama o `git checkout -- <archivo>`.
- c12. (quitado 2026-12-16: denegar `git push --no-verify` leyendo la orden; pasa a i5.)
- c13. Dado un valor de `ATLAS_TO_MAIN` distinto de `1`, cuando corren los controles de git, entonces paran igual que sin la marca.
- c14. Dado que uno de los dos controles para una orden, cuando se lee su mensaje, entonces dice qué se ha parado, que solo se repita con `ATLAS_TO_MAIN=1` delante si la persona quiere meterla en la rama principal, y que atlas se lo preguntará.

## Instrucciones
- i1. `skills/close/SKILL.md`: el `git commit` que guarda el merge y el `git push` a la rama principal llevan `ATLAS_TO_MAIN=1` delante, en modo `merge` y en la segunda vez del modo `pr`. Explica que la persona ve una pregunta en cada uno y que no hay que pedirle permiso antes en la conversación. No dice que el aviso pregunte al empezar el merge ni que las órdenes vayan separadas para que el aviso pueda leerlas.
- i2. `skills/close/SKILL.md`: si la persona dice que no a una de las dos preguntas, no se repite la orden; el merge a medias se deshace con `git merge --abort` y se le pregunta qué quiere hacer.
- i3. `skills/understand/SKILL.md`, `skills/design/SKILL.md` y `protocols/execute.md`: donde hablan del aviso, dicen que atlas no pregunta por el trabajo en la rama de la feature, y que lo hace cuando una orden lleva la marca `ATLAS_TO_MAIN`, que es la que mete una feature en la rama principal.
- i4. `protocols/execute.md`: ningún agente pone `ATLAS_TO_MAIN` por su cuenta. Solo la usa `/atlas:close`, o el principal cuando la persona pide meter algo en la rama principal.
- i5. `protocols/execute.md` y `skills/close/SKILL.md`: no se usa `git push --no-verify`, porque se salta el control que evita que el diseño llegue a la rama principal. Si un hook del proyecto impide subir, se le cuenta a la persona.

## Decisiones
- 2026-12-16: los merges a la rama principal local también los para git, y `approval.sh` ya no interpreta órdenes. Se descartó seguir leyendo los merges en el texto, porque un apóstrofo dentro de un heredoc puede esconder un merge, `git pull` no se miraba y con variables no se sabe qué rama se junta.
- 2026-12-16: en los merges tampoco se pregunta por no saber a qué rama van, y deja de valer el punto del brief que lo pedía, igual que en los push (01). Porque git siempre lo sabe. Por lo mismo sobra lo deseable del brief, decir qué parte de la orden no se ha podido leer: ya no se lee.
- 2026-12-16: la pregunta la provoca una marca escrita en la orden. Porque el control de git no puede abrir el diálogo de Claude Code, solo parar; con la marca, quien quiere meter algo en la rama principal lo dice y la persona lo ve.
- 2026-12-16: `approval.sh` pregunta al ver el nombre de la marca en cualquier parte del texto, sin comprobar adónde va la orden. Porque comprobarlo sería volver a interpretar órdenes. Cuesta una pregunta de más cuando un texto solo la menciona, como un mensaje de commit antes de un push a la rama de trabajo: ahí no se cumple el punto del brief que pide no preguntar. Pasará sobre todo en el repo de atlas.
- 2026-12-16: el cierre pregunta dos veces, al guardar el merge y al subirlo, como en la v1. Porque la persona quiere que esas dos sigan. El historial se mira entero (`--full-history`) justo para que el cierre no pase sin preguntar.
- 2026-12-16: se acepta que `git push --no-verify` se salte el control de 01, y solo se pide por escrito a los agentes que no lo usen (i5). En ese caso deja de valer el punto del brief que pide preguntar en todo push que lleva el diseño a la principal. Se descartó que `approval.sh` lo deniegue o pregunte al verlo, porque para acertar tendría que interpretar la orden: frenaría push normales cuyo mensaje de commit lo menciona y push sin diseño. El control de la rama principal local no se salta con `--no-verify`.
- 2026-12-16: las skills y los agentes no llevan normas sobre la forma de las órdenes de commit y push (heredocs, una orden por llamada, orden de las partes). Porque los controles de git ven lo mismo se escriban como se escriban. La única norma es no usar `git push --no-verify` (i5), que sí se salta un control.
