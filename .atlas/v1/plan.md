# Plan: atlas v1

Diseño: `~/atlas/.atlas/v1/` (rama `atlas/v1`). 59 criterios y 159 instrucciones vigentes, todas las partes `closed`, `design_review: hecha 2026-12-03`.

## Arranque (atlas aún no existe)

Este plan se ejecuta sin atlas, porque es atlas lo que se construye. Cuatro cosas cambian respecto a lo que dice 04, y quiero tu sí a cada una:

1. **Quién hace las tareas.** No existe `atlas:implementer` ni ningún hook de atlas. Cada tarea la hace un subagente `general-purpose` en su propio worktree (aislamiento de Claude Code), con las reglas del implementador copiadas en el encargo (TDD, commit solo de sus ficheros con `Tarea N · `, vuelta con `Estado:`, preguntar en los tres casos). Como no hay hook de antes del commit, el subagente pasa él mismo la suite entera antes de cada commit: `bash tests/check.sh && bash tests/run.sh` hasta que exista `bin/atlas-test` (tarea 2), y `bin/atlas-test` después. Yo junto cada tarea como dice 04 (merge, suite, quitar worktree, borrar rama, push).
2. **Los tests, con bats** (bats-core), instalado con npm y fijado en `package-lock.json` (`npm ci`), para que los dos ordenadores tengan la misma versión. Casi todo atlas son scripts de bash que leen JSON por la entrada, y bats está hecho para eso. Se descartó pytest: está instalado en este ordenador, pero no fijado en el proyecto. `package.json` y `tests/` llegarán a `main` con el plugin; `node_modules/` no.
3. **Idioma.** Las skills, agentes y protocolos van en inglés (08). Los mensajes que los scripts le dan al agente (por ejemplo, "falta `jq`"), también en inglés: los tests comprueban el texto inglés que fija cada tarea. Las marcas que se leen de un fichero a otro se quedan tal como las dice el diseño: `Tarea N · `, `Arreglo N · `, `Estado:` y sus cuatro estados, "Ya cubiertos", "Para la revisión", "Ya hechas", `review: hecha`, `design_review: hecha`. Traducirlas para otras personas iría al backlog.
4. **Dónde se trabaja.** La sesión pasa a `~/atlas` (ya pedido), para que los worktrees de las tareas salgan de ese repo. Antes de la tarea 1, yo (el principal) hago lo que haría `/atlas:init`: `.claude/settings.json` con `worktree.baseRef: "head"` y `.gitignore` con `.claude/worktrees/`, `.atlas/tmp/` y `node_modules/`, con un commit y push en `atlas/v1`.

Además, para todas las tareas:
- Los scripts encuentran la carpeta del plugin desde su propia ruta (`$(dirname "$0")/..`), no por una variable.
- Bloquear, en un hook `PreToolUse`, es salir con código 2 y el motivo en stderr. "Preguntar" y "permitir" se devuelven en JSON (`hookSpecificOutput.permissionDecision`). Los nombres de los campos de entrada (`cwd`, `permission_mode`, `agent_type`, `tool_input`, `custom_instructions`, `source`…) se sacan de la documentación oficial de hooks (code.claude.com/docs/en/hooks).
- Un criterio o una instrucción cuyo texto empieza por `(` está quitado: `(quitado …)`, `(no existe …)`. Así `atlas-criteria` no depende del idioma.
- Nadie lee ni copia el texto de Superpowers: el método de depuración se escribe a partir de la 09, que ya lo describe.

## Ya cubiertos

- Ninguno: el repo solo tiene `README.md`. (08 c7 se cumple hoy, pero lleva su test en la tarea 1 para que siga así.)

## Para la revisión

- Lo que solo se ve en una sesión real con `claude --plugin-dir ~/atlas` (08): que Claude Code bloquee o pregunte con los hooks (`onFailure`, "preguntar" en modo automático), que el aviso de fase llegue al abrir, tras `/clear` y tras compactar, que el resumen conserve lo que pide el hook de compactar, y que el hook de usar el plugin evite el diálogo de permiso. Los tests prueban los scripts con entradas falsas, no a Claude Code.
- Los nombres de los campos de entrada de cada hook salen de la documentación; si alguno no coincide en la versión instalada (2.1.334), los tests pasarían igual. Se mira en esa sesión real.
- Lo que el diseño deja sin comprobar: si `bin/` del plugin está en el PATH de los subagentes y si se puede hacer commit en un worktree con el sandbox (04); si en plan mode el plan-checker puede ejecutar `atlas-criteria` (03); si `PreCompact` salta dentro de un subagente (07).
- "Hecho cuando" del brief: preparar un proyecto real con `/atlas:init`, llevar una feature de `/atlas:understand` a `/atlas:close` y un error de `/atlas:debug` a `/atlas:close`. Lo comprueba la persona.
- Que cada skill, agente y protocolo dice sus instrucciones (02, 05): los tests solo miran el frontmatter, las rutas y que no haya MAYÚSCULAS de énfasis.
- Después de este plan, no dentro: volver a escribir las skills con `skill-creator` y comparar (08).

## Tareas

Cada tarea pasa además, antes de su commit, la suite entera y `tests/check.sh` (arranque, punto 1). Con `parallel: true`, como mucho 3 a la vez.

