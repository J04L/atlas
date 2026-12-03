---
depends_on: [07-guardrails, 08-packaging]
---
# 00 · init

`/atlas:init` prepara un proyecto para atlas. La persona lo lanza una vez por proyecto, antes de la primera feature, y lo puede relanzar cuando algo cambie (otro framework de tests, otra forma de cerrar). Primero comprueba, después propone y, con el sí de la persona, escribe y hace commit. Nada se escribe antes de ese sí.

Las demás fases dan la configuración por hecha: `/atlas:understand` (01) comprueba que existe `.claude/atlas.json` y, si no, dice "lanza `/atlas:init`" y para.

## Cómo va

1. **Comprueba lo que atlas necesita.** Si algo falta, dice qué y cómo arreglarlo, y no sigue.
   - Que es un repo de git.
   - Que `gh` tiene la sesión iniciada y que el repo tiene remoto en GitHub, con acceso.
   - Que está `jq`. Si no, dice cómo instalarlo (`brew install jq`, `sudo apt install jq`).
2. **Averigua la rama principal**: primero se la pregunta a GitHub y, si no puede, la saca de git. Si tiene dudas, le pregunta a la persona.
3. **Detecta los comandos del proyecto** (abajo), lo que necesita un worktree para funcionar, si las tareas pueden ir en paralelo (abajo) y la forma de cerrar, y se lo propone todo a la persona de una vez (ejemplo abajo), diciendo de dónde sale cada línea.
4. **Con el sí de la persona**, escribe:
   - `.claude/atlas.json` con `base`, `install`, `test`, `check`, `format`, `skip`, `parallel` y `close` (07);
   - `.worktreeinclude` con los ficheros ignorados que un worktree necesita copiados (`.env`, `.env.test`…), si los hay. En cada copia, el hook de preparar el worktree pone las variables del hueco de esa tarea (07);
   - `worktree.baseRef: "head"` en `.claude/settings.json`, sin tocar los ajustes que ya tenga;
   - `.atlas/tmp/` y `.claude/worktrees/` en `.gitignore` (las pruebas temporales del principal, 09, y los propios worktrees, 04). Si el proyecto ignora la carpeta `.claude/` entera, cambia esa línea por `.claude/*` y añade debajo `!.claude/atlas.json` y `!.claude/settings.json`, para que la configuración se versione: git no deja recuperar un fichero de una carpeta ignorada entera, pero sí de `.claude/*`, y los worktrees y lo demás de `.claude/` siguen ignorados;
   - las **exclusiones en las herramientas del proyecto**: `.atlas/` y `.claude/worktrees/` fuera de todas las herramientas que recorren el repo: formateador, linters, lanzador de tests y comprobador de tipos (`.prettierignore`, la configuración de vitest, jest o pytest, `tsconfig`…). `.atlas/` tiene el diseño y las pruebas temporales del principal (`.atlas/tmp/`, 09), que no son del proyecto. Muchas de estas herramientas no leen `.gitignore`: sin esto, `check` marcaría el diseño como mal formateado y los tests de la carpeta del proyecto ejecutarían los de los worktrees;
   - y crea la etiqueta `atlas` en GitHub si no existe, con su color y su descripción. Si ya existe, no la toca.

   Lo escribe a la vista, con Edit, o con Write si el fichero es nuevo: `.claude/` es una carpeta protegida de Claude Code, así que en el modo que pregunta la persona confirma cada fichero (en modo automático lo decide el clasificador de Claude Code).
5. **Ejecuta `check` y `test`** con `atlas-test` y espera el resultado. Si tarda más de 2 minutos, Claude Code pasa la orden a segundo plano y avisa al terminar (07). Si fallan, se lo dice a la persona y le explica la consecuencia: mientras fallen, el hook de antes del commit (07) bloqueará los commits de código de atlas. La configuración se guarda igual.
6. **Hace commit** de todo en la rama en la que está, normalmente la principal, y lo sube, para que el otro ordenador tenga la misma configuración.

**Relanzarlo.** Si `.claude/atlas.json` ya existe, enseña lo que hay y lo que detecta ahora, y propone solo las diferencias. Lo que la persona cambió a mano no se pisa sin preguntar.

**"main" en este diseño.** Donde las partes dicen `main`, se refieren a la rama principal del proyecto, la que init apunta en `base`. Los scripts leen `base`; no dan por hecho que se llama `main`.

## Detectar los comandos

