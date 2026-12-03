---
depends_on: []
---
# 01 · understand

`/atlas:understand` es la conversación en la que el agente entiende qué quiere la persona y por qué. Termina cuando lo ha escrito en `BRIEF.md` y la persona dice "sí, es eso". No diseña ni propone soluciones: eso es de 02.

El `BRIEF.md` lo lee `/atlas:design` (02) como punto de partida, y el `atlas:design-checker` como parte de lo cerrado. Después de confirmado, nadie lo toca.

## Cómo va

1. La persona lanza `/atlas:understand`, con su petición o sin ella. Si el proyecto no tiene `.claude/atlas.json`, el agente le dice que lance `/atlas:init` (00) y para.
2. El agente lista los issues abiertos con la etiqueta `atlas` (02) con `gh`. Si alguno tiene que ver con lo que pide la persona, se lo dice y le pregunta si entra en esta feature. Hay tres salidas:
   - **entra**: va al brief con su número ("Retoma #12") y se cerrará con el merge (06);
   - **se descarta**: el agente lo cierra con el motivo;
   - **ahora no**: sigue abierto, para otra feature.

   Los que no tienen que ver se quedan abiertos sin repasarlos.
3. Si la petición toca código que ya existe, el agente lanza `atlas:explorer` antes de preguntar, para no preguntar lo que el código ya responde.
4. El agente pregunta de una en una, en texto. Casi siempre preguntas abiertas, cada una con su motivo y apoyada en la respuesta anterior. Solo pregunta lo que cambia el trabajo.
5. Cuando cree que lo entiende, crea la carpeta del diseño con el script del plugin, escribe `BRIEF.md` y le pide a la persona que lo lea: "¿es eso?". Lo corrige hasta que la persona dice que sí.
6. Al confirmarlo, hace commit del brief y de `_work.yaml`, sube la rama y dice que el siguiente paso es `/atlas:design`. `phase: understand` la apunta en el paso 5, al crear la carpeta: cada fase apunta la suya al empezar (02), y esta no tiene dónde hasta ese momento.

**El script del diseño.** `design.sh new '<tema>'` limpia el tema (minúsculas, sin espacios ni símbolos), crea la rama `atlas/<tema>` desde la rama principal (`base` de `atlas.json`, 00) tal como está en GitHub (`git fetch` y `origin/<base>`), sin que la siga (`--no-track`), se cambia a ella, crea la carpeta `.atlas/<tema>/` y devuelve la ruta. Antes de crear la rama, pasa `atlas-test` en la rama principal: si está en rojo, no la crea, explica qué falla y propone `/atlas:debug` (09), que la crea con `--allow-red` solo si ese rojo pasa a ser el error que va a tratar. La rama nueva no sigue a la rama principal: la primera vez que se sube, se sube con `git push -u origin atlas/<tema>`, para que un `git push` a secas vaya siempre a su propia rama y nunca a la principal. Si hay cambios sin commit, no cambia de rama y avisa. El mismo script tiene `list` (busca las ramas `atlas/*` con su carpeta; lo usan 01, 03 y 05).

## Criterios

Lo que hace `design.sh` es código y se prueba con tests. Lo demás de esta parte lo hace el agente al leer su skill: sus antiguos criterios son instrucciones (2026-12-02).

- c1. (quitado 2026-12-02: pasa a i1.)
- c2. (quitado 2026-12-02: pasa a i2.)
- c3. (quitado 2026-12-02: pasa a i3.)
- c4. (quitado 2026-12-02: pasa a i4.)
- c5. (quitado 2026-12-02: pasa a i5.)
- c6. (quitado 2026-12-02: pasa a i6.)
- c7. (quitado 2026-12-02: pasa a i7.)
- c8. (quitado 2026-12-02: pasa a i8.)
- c9. (quitado 2026-12-02: pasa a i9.)
- c10. (quitado 2026-12-02: pasa a i10.)
- c11. (quitado 2026-12-02: pasa a i11.)
- c12. Dado un tema con mayúsculas, espacios o símbolos ("Exportar CSV!"), cuando se ejecuta `design.sh new '<tema>'` en un repo sin cambios, con la rama principal en verde, entonces limpia el tema (`exportar-csv`), crea la rama `atlas/<tema>` desde la rama `base` de `atlas.json` actualizada, se cambia a ella, crea `.atlas/<tema>/` y devuelve su ruta.
  No debe: crear la rama desde la rama en la que se está si no es `base`.
