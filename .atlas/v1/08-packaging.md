---
depends_on: [00-init, 07-guardrails]
---
# 08 · packaging

Cómo es el plugin por dentro, qué necesita para funcionar, cómo se instala y se actualiza, cómo se escriben sus skills y agentes, y dónde vive este diseño cuando se construya. Sin comando.

## Requisitos

- **Claude Code 2.1.330 o posterior.** Todo lo probado para atlas se probó en esa versión.
- **git**, **jq** (lo usan los scripts de los hooks) y **GitHub con `gh`** y la sesión iniciada. Atlas necesita GitHub: lo que va al backlog se abre como issue (02 y 05), y el modo PR de 06 lo usa.
- Lo comprueba `/atlas:init` (00).

## El repo del plugin

Un solo repo, `J04L/atlas` en GitHub, que es a la vez el plugin y su marketplace. En `main` solo está el resultado: el plugin, sin diseños ni nada de la construcción.

```
.claude-plugin/plugin.json        name, version, description, author, repository, engines
.claude-plugin/marketplace.json   name: atlas; un plugin, atlas, con source "./"
skills/init/SKILL.md              /atlas:init
skills/understand/SKILL.md        /atlas:understand
skills/design/SKILL.md            /atlas:design
skills/plan/SKILL.md              /atlas:plan
skills/review/SKILL.md            /atlas:review
skills/close/SKILL.md             /atlas:close
skills/debug/SKILL.md             /atlas:debug (09)
protocols/execute.md              las instrucciones de ejecución que lee el principal al aprobar el plan (04)
protocols/debugging.md            el protocolo que lee el implementador (09)
protocols/debugging/*.md          sus ficheros de referencia, que lee solo si hacen falta (09)
bin/atlas-test                    pasa check y test (07); bin/ queda en el PATH (en los subagentes, sin comprobar, 04)
bin/atlas-criteria                lista los criterios y las instrucciones vigentes de las partes cerradas con su número (03)
agents/explorer.md                atlas:explorer
agents/design-checker.md          atlas:design-checker
agents/design-reviewer.md         atlas:design-reviewer (02)
agents/plan-checker.md            atlas:plan-checker (03)
agents/implementer.md             atlas:implementer
agents/reviewer.md                atlas:reviewer
agents/merger.md                  atlas:merger (06)
hooks/hooks.json                  todos los hooks del catálogo de 07
scripts/design.sh                 new y list (01)
scripts/hooks/*.sh                un script por hook
```

- **`plugin.json`**: `name: "atlas"`, `version` (la pone la persona), `engines: {"claude-code": ">=2.1.330"}`.
- **Sin `commands/`**: es el formato antiguo y las skills hacen lo mismo.
- **Sin `settings.json` en el plugin**: no sirve para fijar `worktree.baseRef` (probado), y lo que atlas necesita en el proyecto lo pone `/atlas:init`.
- **Los hooks del plugin saltan en todas las sesiones**, no solo cuando se usa atlas. Por eso cada script decide primero si le toca actuar (07).
- **Cómo se llama a un script:**
  - Desde una skill: se escribe la ruta con `${CLAUDE_PLUGIN_ROOT}` en el cuerpo de la skill, que Claude Code sustituye al cargarla, y el mismo patrón en `allowed-tools`. Así se ejecuta sin pedir permiso (probado).
  - Desde un hook: la ruta va entre comillas dobles.

  `$CLAUDE_PLUGIN_ROOT` no existe en el shell de las órdenes de Bash.

## Instalar y actualizar

```bash
claude plugin marketplace add J04L/atlas
```
```bash
claude plugin install atlas@atlas
```

Después, en cada proyecto, `/atlas:init`.

- **Repo privado:** Claude Code usa las credenciales de git que ya tenga el ordenador (`gh auth setup-git`).
- **Actualizar es a mano**, porque la actualización automática viene apagada para los marketplaces de terceros: `claude plugin marketplace update atlas`, `claude plugin update atlas@atlas` y `/reload-plugins`.
- **Versión:** la persona sube `version` en `plugin.json` cuando quiere publicar algo. Mientras no la cambie, quien actualice no recibe nada, aunque haya commits nuevos.
- **Para desarrollarlo:** la carpeta que se carga con `--plugin-dir` queda protegida y cada edición pide permiso, así que se edita en una sesión normal y se carga el plugin en otra para probarlo. `claude --plugin-dir ~/atlas` carga el plugin sin instalarlo, `/reload-plugins` recoge los cambios y `claude plugin validate` revisa el manifiesto y el frontmatter. Un `--plugin-dir` sustituye sin avisar al plugin instalado con el mismo nombre.

