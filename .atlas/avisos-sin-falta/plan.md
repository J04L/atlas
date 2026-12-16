# Plan: avisos-sin-falta

Diseño: .atlas/avisos-sin-falta

## Contexto

atlas interrumpe con preguntas que no hacen falta porque adivina lo que hará una orden leyendo su texto. Al terminar este plan, trabajando en una feature no preguntará nada; preguntará dos veces al cerrarla (al juntarla con main y al subirla), y si algo intenta meterla en main sin pedirlo, se parará.

En pocas palabras, las tareas son:

| Tarea | Qué consigue |
|---|---|
| 1, 4 y 5 | El vigilante por fuera de git, que se activa solo al empezar la sesión y no estorba en los tests |
| 2 | Para las subidas a main que llevan el diseño |
| 3 | Para los merges a main en el propio ordenador |
| 6 | atlas deja de preguntar por todo lo demás |
| 7 y 8 | Antes de guardar cambios, los tests que se pasan son los de la carpeta correcta |
| 9 y 10 | Las instrucciones de los agentes y el README cuentan lo nuevo |

Fuera del diseño hay una sola cosa añadida: la tarea 10 sube la versión del plugin de 0.1.0 a 0.2.0, porque sin eso tus otros proyectos no reciben el cambio (README.md:40).

## Ya cubiertos
Ninguno.

## Para la revisión
- 01 c11, 01 c12 y 01 c16: los tests cargan el fichero de entorno en bash y en zsh, pero no abren una sesión de Claude Code. Mirar en una sesión real que el envoltorio llega al principal y a un subagente, al empezar, al retomar, al compactar y tras `/clear`.
- 01 c9: los tests recorren la lista de hooks que tiene la carpeta de atlas; comprobar a mano que esa lista tiene todos los hooks de cliente de `git help hooks`.
- 01 c15 y 01 c19: los tests usan un instalador de mentira. Probar con lefthook de verdad (`npm ci` en un proyecto que lo tenga) que sus hooks quedan en el proyecto y que el control sigue funcionando.
- 01 i3: que con un git anterior a 2.31 el control no actúa no se puede probar aquí (hay 2.53).
- 02 c10: los tests miran lo que devuelve `approval.sh`, no el diálogo. Ver en una sesión real que sale, también en modo automático.
- 02 i1, 02 i2, 02 i6: que el agente sigue el texto solo se ve en un cierre de verdad. El cierre de esta misma feature lo hará la versión instalada (0.1.0), así que el primero con el texto nuevo será el siguiente.
- 01 i2, 01 i3, 02 i1 a i6 y 03 i1: los tests buscan frases concretas; leer los textos enteros.
- El objetivo del brief, no interrumpir, se ve usando la versión nueva unos días en otro proyecto: contar las preguntas de atlas que salgan fuera del cierre (tienen que ser 0).
- Tiempo que añade el envoltorio: medir `git add`, un commit y un rebase de 20 commits, con y sin él.

## Tareas

### Tarea 1 · Envoltorio de git y hooks encadenados
- Cubre: 01 c8, 01 c9, 01 c12, 01 c15, 01 c16, 01 c17, 01 c18, 01 c19
- Quién: atlas:implementer
- Modelo: opus
- Depende de: nada
- Produce:
  - `control/bin/git`: el envoltorio, ejecutable. Su carpeta, `<plugin>/control/bin`, es la que va la primera del `PATH`.
  - `control/path.sh`, para cargar con `source`: `atlas_path_without_control <path>` → imprime ese `PATH` sin ninguna carpeta de envoltorio de atlas, ni de esta versión ni de otra. Una carpeta es de atlas si tiene un `git` ejecutable y al lado `../hook.sh`. El resto queda igual y en el mismo orden.
  - `control/hook.sh`: lo ejecutan todos los ficheros de `control/hooks/`. Si existe `control/checks/<hook>.sh`, lo carga y llama a `atlas_check "$@"` con la entrada del hook en la variable `ATLAS_STDIN`; si devuelve algo distinto de 0, sale con 1 y no llama al hook del proyecto. Mientras corre `atlas_check` y al llamar al hook del proyecto, el ajuste de atlas ya no está en el entorno.
  - `tests/helpers/control.bash`: `with_control` (pone `control/bin` la primera del `PATH`), `make_atlas_repo` (como `make_repo`, con `.claude/atlas.json` `{"base":"main"}` en main y subido), `design_branch <tema>` (crea `atlas/<tema>` con `.atlas/<tema>/BRIEF.md` y un cambio en `src.txt`, en un commit, y deja la rama puesta) y `remote_head <rama>` (el commit de esa rama en `origin.git`).
