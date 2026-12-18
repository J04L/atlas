---
depends_on: [01-los-dos-comandos, 02-texto-de-la-issue, 03-fork-y-archivar]
---
# 04 · Cómo entra en atlas

Dónde va cada pieza de la feature dentro del plugin, cómo se prueba y qué cambia en lo que ya existe. Atlas tiene por primera vez un mod (03), en TypeScript, que registra los comandos `/atlas-backlog` y `/atlas-report`. Sus instrucciones (01, 02 y 03) son dos textos de `protocols/`: `protocols/atlas-backlog.md` para `/atlas-backlog` y `protocols/atlas-report.md` para `/atlas-report`; cada instrucción de esas partes nombra el fichero o los dos ficheros donde va. El formato de las issues queda escrito solo en `formats.md`, y la versión de atlas sube a 0.3.0.

## Criterios
- c1. Dado `hooks/hooks.json`, cuando se lee, entonces tiene la clave `"modules"` con `["./commands.ts"]` al mismo nivel que `"hooks"`, y los nueve hooks de `"hooks"` siguen como estaban.
  No puede: que el mod esté dentro de `"hooks"`, donde rompería `tests/hooks-json.bats`.
- c2. Dado el mod `hooks/commands.ts`, cuando se carga, entonces registra exactamente dos comandos, `atlas-backlog` y `atlas-report`.
- c3. Dado el mod, cuando abre un fork o trabaja la issue en la propia sesión (03 c3, c4), entonces el encargo nombra la ruta completa de las instrucciones dentro de la instalación de atlas (`<raíz del plugin>/protocols/atlas-backlog.md` o `<raíz del plugin>/protocols/atlas-report.md`), tomada de `$.plugin.root`.
- c4. Dado el plugin, cuando se pasa la suite (`tests/run.sh`), entonces un test de bats ejecuta `claude plugin test` sobre el plugin y falla si alguno de los tests del mod falla. Si el comando `claude` no está instalado, el test falla con un mensaje que dice que los tests del mod necesitan `claude`.
  No puede: saltarse sin avisar.
- c5. Dado el plugin con el mod, cuando se ejecuta `claude plugin validate .`, entonces termina sin error y su salida no contiene la palabra "error", como exige hoy `tests/package.bats`.
  No puede: que el mod o sus tests tengan avisos de tipos, porque `validate` los imprime como "error TS…" aunque termine bien (por ejemplo, usar `setTimeout` o `console`, que no están en los tipos de los mods; para esperar, `$.clock.sleep`).
- c6. Dados `protocols/atlas-backlog.md` y `protocols/atlas-report.md`, cuando se leen, entonces existen y no contienen `CLAUDE_PLUGIN_ROOT`, igual que los demás textos de `protocols/`.
- c7. Dado el plugin, cuando se cuentan las skills y los agentes, entonces siguen siendo las siete skills y los siete agentes de hoy.
- c8. Dados `.claude-plugin/plugin.json`, `package.json` y `package-lock.json`, cuando se leen, entonces la versión es 0.3.0, y `tests/readme.bats` la comprueba.
- c9. Dado `skills/design/formats.md`, cuando se lee la sección de la issue del backlog, entonces nombra los cinco campos de 02 i1 ("What", "From", "Not now, because", "Makes sense when" y "Questions").
- c10. Dado `skills/review/SKILL.md`, cuando se lee, entonces cita `formats.md` para el formato de la issue, sigue diciendo `--label atlas` y no repite los campos del formato (ni "Ahora no, porque" ni "Not now, because").
- c11. Dado `README.md`, cuando se lee, entonces la tabla de comandos incluye `/atlas-backlog` y `/atlas-report`, y dice que solo funcionan en la app de escritorio, que fuera de ella avisan y repiten la idea, y que escritos mientras el agente trabaja se ejecutan al terminar su turno.
- c12. Dados `skills/design/SKILL.md` y `skills/init/SKILL.md`, cuando se leen, entonces citan `formats.md` para el formato de la issue y no repiten sus campos (ni "where it comes from, what it is, why not now" ni los nombres de los campos).

## Instrucciones
- i1. `skills/review/SKILL.md`, sección del backlog: dice cuándo se abre una issue (solo con el sí de la persona) y con qué etiqueta, y para el formato remite a `${CLAUDE_PLUGIN_ROOT}/skills/design/formats.md` en vez de repetirlo con un ejemplo propio.
- i2. `skills/design/SKILL.md`, donde dice cuándo abrir una issue para lo que queda para más adelante: para el cuerpo remite a `formats.md`, que ya cita, en vez de enumerar sus campos.
- i3. `skills/init/SKILL.md`, donde ofrece abrir una issue del backlog: para el cuerpo remite a `${CLAUDE_PLUGIN_ROOT}/skills/design/formats.md` en vez de enumerar sus campos.

## Decisiones
- 2026-12-18: los comandos se llaman `/atlas-backlog` y `/atlas-report`. Un comando registrado por un mod no admite los dos puntos de `/atlas:…`, y con el prefijo `atlas-` aparecen junto al resto de atlas al escribir `/atlas` y es difícil que choquen con comandos de otros plugins. Se descartaron `/backlog` y `/report-issue` por eso.
- 2026-12-18: el mod va en `hooks/commands.ts`, junto a `hooks.json`, que lo declara. En TypeScript porque Claude Code lo carga tal cual, sin compilar ni instalar dependencias, y no lleva `package.json` ni `tsconfig.json` propios, que `tests/check.sh` tendría que validar. No puede ir en `bin/` ni en `control/`, porque `tests/check.sh` pasa `bash -n` a todo lo que hay allí.
- 2026-12-18: las instrucciones van en `protocols/`, porque es donde atlas ya guarda los textos que un agente lee por su ruta (`execute.md`, `debugging.md`), con sus mismas reglas: sin `CLAUDE_PLUGIN_ROOT` dentro, y la ruta completa se la da quien las nombra, aquí el mod.
- 2026-12-18: los tests del mod fallan si no está `claude`, en vez de saltarse, porque quien pasa la suite de atlas está desarrollando atlas con Claude Code, y un test que se salta sin avisar dejaría sin probar la pieza más delicada de la feature. El test de `claude plugin validate`, que hoy se salta, no se cambia en esta feature: queda en la issue #18.
- 2026-12-18: la versión sube a 0.3.0 porque la feature añade dos comandos, y sin cambiar la versión nadie recibe la actualización. La versión mínima de Claude Code sigue en 2.1.330, salvo que el plan encuentre algo de la API de mods que pida más; entonces cambian a la vez `plugin.json`, `tests/plugin.bats` y el README.
- 2026-12-18: el formato de las issues se define solo en `formats.md` (02), y review, design e init remiten a él, porque estaba escrito en varios sitios: review con un ejemplo propio en español y campos distintos, y design e init enumerando los campos antiguos. Nada comprobaba que coincidieran; ahora lo comprueban c10 y c12.
- 2026-12-18: las pruebas que dependen de lo que hace un agente en la app las hace la persona a mano, en la app de escritorio, durante `/atlas:review` y antes de cerrar la feature: las cinco frases del brief (Hecho cuando 4, con lo que espera la 01 de la frase ambigua) y que el cuadro de aceptar ofrezca archivar en un fork y no en la sesión principal (Hecho cuando 5). El plan las apunta en su apartado "Para la revisión", con lo que se espera de cada una. Ningún test puede comprobarlas sin lanzar un modelo, y los evals de las instrucciones quedan fuera de esta feature (#8).