## Cómo se escriben las skills y los agentes

- **En inglés.** El agente responde en el idioma de la persona, sea cual sea el de la skill.
- **En llano y con el porqué**, como pide Anthropic: sin MAYÚSCULAS, "MUST" ni "IMPORTANT". Lo que no admite excepciones va a un hook (07), no a una skill.
- **Lo importante, arriba**: tras compactar, Claude Code puede quedarse solo con el principio de una skill.
- **Tamaño:** la meta es menos de 500 líneas por skill, moviendo el detalle a ficheros que la skill lee cuando los necesita. La primera versión se escribe sin preocuparse del tamaño y se achica después.
- **`description` de una skill**: en tercera persona, qué hace y cuándo se usa.
  - Las siete skills son comandos y llevan `disable-model-invocation: true`: no ocupan contexto y no se lanzan solas. Ninguna se activa sola.
  - El protocolo de depuración no es una skill sino un fichero (`protocols/`) que lee el implementador (09).
- **Agentes**: `description` corta (para qué sirve y cuándo se usa) y el detalle en el cuerpo, que solo se carga al lanzarlo.
  - Frontmatter: `model` y `tools` (el implementador y el merger, `disallowedTools: Agent` en su lugar, para poder usar Monitor, 04), y `effort` cuando el agente lo necesita: el design-checker y el design-reviewer llevan `effort: high` (02). El implementador no lleva `model`, porque lo pone el principal en cada lanzamiento, el que diga la tarea (04), y lleva `isolation: worktree`.
  - `atlas:implementer` no tiene la herramienta Agent, porque no lanza subagentes (04).
  - Un agente de plugin ignora `hooks`, `permissionMode` y `mcpServers`: los hooks van en `hooks/hooks.json`.
- **Cómo se prueban:** primero se escriben a mano a partir del diseño. Después se vuelven a escribir con `skill-creator` y se comparan las dos versiones.

## Dónde vive este diseño

Cuando el diseño esté terminado, en la misma sesión en que se diseñó:
1. **Se crea el repo `~/atlas` y su copia en GitHub (`J04L/atlas`).** `main` empieza con un primer commit mínimo.
2. **Se crea la rama `atlas/v1`** y este diseño se mueve a `.atlas/v1/`, como si lo hubiera creado `/atlas:understand`. El plugin se construye en esa rama.
3. **El backlog de este diseño pasa a ser issues** de `J04L/atlas`.
4. **En `superpowers_ecc` se quita `docs/design/2026-11-30-atlas/`** con un commit y se deja una nota de adónde ha ido. La investigación (`.research/`) se queda aquí.

Ese arranque se hace a mano, porque atlas todavía no existe. `.claude/atlas.json` y el resto de la configuración los pondrá `/atlas:init` cuando atlas funcione. Al cerrar `atlas/v1`, el merge deja fuera `.atlas/v1/` (06): `main` queda solo con el plugin, y el diseño sigue en la rama hasta que la persona decida borrarlo.

## Criterios

- c1. (quitado 2026-12-02: pasa a i1.)
- c2. (quitado 2026-12-02: pasa a i2.)
- c3. (quitado 2026-12-02: lo que init pone en el proyecto es 00 i6; queda como criterio que el plugin no trae `settings.json`, c7.)
- c4. (quitado 2026-12-02: pasa a i4.)
- c5. (quitado 2026-12-02: es una acción de la persona, no algo del plugin; queda en la decisión de la versión.)
- c6. (quitado 2026-12-02: no lo garantiza código que una tarea pruebe, sino el merge sin el diseño de 06, i5.)
- c7. Dado el repo del plugin, cuando se mira su raíz, entonces no hay `settings.json` del plugin ni carpeta `commands/`.
  No debe: confiar en un `settings.json` del plugin para un ajuste del proyecto.
- c8. Dado el repo del plugin, cuando se ejecuta `claude plugin validate`, entonces pasa sin errores.
  No debe: dar errores en el manifiesto ni en el frontmatter de skills y agentes.