El agente busca en este orden, y también tiene en cuenta cualquier otra fuente que encuentre:
1. La CI (`.github/workflows/`): lo que ejecuta es lo que el proyecto considera "pasar". Se usa como prueba para la persona, no para copiar pasos sin entenderlos (la CI también despliega, usa matrices…).
2. Los `scripts` de `package.json`. El `test` de relleno que pone `npm init` ("no test specified") no cuenta.
3. El `Makefile`.
4. `pyproject.toml` (pytest, ruff, mypy…).
5. Las convenciones de cada lenguaje: `cargo test`, `go test ./...`, `go vet ./...`.

- El gestor de paquetes (npm, pnpm, bun…) sale del fichero de bloqueo, y de él sale `install`, la orden que instala las dependencias tal como están fijadas (`npm ci`, `pnpm install --frozen-lockfile`). Si el proyecto no tiene dependencias que instalar, `install` es `null`.
- Lo que un worktree necesita: un worktree solo lleva los ficheros versionados. Las dependencias las instala un hook al crearlo (07); los ficheros ignorados que hacen falta para ejecutar el proyecto (`.env`…) se copian con `.worktreeinclude`.
- `check` es siempre la versión que solo mira (`prettier --check`, `ruff check`), nunca la que reescribe ficheros. Lo que reescribe va en `format`.
- `check` incluye **todo lo que la CI comprueba sin ejecutar el código** (tipos, lint, formato), para que lo que pasa en cada commit de atlas sea lo mismo que pasará en la CI. Si init ve que la CI se deja algo que el proyecto sí tiene (por ejemplo, no comprueba los tipos y hay `tsconfig`), se lo propone a la persona como mejora y le ofrece dejarlo como issue en el backlog; no toca la CI por su cuenta.
- Si no hay tests, `test` es `null`.
- **La forma de cerrar:** propone `pr` solo si el proyecto tiene CI, porque es lo único que aporta en un equipo de uno: la CI corre antes del merge (06). Sin CI, `merge`.

## ¿Pueden ir tareas en paralelo?

Solo si los tests de dos tareas a la vez no se pueden pisar. Init busca qué comparten los tests (la configuración de tests, `.env.example`, `docker-compose.yml`, los servicios de la CI) y, para cada recurso, mira si se puede separar cambiando una variable de entorno. Es la forma habitual de trabajar con varios worktrees: cada uno tiene su propio fichero de entorno, con su base de datos y su puerto.

La variable tiene que estar en un fichero de entorno ignorado que el proyecto ya lee (`.env`, `.env.test`…) y que va en `.worktreeinclude`. Así, al crear el worktree de una tarea, Claude Code copia ese fichero y el hook de preparar el worktree cambia en la copia el valor por el del hueco (07). Todo lo que se ejecuta en ese worktree (tests, migraciones, el servidor) usa su hueco sin hacer nada especial, y el fichero de la carpeta del proyecto no se toca. Si el proyecto solo lee la variable del entorno de la terminal, no se puede separar así.

| Recurso | Cómo se separa |
|---|---|
| Base de datos (Postgres, MySQL) | `DATABASE_URL=…/tienda_test_{slot}`, si los tests leen la variable |
| Puerto | `PORT=300{slot}`, si se lee de una variable |
| Redis | `REDIS_URL=…/{slot}` (bases numeradas) |
| SQLite con ruta dentro del repo | nada: cada worktree ya tiene su copia |
| Ficheros temporales | `TMPDIR` por hueco |
| Contenedor de Docker con nombre fijo, o un valor escrito a mano en el código | no se puede |

- Si todo se puede separar, propone `parallel` con las variables de cada hueco y un `setup` que prepara sus recursos (por ejemplo, crear la base si no existe y aplicar las migraciones). Las bases de los huecos se crean la primera vez y se reutilizan. Si no encuentra cómo prepararlos (no hay orden para crear la base), se lo pregunta a la persona; si no hay forma, propone `"parallel": false`.
- Si algo no se puede separar, propone `"parallel": false`, lo explica, y atlas nunca pone tareas en paralelo en ese proyecto.
- Si los tests no usan nada compartido que haga falta separar, propone `"parallel": true`.
- Si el proyecto no tiene tests (`"test": null`), propone `"parallel": false`: todavía no se sabe qué compartirán. Cuando una tarea instale los tests, el principal propone relanzar `/atlas:init` para decidirlo (04).

## La propuesta

