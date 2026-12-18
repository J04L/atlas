---
depends_on: []
---
# 01 · Los dos comandos

Dos skills que la persona lanza como comando para apuntar una issue mientras trabaja: la del backlog crea la issue en el repositorio del proyecto, y la de atlas la crea en el repositorio de atlas después de que la persona la vea y la acepte. Las dos las redacta el agente de la conversación en la que se escriben, sea la principal o un fork, con lo que se habló y con lo que investigue si hace falta. Cómo se escribe el texto de la issue se decide en 02, el fork en 03, y los nombres, los ficheros y los tests en 04. Aquí se llaman "la skill del backlog" y "la skill de atlas".

## Criterios
- c1. Dado el fichero de la skill del backlog, cuando se lee su frontmatter, entonces `allowed-tools` incluye `Bash(gh issue create:*)`.
- c2. Dado el fichero de la skill de atlas, cuando se lee su frontmatter, entonces `allowed-tools` no incluye ninguna entrada que empiece por `Bash(gh`.
  No puede: que la skill de atlas cree issues sin el diálogo de permiso de Claude Code en los modos que lo muestran.

## Instrucciones
- i1. Skill del backlog: al empezar comprueba que existe `.claude/atlas.json` en la raíz del repositorio. Si falta, dice a la persona que ejecute `/atlas:init` y para, sin crear nada.
- i2. Skill de atlas: funciona en cualquier proyecto, tenga o no `.claude/atlas.json`, y no lo comprueba.
- i3. Las dos skills: si la persona no escribió nada tras el comando, le dice que escriba la idea a continuación del comando y para. Con texto, no hace ninguna pregunta: lo que no esté claro queda escrito como duda en la issue.
- i4. Las dos skills: si la persona habló de la idea antes de usar el comando, la issue recoge lo que se sacó en claro de esa conversación.
- i5. Las dos skills: investigan solo lo necesario para que la issue sea correcta. Si la conversación ya lo cubre, no investigan. Si la idea toca código o ficheros que no se han visto en la conversación, lanzan `atlas:explorer` con pocas preguntas concretas y numeradas. No ejecutan tests, no cambian ficheros y no hacen commits.
- i6. Skill del backlog: crea la issue directamente, sin enseñarla antes, en el repositorio del proyecto en el que se trabaja: `gh issue create --label atlas --title "<título>" --body-file -`, con el cuerpo en un heredoc entre comillas simples (`<<'EOF'`). Después enseña a la persona el enlace, no el cuerpo.
- i7. Skill de atlas: lee `.claude-plugin/plugin.json` de la instalación de atlas (dos carpetas por encima del fichero de la skill), toma `repository` como el repositorio de destino y `version` como la versión de atlas, y crea la issue con `gh issue create --repo <dueño/nombre> --label atlas --title "<título>" --body-file -`, con el cuerpo en un heredoc entre comillas simples.
- i8. Skill de atlas: antes de crear, enseña en la conversación el título y el cuerpo completos y espera un sí explícito. Si la persona pide cambios, enseña la versión nueva y vuelve a esperar; "está bien, pero…" es una corrección, no un sí. Si la descarta, no crea nada y lo dice. No usa AskUserQuestion.
- i9. Las dos skills: el cuerpo de la issue va siempre por la entrada de `gh` (`--body-file -` y un heredoc entre comillas simples), nunca dentro de `--body "..."`.
- i10. Las dos skills: si `gh issue create` falla, dicen a la persona el motivo según la salida de `gh` y cómo arreglarlo (sin sesión: `gh auth login`; falta la etiqueta `atlas` en el proyecto: `/atlas:init`; sin red: revisar la conexión), y enseñan en la conversación el título y el cuerpo completos para volver a intentarlo cuando la persona lo pida. No lo reintentan por su cuenta.

## Decisiones
- 2026-12-18: el cuerpo de la issue va por la entrada de `gh` con un heredoc entre comillas simples, porque el control de commits de atlas (`before-commit.sh`) bloquea una orden que no puede leer, como una comilla suelta, si contiene las palabras `git` y `commit`, y una issue puede hablar de commits. Las comillas simples del heredoc además evitan que `$` y las comillas invertidas se interpreten. Una issue que mencione `ATLAS_TO_MAIN` hará que el control de aprobación de atlas pida confirmación de más; se acepta porque es raro.
- 2026-12-18: la skill del backlog tiene `gh issue create` permitido de antemano y la de atlas no, porque la del backlog crea sin preguntar y un diálogo de permiso sería un paso de más, mientras que la de atlas publica en un repositorio público y el diálogo de permiso de Claude Code es un segundo cierre además del sí en la conversación. En los modos automático y sin permisos ese diálogo no aparece, y entonces solo queda el sí de la persona (i8).
- 2026-12-18: la skill de atlas enseña la issue como texto en la conversación y no con AskUserQuestion ni con un panel, porque todas las confirmaciones de atlas son texto y AskUserQuestion no está disponible en todos los modos. El cuadro de pregunta y el panel se probaron con un mod, que quedó descartado (brief, Fuera).
- 2026-12-18: la skill de atlas toma el repositorio y la versión de `.claude-plugin/plugin.json` en vez de llevar `J04L/atlas` escrito, porque quien use una copia de atlas publicada en otro repositorio debe recibir las issues en su copia, y la versión ya está en ese fichero.
- 2026-12-18: la skill del backlog exige `.claude/atlas.json` porque la etiqueta `atlas` la crea `/atlas:init`; la de atlas no lo exige porque el fallo que se quiere contar puede estar en el propio `/atlas:init`.
- 2026-12-18: el agente investiga solo lo necesario, y con `atlas:explorer` como el resto de atlas. Se descartó investigar siempre, porque tarda y gasta aunque la conversación ya lo cubra, y no investigar nunca, porque una idea sobre código que no salió en la conversación acabaría inventada.
- 2026-12-18: si `gh` falla, el borrador se enseña en la conversación y no se guarda en ningún fichero, porque la issue se escribe en una conversación que sigue abierta, y desde ahí la persona pide reintentar.