### Tarea 1 · Esqueleto del plugin y de los tests
- Cubre: 08 c7, 08 c9
- Quién: general-purpose (reglas de atlas:implementer en el encargo)
- Modelo: sonnet
- Depende de: nada
- Produce: `tests/run.sh [nombre…]` (sin nombres, `bats -r tests`; con nombres, solo `tests/<nombre>.bats`, por ejemplo `skills/plan`); `tests/check.sh` (`bash -n` de todo `bin/*`, `scripts/**/*.sh` y `jq empty` de todo `*.json` versionado, sin fallar si aún no hay ninguno); `tests/helpers/common.bash` con `make_repo` (repo temporal con remoto bare `origin`, rama `main` con un commit, git sin la configuración de la persona: `GIT_CONFIG_GLOBAL` propio), `write_atlas_json '<json>'`, `start_design <tema> [fase]` (versiona `.atlas/<tema>/BRIEF.md` y `_work.yaml`), `path_without <orden>` (un PATH sin esa orden), `fake_bin <nombre> '<script>'`, `run_hook <script> '<json>'`; `tests/helpers/text.bash` con `assert_skill <nombre>` (existe `skills/<nombre>/SKILL.md`, con `description` y `disable-model-invocation: true`; cada script del plugin que nombra va con `${CLAUDE_PLUGIN_ROOT}` y el mismo patrón en `allowed-tools`; ningún `$CLAUDE_PLUGIN_ROOT` sin llaves) y `assert_agent <nombre> '<frontmatter esperado>'` (claves y valores; nunca `hooks`, `permissionMode`, `mcpServers` ni `skills`).
- En paralelo con: ninguna
- Ficheros: crear `.claude-plugin/plugin.json`, `.claude-plugin/marketplace.json`, `package.json`, `package-lock.json`, `.claude/atlas.json`, `tests/run.sh`, `tests/check.sh`, `tests/helpers/common.bash`, `tests/helpers/text.bash`, `tests/plugin.bats`, `tests/style.bats`
- Qué hace: el manifiesto, el marketplace (`name: atlas`, un plugin `atlas` con `source: "./"`), bats fijado y la configuración de atlas para su propio repo.
- `.claude/atlas.json`: `{"base":"main","install":"npm ci","test":"bash tests/run.sh","check":"bash tests/check.sh","format":null,"skip":[],"parallel":true,"close":"merge"}`.
- Tests: `plugin.json` con `name: "atlas"` y `engines: {"claude-code": ">=2.1.330"}`; `marketplace.json` como arriba; en la raíz no hay `settings.json` ni `commands/`. `tests/style.bats`: ningún `.md` de `skills/`, `agents/` ni `protocols/` contiene `MUST`, `IMPORTANT`, `NEVER` ni `CRITICAL` (pasa sin ficheros). Comando: `bash tests/run.sh plugin style`
- Hecha cuando: `npm ci && bash tests/check.sh && bash tests/run.sh` en verde.

### Tarea 2 · `atlas-test`
- Cubre: 07 c7, 07 c9, 07 c18, 07 c23
- Quién: general-purpose (reglas de atlas:implementer)
- Modelo: sonnet
- Depende de: tarea 1 (`make_repo`, `write_atlas_json`)
- Produce: `bin/atlas-test [args…]`: desde cualquier carpeta de un repo, lee `<raíz>/.claude/atlas.json`; pasa `check` (si no es `null`) y, si pasa, `test` (si no es `null`) con los args detrás; sale 0 o distinto de 0. Límite `ATLAS_TEST_LIMIT` en segundos, 540 por defecto. Contrato con preparar el worktree (tarea 12): el fichero `$(git rev-parse --git-dir)/atlas/prepare` vale `running`, `ok`, `failed <motivo>` o `no-slot`; si no existe, no hay preparación.
- En paralelo con: 3, 5, 6
- Ficheros: crear `bin/atlas-test`, `tests/atlas-test.bats`
- Qué hace: la única forma de pasar los tests (07).
- Tests: `check: "true"`, `test: null` → 0 y no se ejecuta ningún test; `test: "echo ran >> out"` con `atlas-test export` → `out` contiene `ran export`; `check` que falla → distinto de 0 y `test` no se ejecuta; `ATLAS_TEST_LIMIT=1` con `test: "sleep 5"` → falla en menos de 3 s con `took longer than` en stderr; sin la variable, el límite es 540 (`grep 540 bin/atlas-test`); `prepare` en `running` que pasa a `ok` a los 2 s → espera y pasa; `failed npm ci exited 1` → falla con `worktree preparation failed: npm ci exited 1`; `no-slot` → falla con `no free slot`. Comando: `bash tests/run.sh atlas-test`
- Hecha cuando: pasan los tests y `tests/check.sh`.