- c9. Dado `.claude-plugin/plugin.json`, cuando se lee, entonces tiene `name: "atlas"` y `engines` exige Claude Code 2.1.330 o posterior.
  No debe: faltar `engines`.
- c10. Dadas las skills (`skills/*/SKILL.md`), cuando se lee su frontmatter, entonces las siete llevan `disable-model-invocation: true`.
  No debe: haber una skill que se pueda activar sola.
- c11. Dados los agentes (`agents/*.md`), cuando se lee su frontmatter, entonces coincide con la tabla de 04:
  - `explorer`: `model: sonnet`, herramientas de solo lectura;
  - `design-checker`: `model: opus`, `effort: high`, solo lectura;
  - `plan-checker`: `model: haiku`, solo lectura y Bash;
  - `implementer`: sin `model`, `isolation: worktree`, y `disallowedTools: Agent` en lugar de una lista de `tools` (necesita Monitor, 04);
  - `reviewer`: `model: opus`, solo lectura y Bash;
  - `merger`: `model: opus` y `disallowedTools: Agent`.
  No debe: llevar `hooks`, `permissionMode`, `mcpServers` ni `skills`.
- c12. Dado `agents/design-reviewer.md`, cuando se lee su frontmatter, entonces lleva `model: opus`, `effort: high` y herramientas de solo lectura y Bash.
  No debe: llevar Edit, Write ni NotebookEdit.
- c13. Dada una skill que ejecuta un script del plugin, cuando se lee su fichero, entonces el cuerpo nombra el script con `${CLAUDE_PLUGIN_ROOT}` y su `allowed-tools` lleva el mismo patrón.
  No debe: usar `$CLAUDE_PLUGIN_ROOT` como variable del shell.

## Instrucciones

- i1. (quitado 2026-12-03: se puede comprobar leyendo el fichero; pasa a c13.)
- i3. (no existe: c3 pasó a c7, no a instrucción.)
- i2. Todas las skills, agentes y protocolos: escritos en llano y con el porqué, sin MAYÚSCULAS, "MUST" ni "IMPORTANT". Lo que no admite excepciones va a un hook (07), y el texto explica el porqué.
- i4. (quitado 2026-12-02: es frontmatter, que un test puede leer; pasa a c11.)
- i5. (quitado 2026-12-02: mezclaba frontmatter, que pasa a c10, con la descripción, que pasa a i8.)
- i6. Todas las skills, agentes y protocolos: en inglés, con lo importante arriba.
- i7. Todos los agentes (`agents/*.md`): `description` corta (para qué sirve y cuándo se usa) y el detalle en el cuerpo.
- i8. Todas las skills (`skills/*/SKILL.md`): una `description` en tercera persona que dice qué hace y cuándo se usa.
- i9. Todos los agentes (`agents/*.md`): su `description` dice que solo lo lanzan las skills y el protocolo de atlas, para que Claude no lo use por su cuenta en un proyecto sin atlas.

## Decisiones