- En paralelo con: tarea 6, tarea 9, tarea 10
- Ficheros: crear control/bin/git, control/path.sh, control/hook.sh, control/stub, control/hooks/ (un fichero por hook de cliente), tests/helpers/control.bash, tests/git-wrapper.bats; cambiar tests/check.sh (`bash -n` también de los ficheros sin extensión de `control/`)
- Qué hace: un `git` que llama al de verdad, y que en repos con `.claude/atlas.json` le pone los hooks de atlas solo en las órdenes que pueden mover ramas.
- Decide:
  - Pasan tal cual, sin mirar nada: `config`, `rev-parse`, `lfs`, `init`, `clone`, `status`, `log`, `diff`, `show`, `ls-files`, `ls-tree`, `ls-remote`, `cat-file`, `rev-list`, `for-each-ref`, `merge-base`, `describe`, `blame`, `grep`, `shortlog`, `archive`, `check-ignore`, `remote`, `tag`, `add`, `stash`, `help`, `version` y git sin orden. Cualquier otra, también un alias, pasa por el control.
  - Las opciones globales se saltan para encontrar la orden: `-C`, `-c`, `--git-dir`, `--work-tree`, `--namespace`, `--exec-path`, `--config-env` con su valor, y las que no llevan valor.
  - El ajuste se añade detrás de los que ya haya en `GIT_CONFIG_COUNT`, y al quitarlo quedan los demás.
  - La carpeta de hooks del proyecto la averigua el envoltorio una vez y la pasa en `ATLAS_PROJECT_HOOKS`, para que `hook.sh` no llame a git. Una ruta relativa se resuelve desde la carpeta en la que git lanza el hook.
  - Todos los ficheros de `control/hooks/` tienen el contenido de `control/stub`. Antes de usarla, el envoltorio repone los que falten o hayan cambiado y borra los que sobren, escribiendo aparte y renombrando, porque puede haber dos órdenes a la vez.
- Tests (con `with_control`):
  - repo sin `.claude/atlas.json` con un `pre-commit` propio: el commit lo ejecuta una vez y `GIT_CONFIG_COUNT` no llega al hook;
  - repo con atlas.json y `pre-commit`, `commit-msg`, `pre-push`, `post-checkout` y `reference-transaction` propios en `.git/hooks`, en `core.hooksPath=.husky/_` y en una ruta absoluta: cada uno recibe los mismos argumentos y la misma entrada que sin el envoltorio, desde la raíz, una subcarpeta, `git -C` y un worktree;
  - `commit-msg` propio que sale con 1 → el commit falla; hook propio sin permiso de ejecución → no se ejecuta;
  - por cada fichero de `control/hooks/`, llamarlo con un hook propio del mismo nombre → lo ejecuta;
  - `git rev-parse --git-path hooks` → `.git/hooks` y `git config core.hooksPath` → vacío, en la terminal y dentro de un hook propio;
  - instalador de mentira que pregunta la carpeta, renombra `pre-push` a `pre-push.old` y escribe el suyo → escribe en el proyecto y `control/hooks/` queda igual byte a byte;
  - `control/hooks/` (en una copia del plugin) con `pre-push` cambiado, `commit-msg` borrado y `pre-push.old` de más → tras un `git commit` queda como estaba;
  - crear `.claude/atlas.json` a mitad → la orden siguiente ya ejecuta los hooks de atlas;
  - `PATH` con una carpeta de envoltorio que ya no existe → el commit sale con 0 y ejecuta el hook propio;
  - `PATH` con dos envoltorios, este y una copia → `git --version` responde y no se queda en un bucle (`timeout 5`);
  - `GIT_CONFIG_COUNT=1` con `user.name=Otra` → el commit sale con ese autor y los hooks de atlas corren;
  - `atlas_path_without_control "/a:<plugin>/control/bin:/b"` → `/a:/b`.
  - Comando: atlas-test git-wrapper
- Hecha cuando: pasan los tests y `bash tests/check.sh` no da errores.