### Tarea 3 · `atlas-criteria`
- Cubre: 03 c15
- Quién: general-purpose (reglas de atlas:implementer)
- Modelo: sonnet
- Depende de: tarea 1
- Produce: `bin/atlas-criteria [carpeta]` (por defecto la actual): por cada criterio e instrucción vigente de las partes `closed` de `_work.yaml`, una línea `NN cN: <texto>` o `NN iN: <texto>` y sus líneas de continuación con dos espacios delante. Sale 1 si no hay `_work.yaml`.
- En paralelo con: 2, 5, 6
- Ficheros: crear `bin/atlas-criteria`, `tests/atlas-criteria.bats`, `tests/fixtures/criteria/` (un diseño de prueba)
- Qué hace: la lista que usan `/atlas:plan` y el plan-checker.
- Tests: con `00-a` `closed` (c1, `c2. (quitado …)`, i1), `01-b` `closed` (c10 con su línea "No debe:", `i3. (no existe …)`) y `02-c` en `draft` (c1) → salen exactamente `00 c1`, `00 i1`, `01 c10` con su continuación; no sale nada de `02`; un `- c1. Dado <situación>…` dentro de un bloque ``` no sale. Además, a mano: sobre `.atlas/v1` da 59 criterios y 159 instrucciones. Comando: `bash tests/run.sh atlas-criteria`
- Hecha cuando: pasan los tests y el recuento a mano coincide.

### Tarea 4 · `design.sh`
- Cubre: 01 c12, 01 c14, 01 c15, 01 c16, 01 c17, 01 c18
- Quién: general-purpose (reglas de atlas:implementer)
- Modelo: sonnet
- Depende de: tarea 2 (`bin/atlas-test`)
- Produce: `scripts/design.sh new [--allow-red] '<tema>'` → crea `atlas/<tema>` desde `origin/<base>` sin seguimiento, se cambia a ella, crea `.atlas/<tema>/` y escribe su ruta absoluta como última línea; sale 1 con cambios sin commit, 2 con la rama principal en rojo sin `--allow-red`. `scripts/design.sh list` → una línea `atlas/<tema>\t.atlas/<tema>` por rama, local o de `origin`, que tiene esa carpeta versionada.
- En paralelo con: 3, 5, 6
- Ficheros: crear `scripts/design.sh`, `tests/design.bats`
- Qué hace: crear y encontrar diseños (01). Pasa `atlas-test` sobre `origin/<base>` antes de dejar la rama.
- Tests: `'Exportar CSV!'` → rama `atlas/exportar-csv`, carpeta `.atlas/exportar-csv/`, su ruta en stdout; lanzado desde otra rama con `origin/main` un commit por delante del `main` local → la rama nueva apunta al último commit de `origin/main`; `git rev-parse atlas/exportar-csv@{upstream}` falla; con un fichero sin commit → sale 1, sigue en la misma rama, avisa; con `test: "false"` → sale 2, no existe la rama y el mensaje nombra `/atlas:debug`; igual con `--allow-red` → crea la rama y stderr dice qué falla; `list` con `atlas/a` (con carpeta) y `atlas/b` (sin ella) → solo `atlas/a`. Comando: `bash tests/run.sh design`
- Hecha cuando: pasan los tests y `atlas-test`.

### Tarea 5 · Lo común de los hooks
- Cubre: 07 c1, 07 c10
- Quién: general-purpose (reglas de atlas:implementer)
- Modelo: sonnet
- Depende de: tarea 1
- Produce: `scripts/hooks/lib.sh`, para hacer `source`: `atlas_read_input` (lee la entrada; `ATLAS_HAS_JQ=0|1`; `ATLAS_RAW` con el texto en bruto), `atlas_field '<ruta jq>'`, `atlas_repo_root <carpeta>`, `atlas_design_dir <raíz>` (la carpeta `.atlas/<tema>` cuyo `BRIEF.md` está versionado, según `git ls-files`; si hay varias, la de la rama `atlas/<tema>`; vacío si no hay), `atlas_config <raíz> <clave>`, `atlas_plugin_root`, `atlas_in_worktree <carpeta>` (git-dir distinto de git-common-dir).
- En paralelo con: 2, 3, 6
- Ficheros: crear `scripts/hooks/lib.sh`, `tests/hooks-lib.bats`
- Qué hace: lo que todos los hooks miran primero (07, "Cuándo actúa cada hook").
- Tests: `.atlas/x/BRIEF.md` en el disco sin versionar → `atlas_design_dir` vacío; versionado → `.atlas/x`; desde una subcarpeta → la raíz del repo; en un worktree de `git worktree add` → la raíz del worktree y su diseño; sin `jq` (`path_without jq`) → `ATLAS_HAS_JQ=0` y `ATLAS_RAW` con la entrada. Comando: `bash tests/run.sh hooks-lib`
- Hecha cuando: pasan los tests.

### Tarea 6 · Leer una orden de Bash
- Cubre: 07 c15, 07 c28, 07 c33, 07 c34, 07 c35, 07 c50
- Quién: general-purpose (reglas de atlas:implementer)
- Modelo: opus
- Depende de: tarea 1
- Produce: `scripts/hooks/cmd.sh`, para hacer `source`: `atlas_git_calls '<orden>' [carpeta]` escribe una línea por invocación de git, `<subcomando>\t<carpeta de -C o vacío>\t<resto>`, con los alias resueltos (`git config alias.X` en esa carpeta); si la orden tiene algo que no sabe leer con seguridad, la primera línea es `?`.
- En paralelo con: 2, 3, 5
- Ficheros: crear `scripts/hooks/cmd.sh`, `tests/cmd.bats`
- Qué hace: el lector de 07 ("El hook de antes del commit"): trozos por `;`, `&&`, `||`, `|`, `&` y saltos de línea respetando comillas; sin variables delante ni `env`, `command`, `time`, `nohup`; sin opciones generales de git (`-C`, `-c`, `--no-pager`…); dentro de `bash -c`, `sh -c` y `eval`; nunca dentro de scripts.
- Tests: `git commit -m "a; b"` → una línea `commit`; `git -C sub commit` → `commit\tsub`; `git -c a=b commit`; `ls && git commit -m x`; `npm run build & git commit -m x`; `FOO=1 env time nohup git commit`; `bash -c "git commit -m x"`; `eval git commit -m x`; `git ci` con `alias.ci=commit` → `commit`; `(git commit -m x)`, `sleep 1 & git commit -m x` dentro de `if [ -f a ]; then …; fi` → `?`; `git log --grep commit` → `log`; `echo $(date)` y ``echo `date` `` → `?` y ninguna línea `commit`; `./scripts/release.sh`, cuyo contenido lleva `git commit`, → nada. Comando: `bash tests/run.sh cmd`
- Hecha cuando: pasan los tests.

### Tarea 7 · Hook de antes del commit
- Cubre: 07 c1, 07 c4, 07 c5, 07 c6, 07 c7, 07 c10, 07 c15, 07 c28, 07 c33, 07 c34, 07 c35, 07 c48, 07 c49, 07 c50
- Quién: general-purpose (reglas de atlas:implementer)
- Modelo: opus
- Depende de: tarea 2 (`bin/atlas-test`), tarea 5 (`atlas_read_input`, `atlas_repo_root`, `atlas_design_dir`, `atlas_config`), tarea 6 (`atlas_git_calls`)
- Produce: `scripts/hooks/before-commit.sh` (entrada `PreToolUse` de Bash; bloquea con código 2 y motivo en stderr).
- En paralelo con: 8, 9, 10
- Ficheros: crear `scripts/hooks/before-commit.sh`, `tests/before-commit.bats`
- Qué hace: 07, "El hook de antes del commit", pasos 1 a 6; ante la duda (`?` y la orden lleva `git` y `commit`), pasa los tests.
- Tests (con `test: "touch ran"` o `"false"`): sin diseño versionado y con restos en `.atlas/` → sale 0 sin `ran`; cambios solo en `.atlas/` o en `skip` → 0 sin `ran`; un cambio en `src/` → `ran` existe, y con `"false"` sale 2 con la salida del test; diseño en marcha sin `atlas.json` o sin `test` → 2 y el motivo nombra `/atlas:init`; `"test": null` con `check: "touch checked"` → 0 con `checked`; `git -C sub commit`, desde una subcarpeta y desde un worktree → comprueba ese repo; cada orden de la tarea 6 que es un commit → `ran`, también `(git commit -m x)`, `sleep 1 & git commit -m x` y `if [ -f a ]; then git commit -m x; fi`; `(cd a && git log --grep commit)` → `ran` (coste aceptado); `echo $(date)` y ``echo `date` `` → sin `ran`; `./scripts/release.sh`, con un `git commit` dentro, → sin `ran`; sin `jq` y con diseño: entrada con `commit` → 2 con `jq` y cómo instalarlo; sin `commit` → 0. Comando: `atlas-test before-commit`
- Hecha cuando: pasan los tests y `atlas-test`.

### Tarea 8 · Hook de aprobación
- Cubre: 07 c3, 07 c29, 07 c30, 07 c47
- Quién: general-purpose (reglas de atlas:implementer)
- Modelo: opus
- Depende de: tarea 5, tarea 6
- Produce: `scripts/hooks/approval.sh` (entrada `PreToolUse` de Bash; pregunta con `permissionDecision: "ask"` y el motivo).
- En paralelo con: 7, 9, 10
- Ficheros: crear `scripts/hooks/approval.sh`, `tests/approval.bats`
- Qué hace: 07, "El hook de aprobación".
- Tests: en `main`, `git merge --no-ff atlas/x` con `.atlas/` en `atlas/x` → ask; `git push origin main` tras un merge que dejó fuera `.atlas/` → ask (`--full-history`); `git push` a secas en `main` con `origin/main` enlazada → ask; `ls && git push origin main` → ask; `git push -u origin atlas/x`, el merge de `worktree-agent-1` en `atlas/x` y `git merge main` en `atlas/x` → nada; `git switch main && git merge atlas/x` → ask; push a `main` de commits que no tocan `.atlas/` → nada; repo sin `atlas.json` → nada, también sin `jq`; con `atlas.json`, sin `jq` y la entrada con `push` → ask diciendo que sin `jq` no sabe adónde va. Comando: `atlas-test approval`
- Hecha cuando: pasan los tests y `atlas-test`.

### Tarea 9 · Hook de copiar el plan
- Cubre: 03 c16, 07 c1
- Quién: general-purpose (reglas de atlas:implementer)
- Modelo: sonnet
- Depende de: tarea 5
- Produce: `scripts/hooks/copy-plan.sh` (entrada `PostToolUse` de `ExitPlanMode`).
- En paralelo con: 7, 8, 10
- Ficheros: crear `scripts/hooks/copy-plan.sh`, `tests/copy-plan.bats`
- Qué hace: escribe el plan aprobado en `.atlas/<tema>/plan.md`.
- Tests: con diseño `csv` y `plan: "# Plan: csv\n…"` → `.atlas/csv/plan.md` igual al plan; sin diseño versionado (y con `.atlas/` con restos) → no escribe nada, sale 0. Comando: `atlas-test copy-plan`
- Hecha cuando: pasan los tests y `atlas-test`.

### Tarea 10 · Hook de fase
- Cubre: 07 c1, 07 c13, 07 c22, 07 c43
- Quién: general-purpose (reglas de atlas:implementer)
- Modelo: sonnet
- Depende de: tarea 5
- Produce: `scripts/hooks/phase.sh` (entrada `SessionStart`; escribe `additionalContext`).
- En paralelo con: 7, 8, 9
- Ficheros: crear `scripts/hooks/phase.sh`, `tests/phase.bats`
- Qué hace: recuerda tema, fase y qué leer: `understand` → `skills/understand/SKILL.md` (o `skills/debug/SKILL.md` si el brief salió de `/atlas:debug`); `design` → `skills/design/SKILL.md` y `_work.yaml`; `plan` → `skills/plan/SKILL.md`; `execute` → `protocols/execute.md` y `plan.md`; `review` → `skills/review/SKILL.md` y `plan.md`; `close` → `skills/close/SKILL.md`; las rutas del plugin, absolutas. Con `source: startup`, comprueba además `jq` y `gh auth status`.
- Tests: `phase: execute`, tema `csv`, con `source` `startup`, `resume`, `compact` y `clear` → el texto lleva `csv`, `execute`, `protocols/execute.md` y `.atlas/csv/plan.md`; sin diseño → no escribe nada; con diseño y sin `jq` → avisa de `jq` y de cómo instalarlo; con un `gh` falso que falla → avisa de `gh auth login`. Comando: `atlas-test phase`
- Hecha cuando: pasan los tests y `atlas-test`.

### Tarea 11 · Hook de compactar
- Cubre: 07 c38, 07 c39, 07 c40, 07 c41, 07 c42
- Quién: general-purpose (reglas de atlas:implementer)
- Modelo: sonnet
- Depende de: tarea 5
- Produce: `scripts/hooks/compact.sh` (entrada `PreCompact`; lo que escribe en stdout son las instrucciones del resumen).
- En paralelo con: 12, 13
- Ficheros: crear `scripts/hooks/compact.sh`, `tests/compact.bats`
- Qué hace: 07, "El hook de compactar", pasos 1 a 4, con el texto de cada fase y el de los subagentes.
- Tests: sin diseño → stdout vacío; cada una de las seis fases → lleva tema, fase, `atlas/<tema>`, `.atlas/<tema>/`, lo común y solo lo de su fase, en menos de 3.000 caracteres; `custom_instructions: "keep the CSV numbers"` → es lo primero, literal; `execute` con commits `Tarea 1 · ` y `Tarea 2 · `, un worktree vivo en `worktree-agent-abc` y `run: {"3": "bloqueada"}` → aparecen los tres y ninguna otra tarea; `_work.yaml` roto → sale con un código distinto de 2. Comando: `atlas-test compact`
- Hecha cuando: pasan los tests y `atlas-test`.

### Tarea 12 · Hook de preparar el worktree
- Cubre: 07 c12, 07 c19, 07 c20, 07 c21, 07 c27, 07 c44, 07 c45
- Quién: general-purpose (reglas de atlas:implementer)
- Modelo: opus
- Depende de: tarea 2 (contrato de `prepare`), tarea 5
- Produce: `scripts/hooks/prepare-worktree.sh` (entrada `SubagentStart`). Huecos en `$(git rev-parse --git-common-dir)/atlas/slots/<n>/` (n = 1, 2, 3; creado con `mkdir`; dentro, la ruta del worktree); estado en `$(git rev-parse --git-dir)/atlas/prepare`.
- En paralelo con: 11, 13
- Ficheros: crear `scripts/hooks/prepare-worktree.sh`, `tests/prepare-worktree.bats`
- Qué hace: 07, "El hook de preparar el worktree", pasos 1 a 4; cambia las variables de `parallel.env` (`{slot}` → número) en los ficheros del worktree que nombra `.worktreeinclude`.
- Tests: dos llamadas a la vez para dos worktrees → huecos distintos; `.env` y `.env.test` con `DATABASE_URL` en el worktree, hueco 2 → los dos valen `…/tienda_test_2`, `bash -c 'set -a; . ./.env; echo $DATABASE_URL'` en el worktree escribe ese valor y el `.env` del proyecto no cambia; tres huecos con worktrees vivos → `prepare` = `no-slot` y `bin/atlas-test` allí falla con `no free slot`; segunda llamada en el mismo worktree → mismo hueco, `install` una sola vez y `git status` limpio; `agent_type: "Explore"`, o un implementador fuera de un worktree → no hace nada; un hueco con bloqueo cuyo worktree ya no existe y los otros ocupados → se lo da; `install: "sleep 3 && touch installed"` con `parallel` `false`, `true` y con variables → el hook termina en menos de 1 s, `prepare` = `running` y después `installed` y `ok`. Comando: `atlas-test prepare-worktree`
- Hecha cuando: pasan los tests y `atlas-test`.

### Tarea 13 · Hook de usar el plugin
- Cubre: 07 c26, 07 c36, 07 c37
- Quién: general-purpose (reglas de atlas:implementer)
- Modelo: opus
- Depende de: tarea 5
- Produce: `scripts/hooks/use-plugin.sh` (entrada `PreToolUse` de Read y Bash; aprueba con `permissionDecision: "allow"` solo en los modos `default` y `plan`).
- En paralelo con: 11, 12
- Ficheros: crear `scripts/hooks/use-plugin.sh`, `tests/use-plugin.bats`
- Qué hace: 07, "Usar el plugin": aprueba solo lo que encaja entero en la forma permitida; con lo demás no escribe nada.
- Tests: Read de `<plugin>/protocols/debugging.md` y de `<plugin>/protocols/../skills/plan/SKILL.md` en `default` y en `plan` → allow; en `acceptEdits`, `auto` y `bypassPermissions` → nada; `<plugin>/../etc/passwd` → nada; Bash `atlas-test export`, `atlas-criteria .atlas/v1` y `<plugin>/scripts/design.sh new 'exportar csv'` en `default` → allow; `atlas-test & rm -rf build`, con salto de línea, `;`, `|`, `$(x)`, comillas invertidas, comillas dobles, `> f` y `/otro/scripts/design.sh` → nada. Comando: `atlas-test use-plugin`
- Hecha cuando: pasan los tests y `atlas-test`.

### Tarea 14 · Hook de formato
- Cubre: 07 c1, 07 c14, 07 c25, 07 c32
- Quién: general-purpose (reglas de atlas:implementer)
- Modelo: sonnet
- Depende de: tarea 2 (contrato de `prepare`), tarea 5
- Produce: `scripts/hooks/format.sh` (entrada `PostToolUse` de Edit y Write; sale siempre 0).
- En paralelo con: 11, 12, 13
- Ficheros: crear `scripts/hooks/format.sh`, `tests/format.bats`
- Qué hace: formatea el fichero editado con `format` (`{file}` → su ruta).
- Tests: con `format: "echo {file} >> formatted"`: un fichero de `src/` → en `formatted`; uno de `.atlas/` o de `skip` → no; formateador que falla → sale 0; `prepare` en `running` que pasa a `ok` a los 2 s → espera y formatea; sin diseño versionado → nada. Comando: `atlas-test format`
- Hecha cuando: pasan los tests y `atlas-test`.

### Tarea 15 · `hooks/hooks.json`
- Cubre: 07 c31, 07 c46
- Quién: general-purpose (reglas de atlas:implementer)
- Modelo: sonnet
- Depende de: tareas 7 a 14 (las rutas de sus scripts)
- Produce: `hooks/hooks.json`, con cada orden como `"${CLAUDE_PLUGIN_ROOT}/scripts/hooks/<script>.sh"` entre comillas dobles.
- En paralelo con: 16 a 29
- Ficheros: crear `hooks/hooks.json`, `tests/hooks-json.bats`
- Qué hace: declara los ocho hooks del catálogo de 07. Va al final de los hooks para que ningún hook declarado apunte a un script que aún no existe.
- Tests: antes del commit → `PreToolUse`, `matcher: "Bash"`, sin `if`, `timeout: 600`, `onFailure: "block"`; aprobación → `PreToolUse` Bash con `onFailure: "block"`; copiar el plan → `PostToolUse` `ExitPlanMode`; fase → `SessionStart`; compactar → `PreCompact`; preparar el worktree → `SubagentStart` con `^atlas:implementer$`; usar el plugin → `PreToolUse` sobre Read y Bash; formato → `PostToolUse` sobre Edit y Write; cada script nombrado existe. Comando: `atlas-test hooks-json`
- Hecha cuando: pasan los tests y `atlas-test`.

### Las skills (tareas 16 a 22)

Las siete se escriben igual: en inglés, en llano y con el porqué, lo importante arriba, `description` en tercera persona (qué hace y cuándo se usa), `disable-model-invocation: true`, los scripts con `${CLAUDE_PLUGIN_ROOT}` en el cuerpo y en `allowed-tools`, y las pruebas temporales en `.atlas/tmp/`. Cada una tiene su test `tests/skills/<nombre>.bats` con `assert_skill <nombre>`. Todas cubren 08 i2, 08 i6, 08 i8, 09 i10, 08 c10 y 08 c13. Quién: general-purpose (reglas de atlas:implementer). Modelo: opus. Dependen de la tarea 1 (`assert_skill`). En paralelo entre sí y con las 23 a 29.

### Tarea 16 · `/atlas:init`
- Cubre: 00 i1, 00 i2, 00 i3, 00 i4, 00 i5, 00 i6, 00 i7, 00 i8, 00 i9, 00 i10, 00 i11, 00 i12, 00 i13, 00 i14, 00 i15, 00 i16, 00 i17, 00 i18, 00 i19, 00 i20, 07 i1, 08 i2, 08 i6, 08 i8, 09 i10, 08 c10, 08 c13
- Depende de: tarea 1; usa `bin/atlas-test` (tarea 2)
- Produce: `skills/init/SKILL.md`
- Ficheros: crear `skills/init/SKILL.md`, `tests/skills/init.bats`
- Qué hace: 00 entero, con la propuesta de ejemplo.
- Tests: `assert_skill init`; nombra `${CLAUDE_PLUGIN_ROOT}/bin/atlas-test`. Comando: `atlas-test skills/init`
- Hecha cuando: pasan los tests y `atlas-test`.

### Tarea 17 · `/atlas:understand`
- Cubre: 01 i1, 01 i2, 01 i3, 01 i4, 01 i5, 01 i6, 01 i7, 01 i8, 01 i9, 01 i10, 01 i11, 01 i12, 07 i1, 08 i2, 08 i6, 08 i8, 09 i10, 08 c10, 08 c13
- Depende de: tarea 4 (`design.sh new [--allow-red] '<tema>'`, `design.sh list`)
- Produce: `skills/understand/SKILL.md`
- Ficheros: crear `skills/understand/SKILL.md`, `tests/skills/understand.bats`
- Qué hace: 01 entero.
- Tests: `assert_skill understand`; nombra `${CLAUDE_PLUGIN_ROOT}/scripts/design.sh`. Comando: `atlas-test skills/understand`
- Hecha cuando: pasan los tests y `atlas-test`.

### Tarea 18 · `/atlas:design`
- Cubre: 02 i1, 02 i2, 02 i3, 02 i4, 02 i5, 02 i6, 02 i7, 02 i8, 02 i9, 02 i10, 02 i11, 02 i12, 02 i13, 02 i14, 02 i16, 02 i20, 02 i21, 02 i23, 02 i25, 08 i2, 08 i6, 08 i8, 09 i10, 08 c10, 08 c13
- Depende de: tarea 1
- Produce: `skills/design/SKILL.md` (con el formato de una parte y del brief, que puede ir en un fichero aparte de la skill si alarga mucho)
- Ficheros: crear `skills/design/SKILL.md`, `tests/skills/design.bats`
- Qué hace: 02 entero, también el backlog, los apuntes, el checker y la revisión final contada de pocos en pocos.
- Tests: `assert_skill design`. Comando: `atlas-test skills/design`
- Hecha cuando: pasan los tests y `atlas-test`.

### Tarea 19 · `/atlas:plan`
- Cubre: 03 i1, 03 i2, 03 i3, 03 i4, 03 i5, 03 i6, 03 i7, 03 i8, 03 i9, 03 i10, 03 i11, 03 i12, 03 i13, 03 i14, 03 i15, 03 i16, 03 i19, 03 i21, 08 i2, 08 i6, 08 i8, 09 i10, 08 c10, 08 c13
- Depende de: tarea 3 (`atlas-criteria [carpeta]`), tarea 4 (`design.sh list`)
- Produce: `skills/plan/SKILL.md`
- Ficheros: crear `skills/plan/SKILL.md`, `tests/skills/plan.bats`
- Qué hace: 03 entero, con el formato del plan.
- Tests: `assert_skill plan`; nombra `${CLAUDE_PLUGIN_ROOT}/bin/atlas-criteria` y `${CLAUDE_PLUGIN_ROOT}/scripts/design.sh`. Comando: `atlas-test skills/plan`
- Hecha cuando: pasan los tests y `atlas-test`.

### Tarea 20 · `/atlas:review`
- Cubre: 05 i1, 05 i3, 05 i5, 05 i6, 05 i8, 05 i9, 05 i13, 05 i14, 05 i17, 07 i1, 08 i2, 08 i6, 08 i8, 09 i10, 08 c10, 08 c13
- Depende de: tarea 4 (`design.sh list`)
- Produce: `skills/review/SKILL.md`
- Ficheros: crear `skills/review/SKILL.md`, `tests/skills/review.bats`
- Qué hace: 05 entero, menos lo del revisor.
- Tests: `assert_skill review`. Comando: `atlas-test skills/review`
- Hecha cuando: pasan los tests y `atlas-test`.

### Tarea 21 · `/atlas:close`
- Cubre: 06 i1, 06 i2, 06 i3, 06 i4, 06 i5, 06 i6, 06 i7, 06 i8, 06 i9, 06 i10, 06 i11, 06 i12, 06 i13, 06 i14, 06 i19, 06 i20, 07 i1, 08 i2, 08 i6, 08 i8, 09 i10, 08 c10, 08 c13
- Depende de: tarea 2
- Produce: `skills/close/SKILL.md`
- Ficheros: crear `skills/close/SKILL.md`, `tests/skills/close.bats`
- Qué hace: 06 entero, menos lo del merger; con los tres pasos del merge sin el diseño.
- Tests: `assert_skill close`; nombra `${CLAUDE_PLUGIN_ROOT}/bin/atlas-test`. Comando: `atlas-test skills/close`
- Hecha cuando: pasan los tests y `atlas-test`.

### Tarea 22 · `/atlas:debug`
- Cubre: 09 i1, 09 i2, 09 i7, 09 i8, 09 i9, 09 i13, 09 i14, 07 i1, 08 i2, 08 i6, 08 i8, 09 i10, 08 c10, 08 c13
- Depende de: tarea 2, tarea 4
- Produce: `skills/debug/SKILL.md`
- Ficheros: crear `skills/debug/SKILL.md`, `tests/skills/debug.bats`
- Qué hace: 09, "/atlas:debug", con la tabla de tipos de fallo y el ejemplo del brief.
- Tests: `assert_skill debug`; nombra `${CLAUDE_PLUGIN_ROOT}/bin/atlas-test` y `${CLAUDE_PLUGIN_ROOT}/scripts/design.sh`. Comando: `atlas-test skills/debug`
- Hecha cuando: pasan los tests y `atlas-test`.

### Los agentes (tareas 23 a 27)

En inglés, en llano, `description` corta que dice para qué sirve, cuándo se usa y que solo lo lanzan las skills y el protocolo de atlas; el detalle en el cuerpo. Todos cubren 08 i2, 08 i6, 08 i7 y 08 i9. Test `tests/agents/<nombre>.bats` con `assert_agent`. Quién: general-purpose (reglas de atlas:implementer). Modelo: opus. Dependen de la tarea 1. En paralelo entre sí y con las skills.

### Tarea 23 · Los agentes del diseño
- Cubre: 02 i18, 02 i19, 02 i22, 02 i24, 08 c11, 08 c12, 08 i2, 08 i6, 08 i7, 08 i9
- Produce: `agents/explorer.md`, `agents/design-checker.md`, `agents/design-reviewer.md`
- Ficheros: crear esos tres y `tests/agents/design-agents.bats`
- Qué hace: los tres agentes de 02.
- Tests: explorer → `model: sonnet`, `tools: Read, Grep, Glob`; design-checker → `model: opus`, `effort: high`, `tools: Read, Grep, Glob`; design-reviewer → `model: opus`, `effort: high`, `tools: Read, Grep, Glob, Bash`, sin Edit, Write ni NotebookEdit. Comando: `atlas-test agents/design-agents`
- Hecha cuando: pasan los tests y `atlas-test`.

### Tarea 24 · `atlas:plan-checker`
- Cubre: 03 i17, 03 i20, 08 c11, 08 i2, 08 i6, 08 i7, 08 i9
- Depende de: tarea 3 (`atlas-criteria [carpeta]`)
- Produce: `agents/plan-checker.md`
- Ficheros: crear `agents/plan-checker.md`, `tests/agents/plan-checker.bats`
- Qué hace: 03, "atlas:plan-checker".
- Tests: `model: haiku`, `tools: Read, Grep, Glob, Bash`. Comando: `atlas-test agents/plan-checker`
- Hecha cuando: pasan los tests y `atlas-test`.

### Tarea 25 · `atlas:implementer`
- Cubre: 04 i6, 04 i10, 04 i18, 04 i19, 04 i25, 04 i30, 09 i4, 07 i1, 08 c11, 08 i2, 08 i6, 08 i7, 08 i9
- Produce: `agents/implementer.md`
- Ficheros: crear `agents/implementer.md`, `tests/agents/implementer.bats`
- Qué hace: 04, "atlas:implementer", puntos 1 a 8.
- Tests: sin `model` ni `tools`; `isolation: worktree`; `disallowedTools: Agent`; nombra `${CLAUDE_PLUGIN_ROOT}/protocols/debugging.md`, `Tarea N · `, `Arreglo N · ` y `Estado:`. Comando: `atlas-test agents/implementer`
- Hecha cuando: pasan los tests y `atlas-test`.

### Tarea 26 · `atlas:reviewer`
- Cubre: 05 i4, 05 i11, 05 i12, 05 i15, 05 i16, 08 c11, 08 i2, 08 i6, 08 i7, 08 i9
- Produce: `agents/reviewer.md`
- Ficheros: crear `agents/reviewer.md`, `tests/agents/reviewer.bats`
- Qué hace: 05, "atlas:reviewer".
- Tests: `model: opus`, `tools: Read, Grep, Glob, Bash`. Comando: `atlas-test agents/reviewer`
- Hecha cuando: pasan los tests y `atlas-test`.

### Tarea 27 · `atlas:merger`
- Cubre: 06 i15, 06 i16, 06 i17, 06 i18, 07 i1, 08 c11, 08 i2, 08 i6, 08 i7, 08 i9
- Produce: `agents/merger.md`
- Ficheros: crear `agents/merger.md`, `tests/agents/merger.bats`
- Qué hace: 06, "atlas:merger".
- Tests: `model: opus`, `disallowedTools: Agent`, sin `tools`. Comando: `atlas-test agents/merger`
- Hecha cuando: pasan los tests y `atlas-test`.

### Tarea 28 · Protocolo de ejecución
- Cubre: 04 i1, 04 i2, 04 i4, 04 i5, 04 i7, 04 i8, 04 i9, 04 i11, 04 i12, 04 i13, 04 i14, 04 i15, 04 i21, 04 i22, 04 i23, 04 i24, 04 i26, 04 i27, 04 i28, 04 i29, 04 i31, 04 i32, 04 i33, 03 i18, 07 i1, 09 i10, 08 i2, 08 i6
- Quién: general-purpose (reglas de atlas:implementer)
- Modelo: opus
- Depende de: tarea 1
- Produce: `protocols/execute.md`
- En paralelo con: 16 a 27, 29
- Ficheros: crear `protocols/execute.md`, `tests/protocols/execute.bats`
- Qué hace: 04 entero menos la definición del implementador, y el replan de 03.
- Tests: existe; nombra `phase: execute`, `Tarea N · `, `worktree-agent-`, `git worktree unlock`, `run` y el tope de 3 tareas a la vez. Comando: `atlas-test protocols/execute`
- Hecha cuando: pasan los tests y `atlas-test`.

### Tarea 29 · Protocolo de depuración
- Cubre: 09 i1, 09 i2, 09 i3, 09 i5, 09 i6, 09 i11, 09 i15, 08 i2, 08 i6
- Quién: general-purpose (reglas de atlas:implementer)
- Modelo: opus
- Depende de: tarea 1
- Produce: `protocols/debugging.md`, `protocols/debugging/trace-back.md` (seguir un dato hacia atrás), `protocols/debugging/waits.md` (esperas por condición en lugar de por tiempo), `protocols/debugging/polluting-test.md` (qué test ensucia a otro)
- En paralelo con: 16 a 28
- Ficheros: crear esos cuatro y `tests/protocols/debugging.bats`
- Qué hace: 09, tipo de fallo, método y cuándo preguntar, con palabras propias a partir de la 09 (sin leer el texto de Superpowers).
- Tests: cada `debugging/…` que nombra `protocols/debugging.md` existe y se nombra con su ruta relativa, sin `${CLAUDE_PLUGIN_ROOT}`. Comando: `atlas-test protocols/debugging`
- Hecha cuando: pasan los tests y `atlas-test`.

### Tarea 30 · El plugin completo
- Cubre: 08 c8, 08 c10, 08 c11
- Quién: general-purpose (reglas de atlas:implementer)
- Modelo: sonnet
- Depende de: tareas 1 a 29
- Produce: `tests/package.bats`, `README.md` al día
- En paralelo con: ninguna
- Ficheros: crear `tests/package.bats`; modificar `README.md`
- Qué hace: comprueba el plugin entero y escribe en el README cómo se instala y se actualiza (08).
- Tests: `claude plugin validate .` sale 0 sin errores; hay exactamente siete skills (`init`, `understand`, `design`, `plan`, `review`, `close`, `debug`), todas con `disable-model-invocation: true`; hay exactamente los siete agentes de la tabla de 04, cada uno con su frontmatter. Comando: `atlas-test package`
- Hecha cuando: pasan los tests y `atlas-test`, y `claude --plugin-dir ~/atlas` en otra sesión muestra los siete comandos.
