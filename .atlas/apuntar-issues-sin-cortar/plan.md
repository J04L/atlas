# Plan: apuntar-issues-sin-cortar

Diseño: .atlas/apuntar-issues-sin-cortar

## Ya cubiertos
- 04 c7: ninguna tarea añade skills ni agentes, y `tests/package.bats:19-31` ya exige exactamente las siete skills y los siete agentes de hoy; la suite lo comprueba en cada tarea.

## Para la revisión
Lo hace la persona a mano en la app de escritorio, durante `/atlas:review` (decisión de la 04):
- 01 i3, i4, i5, i8, i11 y 02 i2–i5, las cinco frases del brief (Hecho cuando 4), cada una con `/atlas-backlog` o `/atlas-report` y "Abrir en lugar de esta":
  1. Una idea suelta sin relación con lo que se hacía: la issue se entiende sola y no lleva "From" (ni el campo traducido).
  2. Una idea relacionada con lo que se hacía: "From" dice en qué tarea surgió y "What" recoge lo que se aclaró.
  3. Una frase ambigua: el agente pregunta para aclararla antes de proponer; si la persona dice que la cree igualmente, la issue lleva sus dudas en "Questions".
  4. Un fallo de atlas (`/atlas-report`): "From" con el comando o la fase y la versión de atlas; "What" con lo que hizo atlas, lo que se esperaba y el mensaje exacto; la causa como pregunta; nada del otro proyecto (nombres, rutas, código).
  5. Una idea para atlas (`/atlas-report`): solo las directrices generales.
  En las cinco: el título dice en pocas palabras qué es, los campos van en el idioma de la persona y el orden es "What" primero.
- 01 i8, 03 i2 e i4 (Hecho cuando 5): en un fork, el cuadro ofrece "Crear y archivar esta sesión", "Solo crear", "No crear todavía, falta algo" y "Descartar", y con la primera la sesión acaba archivada; con "Trabajarla aquí" en la sesión principal, el cuadro no ofrece archivar.
- 03 c2, c3, c4 y c9 en la app real (los tests del mod usan dobles): la pregunta lleva el principio de la idea; "Abrir en lugar de esta" y "Abrir al lado" enseñan el fork; "Trabajarla aquí" llega a la propia sesión (el envío después del hook no se ha probado en la app).
- 03 c1 en la app real: al agente principal solo le llega el comando con "(texto apartado por atlas)" y, si toca, la nota; preguntarle después si ve la idea.
- 03 i1 y 01 i11: el fork se desanida solo y no sigue la tarea copiada ni los avisos de fase.
- 03 c7 en la terminal real: la línea gris dice que solo funciona en la app y repite la idea.
- 04 c11 y la decisión de la 03: un comando escrito mientras el agente trabaja se ejecuta al terminar el turno.

## Tareas

### Tarea 1 · El formato de las issues en un solo sitio
- Cubre: 02 i1, 04 c9, 04 c10, 04 c12, 04 i1, 04 i2, 04 i3
- Quién: atlas:implementer
- Modelo: sonnet
- Depende de: nada
- Produce: `skills/design/formats.md` con la sección "A backlog issue" como única definición del formato (campos "What", "From", "Not now, because", "Makes sense when", "Questions", en ese orden)
- En paralelo con: tarea 2, tarea 3, tarea 4
- Ficheros: cambiar skills/design/formats.md, skills/review/SKILL.md, skills/design/SKILL.md, skills/init/SKILL.md, tests/skills/design.bats, tests/skills/review.bats, tests/skills/init.bats
- Qué hace: reescribe la sección "A backlog issue" de `formats.md` según 02 i1 (en inglés; "What" obligatorio y primero; los otros cuatro solo si hay algo que poner; título que dice en pocas palabras qué es; texto y nombres de campos en el idioma de la persona) y hace que review (sección "5. The backlog", líneas 95-108), design (línea 108) e init (línea 77) remitan a ella sin enumerar los campos; review conserva su política, `label \`atlas\`` y `--label atlas`.
- Tests: `formats.md` contiene "What", "From", "Not now, because", "Makes sense when" y "Questions", y sigue sin `CLAUDE_PLUGIN_ROOT`; `skills/review/SKILL.md` contiene `formats.md`, `--label atlas` y "label `atlas`", y no contiene "Ahora no, porque" ni "Not now, because"; `skills/design/SKILL.md` y `skills/init/SKILL.md` contienen `formats.md` y no contienen ninguna de estas cadenas: "where it comes from", "what it is", "why not now", "when it would make sense", "Not now, because", "Makes sense when", ni los nombres de campo escritos como campo: `What:`, `From:`, `Questions:`, `"What"`, `"From"`, `"Questions"` (con los dos puntos o entre comillas, para no tropezar con esas palabras sueltas en el resto del texto). Comando: atlas-test skills/design skills/review skills/init
- Hecha cuando: pasan esos tests y la suite entera.