### Tarea 2 · Control de los push
- Cubre: 01 c1, 01 c2, 01 c3, 01 c4, 01 c5, 01 c6, 01 c7, 01 c10, 01 c14, 01 c19, 02 c4, 02 c13, 02 c14, 02 c15
- Quién: atlas:implementer
- Modelo: opus
- Depende de: tarea 1 (`control/hook.sh` con `atlas_check "$@"` y `ATLAS_STDIN`; `with_control`, `make_atlas_repo`, `design_branch <tema>`, `remote_head <rama>`)
- Produce: `control/lib.sh`, para cargar con `source`:
  - `atlas_control_base` → imprime `base` de `.claude/atlas.json` (`main` si no está); devuelve 2 si falta `jq`;
  - `atlas_control_allowed` → 0 solo si `ATLAS_TO_MAIN` vale `1`;
  - `atlas_brings_design <commit> <commit-excluido>...` → 0 si algún commit que no está en los excluidos toca `.atlas/` (con `--full-history`), 1 si ninguno, 2 si no se puede leer el historial;
  - `atlas_stop_feature <qué-se-ha-parado> <orden-de-ejemplo>` → escribe en stderr el mensaje que ofrece la marca;
  - `atlas_stop_fix <qué-se-ha-parado> <arreglo>` → escribe en stderr el mensaje que no la ofrece.
- En paralelo con: tarea 4, tarea 5, tarea 6, tarea 7, tarea 8, tarea 9, tarea 10
- Ficheros: crear control/lib.sh, control/checks/pre-push.sh, tests/git-push.bats
- Qué hace: bloquea el push que lleva commits con `.atlas/` a la rama principal y deja pasar todo lo demás sin decir nada.
- Tests (con `with_control`, sobre `origin.git` local):
  - `git push -u origin atlas/x` → sale 0, sin `atlas:` en la salida; igual con `git commit -m "$(cat <<'EOF' … EOF)" && git push` en la misma orden y con el texto "emergencia";
  - con `atlas/x` ya subida, `git push origin atlas/x:main`, `r=main; git push origin HEAD:$r`, `git -C "$dir" push origin HEAD:main`, alias `sube=push`, `timeout 60 git push …`, `command git push …`, un script que lo hace y desde un worktree → sale distinto de 0, `remote_head main` no cambia y el mensaje contiene `ATLAS_TO_MAIN=1 git push`;
  - commit que solo toca `src.txt` a main → 0 y sin mensaje; commit nuevo en main después de un cierre ya subido → 0 y sin mensaje;
  - cierre hecho (`merge --no-ff --no-commit`, `git rm -r -f .atlas/x`, commit, todo con `ATLAS_TO_MAIN=1`): `git push origin main` sin marca → bloqueado; con `ATLAS_TO_MAIN=1` → sube; con `ATLAS_TO_MAIN=0` y con `ATLAS_TO_MAIN=yes` → bloqueado;
  - main del remoto con un commit que no está en local, push con `--force` → bloqueado, el mensaje contiene `git fetch` y no contiene `ATLAS_TO_MAIN`; con la marca → pasa el control;
  - sin `jq` (`path_without jq`): push de la rama `feature/y` con diseño → bloqueado, el mensaje contiene `jq` y no contiene `ATLAS_TO_MAIN`; `atlas/x` → 0; `feature/z` sin diseño → 0; `feature/y` con la marca → 0;
  - `git push origin --delete atlas/x` y `git push origin :main` a un remoto que lo permite → el control no los bloquea;
  - remoto vacío: main con un cierre en su historial → bloqueado, y repetido con `ATLAS_TO_MAIN=1` → sube; main sin nada de `.atlas/` → 0;
  - `pre-push` propio que escribe un fichero: en un push bloqueado no lo escribe; en uno que pasa, sí;
  - `control/hooks/pre-push` sustituido por uno que sale con 0 (en una copia del plugin) → el push con diseño a main se bloquea igual;
  - el mensaje de una feature dice qué se ha parado (la rama y `main`), que solo se repita si la persona quiere meterla en la rama principal y que atlas se lo preguntará.
  - Comando: atlas-test git-push
- Hecha cuando: pasan los tests y `bash tests/check.sh` no da errores.