- 2026-11-30: atlas no sigue a Superpowers, ECC ni Anthropic de forma automática; las novedades se leen a mano. Porque la distribución reactiva tenía fallos de base y se desviaba del objetivo.
- 2026-12-02: cada fase con comando es una skill con `disable-model-invocation` que lanza la persona, y ninguna skill se activa sola; Claude no cambia de fase por su cuenta. La ejecución (04) no tiene comando, porque es la continuación del plan aprobado, y las barreras (07) son hooks. La depuración son el comando `/atlas:debug` y el fichero `protocols/debugging.md`, que lee el implementador (09). Porque así la persona marca el ritmo y las skills no gastan contexto ni se disparan solas. Se descartó una skill de depuración que se activara sola, porque Claude Code no permite limitar una skill a un agente y estaría en todas las sesiones de la persona.
- 2026-12-02: un solo repo, `J04L/atlas`, que es plugin y marketplace a la vez (`source: "./"`), como hace Superpowers. Porque es lo más simple de instalar y de mantener.
- 2026-12-02: `main` del repo de atlas solo tiene el plugin; los diseños y la construcción viven en ramas. Porque al instalar el plugin se copia el repo, y la persona quiere que solo llegue el resultado.
- 2026-12-02: la versión la pone la persona en `plugin.json`. Porque así decide cuándo llega algo a quien lo usa, y nada se publica a medias.
- 2026-12-02: `engines` exige Claude Code 2.1.330 o posterior. Porque es la versión en la que se probó todo lo que atlas da por hecho.
- 2026-12-02: atlas necesita GitHub. Porque el backlog son issues y el modo PR usa `gh`. Aceptar proyectos sin GitHub va al backlog.
- 2026-12-03: el plugin trae, además de las skills y los hooks: `protocols/execute.md` (las instrucciones de ejecución, que se leen de un fichero para no perderlas al compactar, 04), `protocols/debugging.md` y sus referencias en `protocols/debugging/` (09), `bin/atlas-test` (los tests se pasan siempre con la misma orden, 07), `bin/atlas-criteria` (la lista de criterios e instrucciones que usan el agente que planifica y el plan-checker, 03), y los agentes de 04: explorer, design-checker, design-reviewer, plan-checker, implementer, reviewer y merger (que resuelve los conflictos al poner la rama al día, 06).
- 2026-12-02: el plugin no trae `settings.json`. Porque, probado en Claude Code 2.1.330, uno con `worktree.baseRef: "head"` no cambió desde dónde parte el worktree de un subagente, y el mismo ajuste en el proyecto sí lo cambió. Lo pone `/atlas:init` (00).
- 2026-12-02: las skills llaman a sus scripts con `${CLAUDE_PLUGIN_ROOT}` en el cuerpo y en `allowed-tools`. Porque, probado en Claude Code 2.1.330, así el script se ejecuta sin pedir permiso.
- 2026-12-02: los hooks van todos en `hooks/hooks.json`. Porque un agente de plugin ignora el campo `hooks`, y los hooks de un plugin se suman a los de la persona: si alguien copia uno en sus ajustes, se ejecuta dos veces.
- 2026-12-03: el frontmatter de los agentes lleva `model`, `tools` y, si hace falta, `effort` (el design-checker y el design-reviewer, `effort: high`). El implementador y el merger llevan `disallowedTools: Agent` en lugar de una lista de `tools`, para poder esperar con Monitor (04); el implementador no lleva `model`, porque su modelo depende de la tarea y lo pone el principal en cada lanzamiento (04), y lleva `isolation: worktree`. Ninguno lleva `skills`, porque ningún agente de atlas precarga skills desde que el protocolo de depuración es un fichero (09).
- 2026-12-02: las skills y los agentes se escriben en inglés. Porque los comandos ya lo están, es lo habitual en los plugins y el agente responde igual en el idioma de la persona.
- 2026-12-02: el tono sigue a Anthropic (llano, con el porqué, sin énfasis) y lo absoluto va a hooks. Porque con los modelos actuales el énfasis hace que se aplique de más, y un hook no depende de que el agente se acuerde.
- 2026-12-02: la primera versión de las skills se escribe a mano y sin límite de tamaño, y después se achica. Además, se vuelven a escribir con `skill-creator` y se comparan las dos versiones. Porque primero importa que esté todo, achicar es más fácil viendo el texto entero, y así se ve qué aporta cada forma antes de quedarse con una.
- 2026-12-02: para construir atlas, se edita en una sesión sin cargar el plugin y se prueba en otra con `--plugin-dir`. Porque Claude Code protege la carpeta cargada con `--plugin-dir` y pediría permiso en cada edición.
- 2026-12-02: lo que se comprueba mirando el repo o con `claude plugin validate` son criterios (c7 a c13), también el frontmatter de skills y agentes y que una skill nombre sus scripts con `${CLAUDE_PLUGIN_ROOT}`, porque un test puede leerlo sin lanzar ningún modelo; cómo están escritos sus textos son instrucciones (02). Subir la versión es una acción de la persona, y que `main` del repo solo tenga el plugin lo garantiza el merge sin el diseño (06): ninguno de los dos es criterio.
- 2026-12-02: este diseño se termina en la sesión en que se diseñó, y después se mueve a la rama `atlas/v1` del repo nuevo, en `.atlas/v1/`, como si lo hubiera creado `/atlas:understand`. Se usan la rama y la carpeta de atlas, no sus skills ni sus hooks, que no existen hasta que se construyen. Porque la persona quiere `main` limpio y el diseño guardado hasta que decida borrarlo, y es la primera vez que atlas se usa con su propio flujo.