### Tarea 2 · Las instrucciones de los dos comandos
- Cubre: 01 i1, 01 i2, 01 i3, 01 i4, 01 i5, 01 i6, 01 i7, 01 i8, 01 i9, 01 i10, 01 i11, 02 i2, 02 i3, 02 i4, 02 i5, 03 i1, 03 i2, 03 i3, 03 i4, 04 c6
- Quién: atlas:implementer
- Modelo: opus
- Depende de: nada (los nombres de campo de 02 i1 van tal cual: "What", "From", "Not now, because", "Makes sense when", "Questions")
- Produce: `protocols/atlas-backlog.md` (lo sigue el agente de `/atlas-backlog`) y `protocols/atlas-report.md` (el de `/atlas-report`)
- En paralelo con: tarea 1, tarea 3, tarea 4
- Ficheros: crear protocols/atlas-backlog.md, protocols/atlas-report.md, tests/protocols/atlas-commands.bats
- Qué hace: escribe los dos protocolos en inglés, con cada instrucción de 01, 02 y 03 en el fichero o los dos ficheros que nombra; sin `CLAUDE_PLUGIN_ROOT` dentro: `formats.md` y `.claude-plugin/plugin.json` se nombran relativos a la carpeta del plugin, dos niveles por encima del fichero, como `protocols/execute.md:31`. Las etiquetas del cuadro van literales en español, como en 01 i8, con la indicación de usar el idioma de la persona.
- Tests (con el modelo de `tests/protocols/execute.bats`): los dos existen y no contienen `CLAUDE_PLUGIN_ROOT`; los dos contienen "gh issue create", "--body-file -", "<<'EOF'", "atlas:explorer", "AskUserQuestion", "Crear y archivar esta sesión", "Solo crear", "No crear todavía, falta algo", "Descartar", "mcp__ccd_session_mgmt__detach_session", "gh auth login", "formats.md" y "Questions"; `atlas-backlog.md` contiene ".claude/atlas.json" y "/atlas:init"; `atlas-report.md` contiene "--repo", "plugin.json", "repository" y "version"; `tests/style.bats` sigue pasando. Comando: atlas-test protocols/atlas-commands style
- Hecha cuando: pasan esos tests y la suite entera.