### Tarea 3 · Control de la rama principal local
- Cubre: 02 c1, 02 c2, 02 c3, 02 c5, 02 c6, 02 c7, 02 c8, 02 c9, 02 c13, 02 c14, 02 c15, 02 c16
- Quién: atlas:implementer
- Modelo: opus
- Depende de: tarea 1 (`control/hook.sh`, `with_control`, `make_atlas_repo`, `design_branch <tema>`), tarea 2 (`atlas_control_base`, `atlas_control_allowed`, `atlas_brings_design <commit> <commit-excluido>...`, `atlas_stop_feature <qué-se-ha-parado> <orden-de-ejemplo>`, `atlas_stop_fix <qué-se-ha-parado> <arreglo>`)
- Produce: control/checks/reference-transaction.sh
- En paralelo con: tarea 4, tarea 5, tarea 6, tarea 7, tarea 8, tarea 9, tarea 10
- Ficheros: crear control/checks/reference-transaction.sh, tests/git-main.bats
- Qué hace: para cualquier orden que meta en la rama principal local commits con `.atlas/` que no estén ya en ella ni en la de un remoto.
- Decide:
  - Solo actúa en el estado `prepared`. El valor anterior se lee de la rama y no de la entrada, donde a menudo son ceros; un valor nuevo de ceros (borrado, `pack-refs`) no para nada.
  - Cuenta como "ya en el remoto" `refs/remotes/*/<base>` y también su valor nuevo si llega en la misma entrada.
  - El mensaje depende de si existe `MERGE_HEAD`: un `git commit` parado a mitad de un merge no se deshace, se repite.
  - Si en la entrada no hay ninguna `refs/heads/` fuera de `atlas/*` y `worktree-agent-*`, termina antes de llamar a `git` o a `jq`.
- Tests (con `with_control`, en main salvo que se diga):
  - `git merge atlas/x`, `git merge --no-ff -m x atlas/x`, `b=atlas/x; git merge --no-ff "$b"`, `git pull --no-rebase origin atlas/x`, `git merge --squash atlas/x && git commit -m x`, `git rebase atlas/x` con un commit local en main, `git reset --hard atlas/x`, `git branch -f main atlas/x` desde otra rama, y un heredoc con `it's` seguido de `git merge atlas/x` → main no se mueve y el mensaje contiene `ATLAS_TO_MAIN=1 git`;
  - con un cambio sin preparar en `notas.txt`: tras el fast-forward parado, `git reset --merge`; tras el `--no-ff` parado, `git merge --abort`; tras el rebase parado (con `rebase.autoStash=true`), `git rebase --abort` → `git status` no muestra ninguna operación a medias y el cambio de `notas.txt` sigue ahí;
  - mensaje sin `MERGE_HEAD` (tras el fast-forward parado): nombra `git rebase --abort`, `git merge --abort` y `git reset --merge`, cada uno con lo que tiene que mostrar `git status`; de `git reset --merge` avisa de que descarta lo ya preparado y de que no es para un `git commit` parado;
  - mensaje con `MERGE_HEAD` (el `git commit` del cierre parado): ofrece repetir el commit con la marca y, si no se quiere, `git merge --abort`; no contiene `reset --merge`; dice qué se ha parado, que solo se repita si la persona quiere meterla en la rama principal y que atlas se lo preguntará, con el ejemplo `ATLAS_TO_MAIN=1 git commit`. El mensaje de las órdenes de c1 dice lo mismo, con su ejemplo;
  - con la marca justo delante del `git`: `ATLAS_TO_MAIN=1 git merge atlas/x`, `ATLAS_TO_MAIN=1 git merge --no-ff -m x atlas/x`, `ATLAS_TO_MAIN=1 git pull --no-rebase origin atlas/x` y `ATLAS_TO_MAIN=1 git branch -f main atlas/x` desde otra rama → 0 y main se mueve;
  - cierre: `git merge --no-ff --no-commit atlas/x` → 0; `git rm -r -f .atlas/x`; `git commit -m c` → parado, `MERGE_HEAD` sigue y main no se mueve; `ATLAS_TO_MAIN=1 git commit -m c` → 0, 2 padres y sin `.atlas/` en el árbol; con `ATLAS_TO_MAIN=2` → parado;
  - sin parar nada: commit normal en main; en otro clon atrasado, traer el cierre con `git pull --ff-only`, con `git pull --rebase` y un commit local, y con `git fetch origin main:main` sin un fetch antes; push de un commit posterior a un cierre ya subido; `git pack-refs --all`;
  - sin parar nada: crear `atlas/y` y un worktree con `worktree-agent-1` desde una rama con diseño, hacer commit en los dos, juntarlas y traer main;
  - repo sin `.claude/atlas.json`: `git merge atlas/x` → 0;
  - sin `jq`: meter el diseño en `develop` → parado, el mensaje contiene `jq` y no contiene `ATLAS_TO_MAIN`; commit con diseño en `atlas/x` y en `worktree-agent-1` → 0; `develop` con la marca → 0;
  - borrado el objeto de un commit intermedio de `atlas/x`, moverla a main → parado, el mensaje dice que no se puede leer el historial y no contiene `ATLAS_TO_MAIN`; con la marca, el control no la para;
  - `control/hooks/reference-transaction prepared` con una entrada que solo mueve `refs/heads/atlas/x` y `refs/tags/v1`, y `git` y `jq` de mentira que dejan rastro → sale 0 y no hay rastro.
  - Comando: atlas-test git-main