- c13. (quitado 2026-12-03: mezclaba dos casos; se parte en c16 y c17.)
- c14. Dados cambios sin commit, cuando se ejecuta `design.sh new`, entonces no cambia de rama y avisa.
  No debe: llevarse los cambios a la rama nueva.
- c15. Dadas ramas `atlas/*` en el repo, unas con su carpeta `.atlas/<tema>/` y otras sin ella, cuando se ejecuta `design.sh list`, entonces devuelve las que tienen carpeta, cada una con su ruta.
  No debe: devolver ramas sin carpeta del diseño.
- c16. Dada la rama principal con `atlas-test` en rojo, cuando se ejecuta `design.sh new` sin `--allow-red`, entonces no crea la rama, explica qué falla y propone `/atlas:debug`.
  No debe: crear la rama.
- c17. Dada la rama principal con `atlas-test` en rojo, cuando se ejecuta `design.sh new --allow-red`, entonces crea la rama igual.
  No debe: dejar de avisar de qué falla.
- c18. Dada una rama creada con `design.sh new`, cuando se mira su configuración, entonces no sigue a la rama principal (sin `--track`) y parte del último commit de `origin/<base>`.
  No debe: tener la rama principal como rama de seguimiento.

## Instrucciones

- i1. `skills/understand/SKILL.md`: si la petición toca código que ya existe, lanza `atlas:explorer` antes de la primera pregunta. No pregunta lo que el código ya responde.
- i2. `skills/understand/SKILL.md`: si el proyecto no tiene `.claude/atlas.json`, le dice a la persona que lance `/atlas:init` y para. No prepara el proyecto él ni sigue sin configuración.
- i3. `skills/understand/SKILL.md`: lista los issues abiertos con la etiqueta `atlas` y, por cada uno relacionado con la petición, se lo dice a la persona y le pregunta si entra, se descarta o se queda para más adelante. Si entra, va al brief con su número ("Retoma #12"); si se descarta, lo cierra con el motivo; si es para más adelante, lo deja abierto. No mete ninguno en el brief sin preguntar, ni repasa los que no tienen que ver.
- i4. `skills/understand/SKILL.md`: hace una sola pregunta por mensaje, en texto, con su motivo. No manda listas de preguntas ni usa botones (AskUserQuestion).
- i5. `skills/understand/SKILL.md`: ofrece opciones (a, b…) en texto solo cuando hay que elegir entre caminos que ya se conocen y sabe el porqué de la petición.
- i6. `skills/understand/SKILL.md`: una solución que propone la persona ("hazlo con websockets") va a "Dudas que resolverá el diseño" como pregunta ("La persona propone websockets: ¿es el camino?"). No la discute ni la diseña en 01, ni la escribe como solución.
- i7. `skills/understand/SKILL.md`: si la idea le parece mala, lo dice con su argumento. No se lo calla para llegar antes al "sí, es eso".
- i8. `skills/understand/SKILL.md`: cuando cree que lo entiende, crea la carpeta con `design.sh new`, apunta `phase: understand` en `_work.yaml`, escribe `BRIEF.md` con el formato de 02 y le pide a la persona que lo lea. Si falta Problema, Hecho cuando o Fuera, lo pregunta en vez de suponerlo.
- i9. `skills/understand/SKILL.md`: si la persona corrige el brief, lo cambia y vuelve a pedirle que lo lea. No lo da por bueno sin un "sí" explícito.
- i10. `skills/understand/SKILL.md`: con el "sí, es eso", hace commit de `BRIEF.md` y `_work.yaml`, sube la rama y dice que el siguiente paso es `/atlas:design`. No lanza `/atlas:design` ni empieza a diseñar.
- i11. `skills/understand/SKILL.md`: si `design.sh list` encuentra una rama `atlas/<tema>` con `BRIEF.md` en `phase: understand`, le pregunta a la persona si sigue con ese brief o empieza otro. No crea otra rama sin preguntar.
- i12. `skills/understand/SKILL.md`: la primera vez que sube la rama, lo hace con `git push -u origin atlas/<tema>`.

