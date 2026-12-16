---
depends_on: [01-control-git, 02-aviso]
---
# 03 · El control de antes del commit

`before-commit.sh` pasa los tests antes de cada commit de una feature. Si no puede saber en qué carpeta se hace el commit, lo bloquea y le pide a Claude que repita la orden con la carpeta escrita tal cual. A la persona no se le pregunta nada. Hoy, en ese caso, pasa los tests de la carpeta de la sesión, que puede no ser la del commit, o ninguno si ahí no hay un diseño en marcha (#9).

**Qué es no saber la carpeta.** El commit va detrás de un `cd` que no se puede seguir, o con un `git -C`, cuya carpeta lleva una variable, un `$(…)` u otra cosa que solo se conoce al ejecutar (`cd -`, `popd`, `cd a*`). El lector de órdenes (`cmd.sh`) lo dice en cada llamada a git, en vez de dar la carpeta anterior como buena. Sí se saben las rutas escritas tal cual, también en `cd /ruta || exit 1`, `~` al principio y `cd` solo, que es la carpeta personal. Un `cd` dentro de una tubería (`cd a | cat`) no cambia la carpeta de lo que sigue.

**Los heredocs.** El lector se salta el cuerpo de un heredoc, porque es texto y no órdenes, salvo que se lo pase a `bash` o `sh`. Vale también para el que va dentro de `"$(cat <<'EOF' … EOF)"`, la forma habitual de un mensaje de commit largo. Sin esto, escribir un script que contiene `cd "$dir"` bloquearía el commit que va después, y un apóstrofo o unas comillas en el texto esconderían lo que sigue.

**Qué commits ve.** El lector también encuentra los commits que van dentro de `( … )`, `$( … )`, `if` o `for`, y los que van detrás de un programa que no conoce (`timeout 60 git commit`). Cada uno se trata por su propia carpeta, y que otra parte de la orden no se entienda no cambia nada.

Lo demás queda como en la v1: qué commits no necesitan tests y qué se ejecuta.

## Criterios
- c1. Dada una sesión en un proyecto con `.claude/atlas.json`, haya o no un diseño en marcha, cuando llega un commit cuya carpeta no se sabe (`cd "$x" && git commit`, `git -C "$x" commit`, `cd "$(pwd)/a" && git commit`, `cd - && git commit`), entonces se bloquea sin pasar los tests y el mensaje dice a Claude que repita la orden con la carpeta escrita tal cual.
  No debe: pasar los tests de otra carpeta y dar el commit por bueno, ni preguntar a la persona.
- c2. Dado el commit de c1 repetido con la carpeta escrita (`git -C /ruta/al/worktree commit`, `cd ~/proyecto && git commit`, `cd /ruta || exit 1; git commit`), cuando llega, entonces se pasan los tests en el repo de esa carpeta si tiene un diseño en marcha, y si no lo tiene se deja pasar.
- c3. Dada una sesión en una carpeta sin `.claude/atlas.json`, cuando llega un commit cuya carpeta no se sabe, entonces se deja pasar.
- c4. Dada una orden sin ningún commit, cuando llega, entonces no se bloquea ni se pasan los tests, aunque no se sepa la carpeta, haya un `$(…)` o aparezca la palabra `commit` (`cd "$x" && ls`, `git -C "$x" log --grep commit --since "$(date +%F)"`). La excepción es `git commit` escrito detrás de un programa que el lector no conoce, como `echo git commit`: cuenta como un commit (c9). Dentro de un argumento entre comillas no cuenta (`grep -rn "git commit" skills/`), salvo que el programa sea una terminal que lo ejecuta (`bash -c`, `sh -c`, `zsh -c`).
- c5. Dado un `cd` que no se puede seguir y después otro a una ruta absoluta escrita tal cual, cuando detrás va un commit, entonces la carpeta se sabe y es la segunda.
- c6. Dada una orden con varios commits, cuando no se sabe la carpeta de uno, entonces se bloquea la orden entera.
- c7. Dada una orden que escribe un fichero con un heredoc cuyo cuerpo contiene `cd "$dir"`, `git commit` o un apóstrofo suelto, cuando detrás va un `git commit`, entonces se pasan los tests en la carpeta de ese commit; y si detrás va `cd "$x" && git commit`, se bloquea como en c1. Vale con `<<EOF`, `<<'EOF'` y `<<-EOF`, y con varios heredocs en la misma línea.
- c13. Dado un `git commit -m "$(cat <<'EOF' … EOF)"` cuyo mensaje contiene unas comillas sueltas (`pantalla de 15" nueva`), un apóstrofo, paréntesis, un acento grave o `cd "$x"`, cuando llega, entonces se pasan los tests en la carpeta de ese commit.
  No debe: bloquearse como una orden que no se puede leer (c11).
- c8. Dado un heredoc que se pasa a `bash` o a `sh`, directamente o por una tubería (`cat <<EOF | bash`), cuando su cuerpo contiene un commit, entonces se trata como un commit de la orden.
- c9. Dado un commit dentro de `( … )`, `$( … )`, `if` o `for`, o escrito sin comillas detrás de un programa que el lector no conoce (`timeout 60 git commit`, `xargs git commit`), cuando llega, entonces se trata como cualquier otro commit de la orden, con la carpeta en la que está en ese punto: c1 si no se sabe y c2 si se sabe.
  No debe: pasar los tests de la carpeta de la sesión si el commit va en otra (`cd /ruta/al/worktree && timeout 60 git commit`).
- c10. Dado un `cd` dentro de `( … )` o de `$( … )`, cuando detrás, ya fuera, va un commit, entonces ese `cd` no cambia su carpeta.
- c11. Dada una orden que el lector no puede leer hasta el final (una comilla sin cerrar, demasiados niveles) y que contiene las palabras `git` y `commit`, cuando la sesión está en un proyecto con `.claude/atlas.json`, entonces se bloquea y el mensaje pide a Claude una orden más simple.
- c12. Dado que falta `jq` y una sesión en un proyecto con `.claude/atlas.json`, haya o no un diseño en marcha, cuando llega una orden con la palabra `commit`, entonces se bloquea y el mensaje dice que falta `jq`.

## Instrucciones
- i1. `skills/init/SKILL.md`: donde explica qué pasa si falta `jq`, dice que en un proyecto con atlas se bloquean los commits, haya o no un diseño en marcha, y lo que llevaría un diseño a otra rama (01 y 02).

## Decisiones
- 2026-12-16: si no se sabe la carpeta del commit, se bloquea y lo repite Claude. Se descartó pasar los tests siempre, como decía la #9, porque sin saber la carpeta se pasarían los de otro sitio y darían por bueno algo sin probar; y preguntar a la persona, porque no tiene cómo saberlo y el objetivo es no interrumpirla.
- 2026-12-16: "ante la duda, pasar los tests" (v1) queda así: si puede haber un commit escondido detrás de un programa desconocido, se trata como un commit en la carpeta de ese punto; si lo que no se sabe es la carpeta, o la orden no se puede leer entera, se bloquea. Se descartó pasar los tests en la carpeta de la sesión por cualquier parte que no se entienda, como en la v1, porque podían ser los de otro sitio, y porque corrían también en muchas órdenes sin ningún commit. Se acepta que `echo git commit` pase los tests sin hacer falta, porque no se distingue de `timeout 60 git commit` sin una lista de programas, que nunca estaría completa. También se acepta lo contrario, que entre sin tests un commit escrito entre comillas para un programa que no es una terminal (`flock f -c "git commit"`), porque no se distingue de buscar ese texto con `grep`, que es mucho más frecuente.
- 2026-12-16: este control sigue leyendo la orden antes de ejecutarla, al contrario que 01 y 02. Se descartó un hook `pre-commit` de git, que sabría siempre la carpeta, porque correría dentro de la orden de Bash, que se corta a los 2 minutos si no se le da más tiempo, y una suite puede tardar más.
- 2026-12-16: solo se bloquea en sesiones abiertas en un proyecto con `.claude/atlas.json`. Porque el plugin está activo en todas las sesiones y no debe estorbar en proyectos que no usan atlas. Se acepta que, desde una sesión abierta fuera de atlas, entre sin tests un commit en un proyecto con atlas cuya carpeta no se sabe: ahí deja de valer el punto del brief que pide que no entre (#9).
- 2026-12-16: cambian dos comportamientos que la v1 fija en sus tests (`tests/before-commit.bats`): sin `jq` y sin diseño en marcha, un commit ya no pasa (c12), y `(cd a && git log --grep commit)` ya no pasa los tests (c4). Esos tests se cambian, no el código nuevo.