- Hecha cuando: pasan los tests y `bash tests/check.sh` no da errores.

### Tarea 4 · Activar el envoltorio al empezar la sesión
- Cubre: 01 c11, 01 c12
- Quién: atlas:implementer
- Modelo: sonnet
- Depende de: tarea 1 (`<plugin>/control/bin`; `control/path.sh` con `atlas_path_without_control <path>`)
- Produce: scripts/hooks/git-control.sh, hook `SessionStart`
- En paralelo con: tarea 2, tarea 3, tarea 5, tarea 6, tarea 7, tarea 8, tarea 9, tarea 10
- Ficheros: crear scripts/hooks/git-control.sh, tests/git-control.bats; cambiar hooks/hooks.json (segundo hook de `SessionStart`, sin `matcher` ni `onFailure`), tests/hooks-json.bats (de 8 a 9 hooks)
- Qué hace: escribe en `CLAUDE_ENV_FILE` lo que pone `control/bin` la primera del `PATH`, en cualquier sesión.
- Decide: va en un script aparte, y no en `phase.sh`, porque ese termina antes cuando no hay repo, diseño o `jq`. No escribe nada en la salida y siempre sale con 0; sin `CLAUDE_ENV_FILE` no hace nada.
- Tests:
  - carpeta con atlas.json, sin él y sin repo, y sin `jq` → al cargar el fichero con `PATH=/usr/bin:/bin`, el `PATH` es `<plugin>/control/bin:/usr/bin:/bin`;
  - el hook corre dos veces sobre el mismo fichero, y sobre dos ficheros que se cargan uno detrás de otro → la carpeta aparece una vez y la primera; en bash y, si está instalado, en zsh;
  - `PATH` que ya trae el envoltorio de otra versión → el de esta queda el primero;
  - ruta del plugin con un espacio → funciona;
  - un fichero con una línea de otro hook → la conserva;
  - sin `CLAUDE_ENV_FILE` → sale 0 y sin salida.
  - Comando: atlas-test git-control hooks-json
- Hecha cuando: pasan los tests y `bash tests/check.sh` no da errores.

### Tarea 5 · Los tests del proyecto, sin el envoltorio
- Cubre: 01 c13
- Quién: atlas:implementer
- Modelo: sonnet
- Depende de: tarea 1 (`control/path.sh` con `atlas_path_without_control <path>`; `with_control`)
- Produce: nada que usen otras tareas
- En paralelo con: tarea 2, tarea 3, tarea 4, tarea 6, tarea 7, tarea 8, tarea 9, tarea 10
- Ficheros: cambiar bin/atlas-test, tests/atlas-test.bats, tests/helpers/common.bash
- Qué hace: `atlas-test` lanza `check` y la suite con el `PATH` sin el envoltorio y sin el ajuste de atlas, si lo hereda.
- Decide: `tests/helpers/common.bash` quita también el envoltorio al cargarse, para que la suite de atlas dé lo mismo lanzada con `bash tests/run.sh` dentro de una sesión. `with_control` lo vuelve a poner en los tests que lo necesitan.
- Tests:
  - con el envoltorio en el `PATH`, `test` que crea un repo con atlas.json y un `core.hooksPath` propio, hace commit con `.atlas/` y lo sube a su main → sale 0 y `command -v git` es el de verdad;
  - lo mismo en `check`;
  - `GIT_CONFIG_COUNT=2` con `user.name=Otra` y el ajuste de atlas → la suite ve `user.name=Otra` y `git config core.hooksPath` vacío;
  - `GIT_CONFIG_COUNT=1` con un `core.hooksPath` que no es de atlas → la suite lo ve igual;
  - los 11 tests que ya hay siguen pasando.
  - Comando: atlas-test atlas-test
- Hecha cuando: pasan los tests y la suite entera.