### Tarea 3 · El mod que recibe los comandos
- Cubre: 03 c1, 03 c2, 03 c3, 03 c4, 03 c5, 03 c6, 03 c7, 03 c8, 03 c9, 03 c10, 03 c11, 04 c1, 04 c2, 04 c3, 04 c4, 04 c5
- Quién: atlas:implementer
- Modelo: opus
- Depende de: nada (solo nombra las rutas `protocols/atlas-backlog.md` y `protocols/atlas-report.md`)
- Produce: mod `hooks/commands.ts` que registra `atlas-backlog` y `atlas-report`; `"modules": ["./commands.ts"]` en `hooks/hooks.json`
- En paralelo con: tarea 1, tarea 2, tarea 4
- Ficheros: crear hooks/commands.ts, hooks/commands.test.ts, tests/mod.bats; cambiar hooks/hooks.json, tests/hooks-json.bats
- Qué hace: el mod de la 03 en TypeScript, sin dependencias: quita la idea, pregunta dónde trabajarla, abre y enseña el fork o pasa la idea a la propia sesión, y atrapa todos los fallos; textos fijos literales: "(texto apartado por atlas)" y "La persona ha apuntado una issue en otra sesión. No hace falta hacer nada."; opciones "Abrir en lugar de esta", "Abrir al lado", "Trabajarla aquí" en ese orden; app detectada con `$.session.surface()`; ruta de las instrucciones con `$.plugin.root`; para esperar, `$.clock.sleep`, nunca `setTimeout` ni `console`.
- Tests (en `hooks/commands.test.ts`, con `claude plugin test` y dobles de las herramientas de la app; idea "mi idea de prueba", superficie `desktop` salvo donde se dice):
  - registra exactamente `atlas-backlog` y `atlas-report`;
  - con idea: `$.ui.ask` antes de `mcp__ccd_session__start_session`, pregunta que contiene "mi idea de prueba", opciones en ese orden; el comando sigue con args "(texto apartado por atlas)";
  - "Abrir en lugar de esta": `start_session` con `context: "fork"`, `initiation: "user_asked"`, encargo con la idea y `<raíz>/protocols/atlas-backlog.md` (o `atlas-report.md` con `/atlas-report`) y que la abre el mod de atlas; luego `mcp__ccd_window__open_session_in` con `target: "focus"`; `context` = la nota fija;
  - "Abrir al lado": `target: "split"`;
  - "Trabajarla aquí": no llama a `start_session`; `$.prompt.submit` con la idea y la ruta, después de que el hook devuelve y no dentro, y con el reloj de prueba a menos de 10 s de la respuesta de `$.ui.ask`; si `prompt.submit` falla → `$.ui.log` con la idea;
  - cerrar el cuadro (`ask` rechaza) o texto libre "mejor mañana" → ni `start_session` ni `context`; `$.ui.log` con la idea;
  - `start_session` rechaza → `$.ui.log` con la idea, sin `context`;
  - `start_session` bien y `open_session_in` falla → `$.ui.log` con el nombre de la sesión, `context` = la nota fija;
  - superficie `terminal` → sin `ask`; `$.ui.log` con "app de escritorio" y la idea;
  - sin texto → sin `ask`; `$.ui.log` pide escribir la idea;
  - `/atlas-backlog` sin `.claude/atlas.json` en la raíz de la sesión → sin `ask`; `$.ui.log` con "/atlas:init" y la idea;
  - un error inesperado dentro del hook (por ejemplo, `$.session.root()` rechaza) → args "(texto apartado por atlas)", `$.ui.log` con la idea, `context` con el error y "/atlas-report".
  - `tests/hooks-json.bats`: `.modules` es `["./commands.ts"]` y los nueve hooks siguen igual.
  - `tests/mod.bats`: ejecuta `claude plugin test` sobre el plugin y falla si falla algún test; sin `claude` en el PATH falla con "claude is not installed: the mod's tests need it".
  Comando: atlas-test hooks-json mod package
- Hecha cuando: pasan esos tests y la suite entera, y `claude plugin validate .` termina en 0 sin la palabra "error" en su salida (sin avisos de tipos en el mod ni en sus tests).

### Tarea 4 · README y versión 0.3.0
- Cubre: 04 c8, 04 c11
- Quién: atlas:implementer
- Modelo: haiku
- Depende de: nada
- Produce: versión 0.3.0; `/atlas-backlog` y `/atlas-report` en la tabla del README
- En paralelo con: tarea 1, tarea 2, tarea 3
- Ficheros: cambiar README.md, .claude-plugin/plugin.json, package.json, package-lock.json, tests/readme.bats
- Qué hace: añade las dos filas a la tabla de comandos (README.md:5-13) con una nota en inglés que dice, con estas palabras: "only in the desktop app", que fuera de ella "repeat the idea", y que escritos mientras el agente trabaja "run at the end of its turn"; sube la versión a 0.3.0 en plugin.json:3, package.json:3 y package-lock.json:3 y :9.
- Tests: el test de versión de `tests/readme.bats` (líneas 15-20) pasa a "0.3.0" en los cuatro sitios; un test nuevo exige que README.md contenga "/atlas-backlog", "/atlas-report", "only in the desktop app", "repeat the idea" y "run at the end of its turn". Comando: atlas-test readme plugin
- Hecha cuando: pasan esos tests y la suite entera.