```
Este proyecto aún no está preparado para atlas. Propongo:

.claude/atlas.json
  base:   main                     ← la rama principal en GitHub
  install: pnpm install --frozen-lockfile  ← hay pnpm-lock.yaml
  test:   pnpm test                ← es lo que ejecuta tu CI (ci.yml)
  check:  pnpm tsc --noEmit && pnpm prettier --check .   ← tu CI pasa los dos
  format: pnpm prettier --write {file}   ← hay .prettierrc
  skip:   docs/**, **/*.md         ← no tienen código
  parallel: DATABASE_URL=…/tienda_test_{slot}, PORT=300{slot}
            setup: pnpm db:create --if-not-exists && pnpm db:migrate
                                   ← tus tests usan Postgres y el puerto 3000, y los leen de variables
  close:  pr                       ← tienes CI; con PR la ves pasar antes del merge

.claude/settings.json   + worktree.baseRef: "head"
.gitignore              + .atlas/tmp/, .claude/worktrees/
.worktreeinclude        + .env          ← los tests leen DATABASE_URL y PORT de aquí, y está ignorado
.prettierignore         + .atlas/, .claude/worktrees/   ← tu CI pasa prettier --check sobre todo el repo
vitest.config.ts        + exclude .atlas/**, .claude/worktrees/**   ← vitest no lee .gitignore
GitHub                  + etiqueta "atlas" (no existe)

Después ejecutaré check y test una vez. ¿Lo guardo así?
```

## Criterios

Init lo hace el agente al leer su skill, así que sus antiguos criterios son instrucciones (2026-12-02).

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

## Instrucciones

- i1. `skills/init/SKILL.md`: un recurso de los tests que no se puede separar por una variable de un fichero de entorno lleva a proponer `"parallel": false`, explicando por qué. Nunca propone paralelo con recursos que dos tareas pisarían.
- i2. `skills/init/SKILL.md`: antes de nada comprueba que es un repo de git, que `gh` tiene la sesión iniciada (comprobándolo de verdad, no dándolo por bueno), que el repo tiene remoto en GitHub con acceso y que está `jq`. Si falta algo, dice qué y cómo arreglarlo, y no sigue.
- i3. `skills/init/SKILL.md`: la rama principal se la pregunta primero a GitHub y, si no puede, la saca de git; si no está seguro, le pregunta a la persona. Nunca supone que se llama `main`.
- i4. `skills/init/SKILL.md`: propone todo de una vez, diciendo de dónde sale cada línea, y escribe solo con el sí de la persona. No se inventa comandos ni escribe nada antes del sí.
- i5. `skills/init/SKILL.md`: en `check` pone la versión del formateador o del linter que solo mira; la que reescribe ficheros va en `format`.
- i6. `skills/init/SKILL.md`: añade `worktree.baseRef: "head"` a `.claude/settings.json` manteniendo los ajustes que ya tenga. No sobrescribe el fichero.
- i7. `skills/init/SKILL.md`: crea la etiqueta `atlas` en GitHub solo si no existe; si existe, no le cambia el color ni la descripción.
- i8. `skills/init/SKILL.md`: ejecuta `check` y `test` y espera el resultado. Si fallan, se lo dice a la persona y le explica que el hook de antes del commit bloqueará los commits de código mientras fallen, y guarda la configuración igual. Le explica también que, mientras fallen, `/atlas:understand` no podrá crear la rama de una feature, y que la puerta es `/atlas:debug` (09).
- i9. `skills/init/SKILL.md`: si `.claude/atlas.json` ya existe, enseña lo que hay y lo que detecta ahora, y propone solo las diferencias. No pisa sin preguntar lo que la persona cambió a mano.
- i10. `skills/init/SKILL.md`: propone excluir `.atlas/` y `.claude/worktrees/` de todas las herramientas que recorren el repo (formateador, linters, lanzador de tests, comprobador de tipos), para que ni `check`, ni los tests, ni la CI fallen por el diseño, las pruebas temporales o las copias de los worktrees.
- i11. `skills/init/SKILL.md`: solo separa un recurso por una variable que el proyecto lee de un fichero de entorno ignorado, y pone ese fichero en `.worktreeinclude`. Si los tests no usan nada compartido que haga falta separar, propone `"parallel": true`.
- i12. `skills/init/SKILL.md`: si no sabe cómo preparar los recursos de un hueco (crear la base, aplicar las migraciones), se lo pregunta a la persona antes de proponer `setup`; si no hay forma, propone `"parallel": false`.
- i13. `skills/init/SKILL.md`: añade `.atlas/tmp/` y `.claude/worktrees/` a `.gitignore`. Si el proyecto ignora `.claude/` entero, cambia esa línea por `.claude/*` y añade las excepciones `!.claude/atlas.json` y `!.claude/settings.json`.
- i14. `skills/init/SKILL.md`: escribe lo que va en `.claude/` a la vista, con Edit o con Write si el fichero es nuevo, para que la persona lo vea y, en el modo que pregunta, lo confirme.
- i15. `skills/init/SKILL.md`: al terminar hace commit de todo en la rama en la que está y lo sube.
- i16. `skills/init/SKILL.md`: propone cerrar con `pr` solo si el proyecto tiene CI; sin CI, `merge`.
- i17. `skills/init/SKILL.md`: en `check` pone todo lo que la CI comprueba sin ejecutar el código (tipos, lint, formato), para que cada commit de atlas pase lo mismo que pasará la CI. No deja fuera de `check` algo que la CI comprueba.
- i18. `skills/init/SKILL.md`: si ve que la CI se deja algo que el proyecto tiene (comprobar los tipos, el formato…), se lo propone a la persona como mejora y le ofrece abrirlo como issue en el backlog. No cambia la CI por su cuenta.
- i19. `skills/init/SKILL.md`: en un proyecto sin tests (`"test": null`) propone `"parallel": false`, porque aún no se sabe qué compartirán los tests.
- i20. `skills/init/SKILL.md`: escribe siempre todas las claves de `atlas.json`, con `null` cuando toca (`"test": null` en un proyecto sin tests, `"install": null` sin dependencias), y saca `install` del fichero de bloqueo, en su versión fijada. No deja ninguna clave sin escribir, porque si falta `test` el hook de antes del commit bloquea todos los commits de código.