### Tarea 6 · atlas solo pregunta al ver la marca
- Cubre: 02 c10, 02 c11
- Quién: atlas:implementer
- Modelo: sonnet
- Depende de: nada
- Produce: `approval.sh` sin usar `scripts/hooks/cmd.sh`, que queda solo para `before-commit.sh`
- En paralelo con: tarea 1, tarea 2, tarea 3, tarea 4, tarea 5, tarea 9, tarea 10
- Ficheros: cambiar scripts/hooks/approval.sh, tests/approval.bats
- Qué hace: pregunta si la orden contiene `ATLAS_TO_MAIN` y, si no, no dice nada.
- Decide: no llama a git, no mira si el proyecto usa atlas ni a qué rama va la orden. Sin `jq` busca la marca en la entrada tal como llega. Se quitan `check_merge`, `check_push`, `pushes_atlas` y lo que solo ellas usan, con sus tests (approval.bats:44, 49, 63, 71, 97, 105 y 147; la 134 cambia).
- Tests:
  - `ATLAS_TO_MAIN=1 git push origin main`, `export ATLAS_TO_MAIN=1; git push`, `ATLAS_TO_MAIN="1" git commit -m x` y un heredoc seguido de `ATLAS_TO_MAIN=1 git commit` → `permissionDecision` es `ask` y el motivo dice que la orden mete una feature en la rama principal; los mismos sin `jq` → `ask`, con JSON válido;
  - sin la marca, con y sin `jq`, en un repo con atlas.json y en main → salida vacía y código 0: `git push origin main`, `git merge atlas/x`, `(git push origin atlas/x)`, `git switch main && git merge atlas/x`, `git checkout -- f && git push`, un heredoc con "salida de emergencia", `git commit -m "$(cat <<'EOF' … EOF)" && git push`, `echo $(date)`.
  - Comando: atlas-test approval
- Hecha cuando: pasan los tests y en `approval.sh` no queda ninguna llamada a `atlas_git_calls`.

### Tarea 7 · El lector de órdenes sabe qué no sabe
- Cubre: 03 c4, 03 c5, 03 c7, 03 c8, 03 c9, 03 c10, 03 c13
- Quién: atlas:implementer
- Modelo: opus
- Depende de: tarea 6 (`approval.sh` ya no usa `scripts/hooks/cmd.sh`)
- Produce: `atlas_git_calls '<orden>' [carpeta]`, con el mismo formato `<suborden>\t<carpeta>\t<resto>` y dos cambios:
  - la carpeta vale `?` cuando no se sabe;
  - la primera línea `?` sola queda solo para una orden que no se puede leer hasta el final.
- En paralelo con: tarea 1, tarea 2, tarea 3, tarea 4, tarea 5, tarea 9, tarea 10
- Ficheros: cambiar scripts/hooks/cmd.sh, scripts/hooks/before-commit.sh (solo adaptarlo al formato nuevo: una carpeta `?` se trata como la de la sesión, como hasta ahora), tests/cmd.bats, tests/before-commit.bats (la línea 201 pasa a "no corre nada")
- Qué hace: el lector entra en `( )`, `$( )`, acentos graves, `if` y `for`, se salta el cuerpo de los heredocs y dice en cada llamada a git si sabe la carpeta.
- Decide:
  - Carpeta desconocida: una expansión (`$x`, `${x}`, `$(…)`, acentos graves) o un patrón en `cd`, `pushd` o `-C`; `cd -`, `popd`. Conocida: ruta escrita tal cual, `~` al principio, `cd` solo, `cd /ruta || exit 1`. Un `$` entre comillas simples es texto.
  - `( )`, `$( )`, los acentos graves y cada parte de una tubería no cambian la carpeta de lo que sigue; `{ }` sí.
  - `git commit` sin comillas detrás de un programa desconocido sale como una llamada `commit`. Dentro de un argumento entre comillas no sale, salvo en `bash -c`, `sh -c` y `zsh -c`.
  - Se mantiene el límite de 8 niveles; pasarlo, o una comilla sin cerrar, da la línea `?`.