## Decisiones

- 2026-11-30: se toma la intención de Superpowers (el agente intenta entender a la persona) y el criterio de parada de Anthropic (hasta que el camino esté claro). De ECC no se toma nada, ni la "regla del 1 %": no se inyecta ninguna skill ni regla en cada sesión para forzar su uso. Porque la persona lanza las fases y no hace falta forzar la skill. Lo único que se recuerda al abrir una sesión, y solo con un diseño en marcha, es la fase en la que se estaba (07).
- 2026-12-01: las preguntas son abiertas, con su motivo, de una en una y en texto; opciones solo cuando de verdad hay que elegir entre caminos conocidos. Porque las preguntas de tipo test presuponen que el agente ya conoce las respuestas; si son pocas, cada una se construye mejor sobre la anterior, y varias de golpe acaban pareciendo un cuestionario (se descartó mandar varias por mensaje). No se usa AskUserQuestion, porque está pensada para elegir entre 2 y 4 opciones, no para preguntas abiertas, y en algunos modos no está disponible.
- 2026-11-30: el "sí, es eso" confirma que el agente ha entendido, no que la idea sea buena. Porque persona y agente son un equipo de dos, y el agente tiene que poder decir que algo le parece mal.
- 2026-12-01: el resumen "con nuestras palabras" es el propio `BRIEF.md`, escrito en su carpeta. Porque así se sabe cuándo se termina, la persona y el siguiente agente leen el mismo texto, y si se deja a medias sobrevive.
- 2026-12-01: una solución que trae la persona va a "Dudas que resolverá el diseño", como pregunta. Porque el brief describe el problema y la solución se pone en duda en 02.
- 2026-12-02: `/atlas:understand` comprueba que existe `.claude/atlas.json` y, si no, manda a `/atlas:init` y para. Porque la configuración del proyecto la prepara init (00), y la 01 es la primera fase: si la comprueba aquí, las demás pueden darla por hecha.
- 2026-12-02: el agente lista los issues abiertos con la etiqueta `atlas` al empezar, y cada uno relacionado con la petición tiene tres salidas: entra en la feature (va al brief con su número y se cierra con el merge), se descarta (se cierra con su motivo) o se queda para más adelante (sigue abierto). Porque el momento de retomar lo que se dejó para más adelante es cuando se va a empezar otra cosa, y sin un lector fijo el backlog se olvida; y obligar a elegir entre meterlo o cerrarlo hacía perder ideas buenas. El backlog son issues (02).
- 2026-12-03: el trabajo se hace en una rama nueva `atlas/<tema>` que parte de la rama `base` actualizada, en la carpeta `.atlas/<tema>/`, y las dos las crea un script del plugin, `design.sh new`, no el agente a mano. Porque todo el trabajo de una feature (brief, diseño, plan y código) va junto y viaja entre ordenadores con la rama, y con un script la ruta, el nombre y la configuración salen siempre iguales, como hacen los plugins oficiales. Si el script fallara, Write crea las carpetas intermedias (comprobado en Claude Code 2.1.330). El script no tiene `remove`: el diseño no se quita de la rama, lo deja fuera el merge de 06. La rama parte de la rama principal tal como está en GitHub y no la sigue: si la siguiera, un `git push` a secas iría a la rama principal.
- 2026-12-02: `design.sh new` pasa los tests de la rama principal antes de crear la rama, y no la crea si están en rojo, salvo con `--allow-red` (lo usa `/atlas:debug`). Porque con la suite ya en rojo el hook bloquearía todos los commits de código de la feature; y al estar en el script, no depende de que el agente se acuerde, y solo corre una vez por feature.
- 2026-12-02: al confirmar el brief, el agente hace commit y sube la rama. Porque el brief tiene que estar en el otro ordenador (02).
- 2026-12-02: lo que hace `design.sh` son criterios, porque es un script que se prueba con tests; lo demás de esta parte son instrucciones de la skill (02).