## Decisiones

- 2026-12-02: `/atlas:init` es un comando propio que se lanza una vez por proyecto, y se puede relanzar. Porque la configuración del proyecto estaba repartida entre 01, 03 y 06, con ramas de "la primera vez" en cada una; así cada fase da por hecha la configuración, y los errores de configuración salen al principio y no en mitad de una feature.
- 2026-12-02: init primero propone y solo escribe con el sí de la persona; al relanzarlo, propone solo las diferencias y no pisa lo cambiado a mano. Tomado de la idea de `/project-init` de ECC (proponer antes de escribir y no pisar lo que existe). Porque init toca la configuración del proyecto, y la persona tiene que ver y decidir cada cambio.
- 2026-12-02: la configuración va en `.claude/atlas.json`, en la rama principal, y la rama principal sigue sin `.atlas/`. Init hace commit de todo y lo sube; si el proyecto ignora `.claude/` entero, cambia la línea por `.claude/*` con las excepciones de `atlas.json` y `settings.json`. Porque la configuración es del proyecto, la necesita cada feature que sale de la rama principal y tiene que llegar al otro ordenador, mientras que `.atlas/` es solo para los diseños. Probado con git el 2026-12-03: con `.claude/` y `!.claude/atlas.json`, git no ve el fichero; con `.claude/*` y las dos excepciones, solo ve esos dos y los worktrees siguen ignorados. Coste aceptado: `.claude/` es una carpeta protegida y cada cambio pide confirmación, cosa que solo pasa con init y, muy de vez en cuando, cuando una tarea escribe `test` en `atlas.json` en un proyecto que no tenía tests (03).
- 2026-12-02: init comprueba `gh` con sesión, el remoto en GitHub y `jq`, y sin ellos no sigue. Porque atlas necesita GitHub (08), y los scripts de los hooks leen con `jq` lo que les pasa Claude Code: sin `jq`, con un diseño en marcha, bloquean los commits a propósito (07).
- 2026-12-02: init averigua la rama principal y la apunta en `base`; en el diseño, `main` quiere decir esa rama. Porque crear la rama de la feature, revisar y cerrar dependen de ella, y no todos los proyectos la llaman `main`. GitHub es la fuente fiable; `origin/HEAD` puede no existir y `git remote show` sale traducido.
- 2026-12-02: init siempre pone `worktree.baseRef: "head"` en `.claude/settings.json` del proyecto. Porque, probado en Claude Code 2.1.330, el plugin no puede fijarlo (08), y en el proyecto sí funciona, incluso escrito con la sesión ya abierta.
- 2026-12-02: init apunta `install`, y las dependencias de un worktree se instalan, no se enlazan con `worktree.symlinkDirectories`; los ficheros ignorados que un worktree necesita (`.env`…) van en `.worktreeinclude`. Porque un worktree solo lleva los ficheros versionados, y un `node_modules` enlazado sería un recurso compartido: una tarea que instala o actualiza una dependencia cambiaría el de todas las que van en paralelo. Probado en Claude Code 2.1.330: `.worktreeinclude` copia los ficheros ignorados que nombra y `symlinkDirectories` enlaza carpetas.
- 2026-12-02: init ejecuta `check` y `test` con `atlas-test` y espera el resultado; si fallan, avisa de que el hook bloqueará los commits de código y guarda la configuración igual. Porque así se sabe desde el principio si el proyecto ya tenía fallos. Una orden que tarda más de 2 minutos no se corta: Claude Code la pasa a segundo plano y avisa al terminar (07).
- 2026-12-03: init decide si las tareas pueden ir en paralelo: `parallel` vale `true` (sin nada que separar), `false` (algo no se puede separar) o las variables y el `setup` de cada hueco. Solo separa un recurso por una variable que el proyecto lee de un fichero de entorno ignorado que va en `.worktreeinclude`; el hook de preparar el worktree cambia la variable en la copia de cada worktree (07). Si no sabe cómo preparar un hueco, pregunta. Porque el paralelo solo es seguro si dos tareas no pueden pisarse los tests, casi todos los proyectos configuran sus recursos con variables de entorno, y poner cada hueco en el fichero de entorno del worktree es la forma habitual de trabajar con varios worktrees: todo lo que se ejecuta allí usa su hueco. Se descartó un fichero aparte (`.env.atlas`) que solo leía `atlas-test`, porque una migración lanzada a mano usaba la base de datos del proyecto. Un `setup` inventado dejaría los huecos sin preparar. En un proyecto sin tests propone `false`, y cuando una tarea instala los tests el principal propone relanzar init: con `true`, unos tests nuevos contra una base de datos compartida fallarían unas veces sí y otras no.
- 2026-12-02: init pregunta la forma de cerrar y propone `pr` solo si hay CI. Porque así toda la configuración del proyecto se decide en un sitio y de una vez (se descartó preguntarla la primera vez que se cierra, 06), y en un equipo de uno merge y PR hacen el mismo merge en local: lo único que añade el PR es ver pasar la CI antes.
- 2026-12-02: la etiqueta `atlas` se crea solo si no existe. Porque recrearla con `--force` pisaría el color y la descripción que la persona le haya puesto.
- 2026-12-02: init añade a `.gitignore` `.claude/worktrees/` y `.atlas/tmp/`. Porque los worktrees se crean dentro del proyecto, y sin ignorarlos `git status` los ve (el hook pasaría la suite en commits que solo tocan el diseño); y `.atlas/tmp/` es donde el principal escribe sus pruebas temporales (09), dentro del proyecto pero fuera de git. Se descartó `.git/atlas/tmp/`, porque `.git/` es una carpeta protegida de Claude Code y cada script temporal pediría permiso.
- 2026-12-02: init excluye `.atlas/` y `.claude/worktrees/` de todas las herramientas del proyecto que recorren el repo: formateador, linters, lanzador de tests y comprobador de tipos. Porque varias no leen `.gitignore` y entran en carpetas que empiezan por punto: probado con prettier 3.8.1, que marcó las partes del diseño, y visto en el código de vitest 5.0.3, que busca tests dentro de los worktrees; y en `.atlas/tmp/` puede quedar un script temporal que el lanzador de tests o el comprobador de tipos leerían. Se descartó sacar los worktrees del proyecto con un hook `WorktreeCreate`: funciona, pero ese hook sustituye la creación de worktrees de Claude Code en todas las sesiones y proyectos, sin vuelta atrás, y desactiva `.worktreeinclude`.
- 2026-12-02: lo que hace init son instrucciones de su skill, no criterios (02). Porque todo lo hace el agente al leer la skill, y lo que se comprueba es que la skill lo dice.
- 2026-12-03: `check` incluye todo lo que la CI comprueba sin ejecutar el código, y si la CI se deja algo que el proyecto tiene, init lo propone como mejora y ofrece dejarlo en el backlog. Porque así nada que pase los commits de atlas puede fallar después en la CI (por ejemplo, un fichero sin formatear con una CI que pasa `prettier --check` y un `check` que solo pasa `tsc`), y el cierre no necesita un camino para una CI en rojo (06). Lo de proponer mejoras a la CI lo pidió la persona.