- Tests (salida de `atlas_git_calls`; «vacía» es sin líneas):
  - `cd "$x" && git commit -m a` → `commit`, carpeta `?`; `git -C "$x" commit` → `?`; `cd "$(pwd)/a" && git commit` → `?`; `cd - && git commit` → `?`; `cd a* && git commit` → `?`;
  - `cd "$x"; cd /r && git commit` → `/r`; `cd /r || exit 1; git commit` → `/r`; `cd a | cat; git commit` → carpeta vacía; `cd '/a$b' && git commit` → `/a$b`;
  - `(cd "$x" && ls); git commit` y `d=$(cd "$x" && pwd); git commit` → carpeta vacía; `{ cd /r; git commit; }` → `/r`;
  - `(git commit -m x)`, `x=$(git commit -m x)`, `if true; then git commit; fi`, `for i in a; do git commit; done` → una línea `commit`;
  - `cd /w && timeout 60 git commit` → `commit` en `/w`; `ls | xargs git commit` y `echo git commit` → `commit`; `grep -rn "git commit" skills/` → vacía; `zsh -c "git commit"` → `commit`;
  - `git -C "$x" log --grep commit --since "$(date +%F)"` → solo `log`; `cd "$x" && ls` → vacía;
  - `cat > f <<'EOF'` con `cd "$dir"`, `git commit` e `it's` en el cuerpo, y detrás `git commit -m a` → una sola línea `commit`, carpeta vacía; igual con `<<EOF`, con `<<-EOF` y tabuladores, y con `<<A <<B` en la misma línea; y seguido de `cd "$x" && git commit` → `?`;
  - `bash <<'EOF'`, `sh <<EOF` y `cat <<EOF | bash` con `git commit -m x` en el cuerpo → una línea `commit`;
  - `git commit -m "$(cat <<'EOF' … EOF)" && git push` con `pantalla de 15" nueva`, `it's`, `(a`, un acento grave y `cd "$x"` en el mensaje → `commit` y `push`, carpeta vacía y sin línea `?`;
  - `git commit -m "abierta` → primera línea `?`; 9 `bash -c` anidados → primera línea `?`;
  - un heredoc de 75 KB se lee en menos de 5 s;
  - en `before-commit.bats`: `(cd a && git log --grep commit)` → no corre nada; las demás formas de la 183 siguen pasando los tests.
  - Comando: atlas-test cmd before-commit
- Hecha cuando: pasan los tests y la cabecera de `cmd.sh` describe el formato nuevo.

### Tarea 8 · Sin saber la carpeta, no hay commit
- Cubre: 03 c1, 03 c2, 03 c3, 03 c4, 03 c5, 03 c6, 03 c7, 03 c8, 03 c9, 03 c10, 03 c11, 03 c12, 03 c13
- Quién: atlas:implementer
- Modelo: sonnet
- Depende de: tarea 7 (`atlas_git_calls '<orden>' [carpeta]`, carpeta `?` y primera línea `?`)
- Produce: nada que usen otras tareas
- En paralelo con: tarea 1, tarea 2, tarea 3, tarea 4, tarea 5, tarea 9, tarea 10
- Ficheros: cambiar scripts/hooks/before-commit.sh, tests/before-commit.bats
- Qué hace: bloquea (código 2, mensaje en stderr) el commit cuya carpeta no se sabe y pide repetirlo con la carpeta escrita.
- Decide: «proyecto con atlas» es que el repo de la carpeta de la sesión tiene `.claude/atlas.json`; se mira que el fichero exista, sin `jq`. El bloqueo se decide antes de pasar ningún test. El test de la línea 263 (sin `jq` y sin diseño) se invierte.
- Tests (la suite de mentira deja rastro cuando corre):
  - sesión en un repo con atlas.json, con diseño y sin él: `cd "$x" && git commit -m a`, `git -C "$x" commit -m a`, `cd "$(pwd)/a" && git commit -m a`, `cd - && git commit -m a` → código 2, sin rastro de la suite, y el mensaje dice que se repita con la carpeta escrita tal cual;
  - `git -C <worktree con diseño> commit`, `cd ~/proyecto && git commit` (con `HOME` de prueba) y `cd <worktree> || exit 1; git commit` → la suite corre en ese repo; suite roja → código 2; carpeta de un repo sin diseño → código 0 y sin rastro;
  - sesión en un repo sin atlas.json: `cd "$x" && git commit -m a` → 0;
  - `cd "$x" && ls`, `git -C "$x" log --grep commit --since "$(date +%F)"` y `grep -rn "git commit" skills/` → 0 y sin rastro; `echo git commit` → corre la suite;
  - `git commit -m a; cd "$x" && git commit -m b` → 2 y sin rastro; `cd "$x"; cd <repo> && git commit` → corre en `<repo>`;
  - heredoc que escribe un script con `cd "$dir"` y `git commit`, y detrás `git commit` → corre la suite una vez, en la carpeta de la sesión; detrás `cd "$x" && git commit` → 2;
  - `cat <<EOF | bash` con un commit → corre la suite;
  - `cd <worktree> && timeout 60 git commit` desde otro repo con diseño → corre la del worktree y no la de la sesión; `(cd "$x" && ls); git commit` → corre la de la sesión;
  - `git commit -m "$(cat <<'EOF' … EOF)"` con `15"`, `it's`, `(`, un acento grave y `cd "$x"` → corre la suite en la sesión;
  - `git commit -m "abierta` y un `git commit` dentro de 9 `bash -c` anidados, con atlas.json → 2, sin rastro, y el mensaje pide una orden más simple; sin atlas.json → 0;
  - sin `jq`, con atlas.json, con diseño en marcha y sin él: entrada con `commit` → 2 y el mensaje nombra `jq`; sin la palabra → 0; sin atlas.json → 0.
  - Comando: atlas-test before-commit
- Hecha cuando: pasan los tests y la cabecera de `before-commit.sh` cuenta los bloqueos nuevos.

### Tarea 9 · El cierre con la marca
- Cubre: 02 i1, 02 i2, 02 i5, 02 i6
- Quién: atlas:implementer
- Modelo: opus
- Depende de: nada
- Produce: nada que usen otras tareas
- En paralelo con: tarea 1, tarea 2, tarea 3, tarea 4, tarea 5, tarea 6, tarea 7, tarea 8, tarea 10
- Ficheros: cambiar skills/close/SKILL.md (líneas 27, 30, 68, 74, 88, 121-137 y 154), tests/skills/close.bats
- Qué hace: el cierre pone `ATLAS_TO_MAIN=1` justo delante del `git commit` que guarda el merge y del `git push` a la rama principal, y dice qué hacer ante un no y ante un cierre propio sin subir.
- Tests: el texto contiene `ATLAS_TO_MAIN=1 git commit`, `ATLAS_TO_MAIN=1 git push origin <base>`, `git merge --abort`, `git reset --keep origin/<base>`, `--no-verify`, `core.hooksPath`, `gh pr merge` y `/usr/bin/git`; no contiene `the approval hook looks at the branch before anything runs` ni `runs \`atlas-test\` on this commit`; las frases que ya comprueba close.bats siguen. Comando: atlas-test skills/close style
- Hecha cuando: pasan los tests y el texto cumple i1, i2, i5 e i6 enteras, en los modos `merge` y `pr`.

### Tarea 10 · Los demás textos y la versión
- Cubre: 01 i2, 01 i3, 02 i3, 02 i4, 02 i5, 03 i1
- Quién: atlas:implementer
- Modelo: sonnet
- Depende de: nada
- Produce: nada que usen otras tareas
- En paralelo con: tarea 1, tarea 2, tarea 3, tarea 4, tarea 5, tarea 6, tarea 7, tarea 8, tarea 9
- Ficheros: cambiar README.md (líneas 15-21 y 47), skills/init/SKILL.md (líneas 3, 14 y 28-33), skills/understand/SKILL.md (97), skills/design/SKILL.md (134), protocols/execute.md (97 y 200), .claude-plugin/plugin.json, package.json, package-lock.json, tests/readme.bats, tests/skills/init.bats, tests/skills/understand.bats, tests/skills/design.bats, tests/protocols/execute.bats
- Qué hace: pone al día lo que dicen del aviso, de git 2.31, de `jq` y de abrir una sesión nueva, y sube la versión a 0.2.0.
- Tests:
  - README.md contiene `git 2.31` y `claude --resume`, y no contiene `/reload-plugins`;
  - skills/init/SKILL.md contiene `2.31` y `git --version`, y no contiene `while a design is in progress, they block commits`;
  - understand, design y execute.md contienen `ATLAS_TO_MAIN` y no contienen `only asks about what goes to the main branch` ni `the only thing atlas's approval hook asks about`;
  - execute.md contiene `--no-verify`, `core.hooksPath`, `gh pr merge` y `/usr/bin/git`;
  - la versión es `0.2.0` en plugin.json, package.json y package-lock.json.
  - Comando: atlas-test readme skills/init skills/understand skills/design protocols/execute style plugin
- Hecha cuando: pasan los tests y los textos cumplen enteras las instrucciones que cubre.
