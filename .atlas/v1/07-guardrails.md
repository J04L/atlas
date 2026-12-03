---
depends_on: [03-plan, 04-execute]
---
# 07 · guardrails

Las barreras de atlas: lo que se cumple aunque el agente se olvide. Son hooks del plugin, sin comando. Aquí está el catálogo de todos los hooks de atlas, el fichero `.claude/atlas.json` que les dice cómo se comprueba cada proyecto, la orden `atlas-test` y el detalle de los hooks que se definen en esta parte.

Un plugin no puede traer reglas de permisos, solo hooks. Por eso todo lo que en otras partes se llamaba "regla de permisos" es aquí un hook.

## Catálogo de hooks

| Hook | Cuándo salta | Qué hace | ¿Bloquea? | Definido en |
|---|---|---|---|---|
| formato | al editar un fichero (`PostToolUse` sobre Edit y Write) | formatea ese fichero con `format`, salvo en `.atlas/` y en `skip`; en un worktree, espera a que termine su instalación | no | 07 |
| antes del commit | toda orden de Bash; actúa si dentro hay un `git commit` (`PreToolUse` sobre Bash) | pasa `check` y `test` sobre todo el proyecto | sí | 07 |
| aprobación | `git push` y `git merge` hacia la rama principal que traen atlas (`PreToolUse` sobre Bash) | le pide permiso a la persona con el diálogo de Claude Code | sí (pregunta) | 07 |
| copiar el plan | al aprobar el plan (`PostToolUse` sobre ExitPlanMode) | lo copia a `plan.md` | no | 03 |
| fase | al abrir o retomar una sesión, al compactar y tras `/clear` (`SessionStart`) | le recuerda al principal la fase y el tema, y qué instrucciones leer | no | 07 |
| compactar | justo antes de compactar, a mano o sola (`PreCompact`) | le dice a Claude Code qué tiene que conservar el resumen según la fase, con los datos del disco | no | 07 |
| preparar el worktree | arranca un `atlas:implementer` en un worktree (`SubagentStart`) | le da un hueco, pone sus variables en las copias de los ficheros de entorno del worktree y lanza `install` y `setup` en segundo plano | no | 07 |
| usar el plugin | `Read` de un fichero o `Bash` (`PreToolUse` sobre Read y Bash) | aprueba sin preguntar leer un fichero del propio plugin o ejecutar uno de sus scripts (`scripts/`, `bin/`); con lo demás no dice nada | no | 07 |

Solo dos bloquean, o preguntan: antes del commit y aprobación. Los dos se declaran con `"onFailure": "block"`: si su script falla o no arranca, Claude Code bloquea la acción en lugar de dejarla pasar. Los demás informan o preparan cosas sin parar el trabajo.

**Qué decisión puede dar cada hook**, según el modo de permisos de la sesión, que el hook recibe en su entrada:
- **"Permitir"**, solo en el modo que pregunta. En modo automático, el hook no dice nada y deja decidir al clasificador de Claude Code, porque un "permitir" de un hook se salta ese clasificador. Hoy solo lo da el hook de usar el plugin.
- **"Preguntar"**, en cualquier modo. Es una aprobación que quiere la persona (push y merge a la rama principal), no una protección contra algo peligroso, y el clasificador podría dejarla pasar. Un "preguntar" de un hook llega como diálogo también en modo automático.
- **"Bloquear"**, siempre que toque, en cualquier modo.

## Cuándo actúa cada hook

Los hooks de un plugin saltan en todas las sesiones, no solo cuando se usa atlas (08). Por eso cada script mira primero si le toca y, si no, termina sin hacer nada.

**Dónde se mira.** Lo que un hook comprueba lo mira en el repo donde se ejecuta la orden: la carpeta que le pasa Claude Code en su entrada (`cwd`, que sigue a los `cd` del agente) o la de un `git -C carpeta`. Si ahí no hay un repo de git, o no se cumple lo que ese hook necesita (abajo), termina sin hacer nada.

**Sin `jq`, atlas no funciona bien, y los hooks frenan de más a propósito.** La entrada se lee con `jq`. Si falta, el hook no puede leer ni la carpeta ni la orden, así que mira el repo de la carpeta en la que arranca su proceso, y busca las palabras en el texto en bruto de su entrada. Si en ese repo hace falta actuar:
- el de antes del commit, con un diseño en marcha, bloquea diciendo "falta `jq`" y cómo instalarlo, pero solo si el texto en bruto contiene `commit`; con cualquier otra orden no hace nada;
- el de aprobación, en un proyecto con atlas, pregunta, diciendo que sin `jq` no puede saber adónde va la orden, pero solo si el texto en bruto contiene `push` o `merge`;
- los que no bloquean terminan sin hacer nada; el de fase, además, avisa de que falta.

El texto en bruto lleva también la descripción de la orden y la carpeta, así que pueden frenar órdenes que no lo necesitan (un `git log --grep commit`, cada push de la rama): es el precio de no poder leer la orden, y el aviso del hook de fase dice cómo instalar `jq`. Los criterios de esta parte dan `jq` por instalado, salvo c1, c22, c30, c48 y c49. Así, sin `jq`, ningún hook para nada en un proyecto sin atlas.

**Hay un diseño en marcha** si el repo tiene **versionado** algún `.atlas/<tema>/BRIEF.md` (`git ls-files`, buscado desde la raíz del repo). Se mira lo versionado y no la carpeta del disco: al volver a `main`, git deja en el disco los ficheros ignorados, y una carpeta vacía o con restos no debe activar nada. Lo versionado de `.atlas/<tema>/` está en la rama `atlas/<tema>` y en los worktrees que parten de ella, y nunca en `main`. No sirve mirar el nombre de la rama: el worktree de una tarea está en una rama `worktree-agent-…`.

- **Antes del commit, formato, copiar el plan, fase y compactar:** solo si hay un diseño en marcha.
- **Preparar el worktree:** además, solo si el subagente es `atlas:implementer` (lo dice `agent_type`) y está en un worktree.
- **Usar el plugin:** en cualquier repo, también sin atlas, porque `/atlas:init` y `design.sh` se usan antes de que haya configuración o diseño; solo en los modos en que Claude Code pregunta antes de ejecutar (`default` y `plan`); en los demás no dice nada. Solo aprueba:
  - leer un fichero cuya ruta, con los `..` resueltos, está dentro de `${CLAUDE_PLUGIN_ROOT}`;
  - una orden que es **únicamente** un script de `${CLAUDE_PLUGIN_ROOT}/scripts/` o `bin/` con sus argumentos, con su ruta o, para los de `bin/`, por su nombre (`atlas-test`, `atlas-criteria`).

  **Ante la duda, no aprueba.** No busca los caracteres peligrosos para prohibirlos, porque una lista así nunca está completa (faltaba el `&` solo, el salto de línea…). Al revés: solo aprueba si la orden entera encaja en una forma muy simple, el nombre o la ruta del script seguido de argumentos hechos de letras, números, rutas, `-`, `=`, `.`, `/`, `:` y comillas simples. Con cualquier otra cosa (`&`, `;`, `|`, `$`, comillas invertidas o dobles, redirecciones, un salto de línea, un carácter raro) no dice nada, y la orden sigue su camino normal: Claude Code le pregunta a la persona. Lo que cuesta: alguna vez se pregunta por una orden de atlas inofensiva. Sin este hook, `design.sh` pediría permiso cada vez que no se ejecuta en el mismo turno en que se lanzó la skill.
- **Formato:** en el worktree de una tarea, espera a que termine la instalación de dependencias, como `atlas-test`: si no, el formateador aún no existe y los primeros ficheros quedarían sin formatear. Además, nunca sobre ficheros de `.atlas/` ni de `skip`, para que el diseño no cambie de forma al editarlo.
- **Aprobación:** en un proyecto con atlas (tiene `.claude/atlas.json`), cuando el destino es la rama principal (`base`) y lo que se mueve trae atlas, o cuando no puede saberlo (abajo).

Así, en un proyecto donde no se usa atlas ningún hook bloquea ni pregunta nada. En un trabajo de un proyecto con atlas que no pasa por él, tampoco, salvo el hook de aprobación cuando no puede saber si una orden sube algo de atlas a la rama principal: entonces pregunta.

## `.claude/atlas.json`

Dice cómo se comprueba el código de este proyecto. Va en el repo, viaja con git y llega a `main` (no está en `.atlas/`), así que vale en cualquier ordenador y para cualquiera que clone el proyecto. Lo escribe `/atlas:init` (00).

| Clave | Qué es | Ejemplo |
|---|---|---|
| `base` | la rama principal del proyecto; en este diseño, `main` quiere decir esta rama (00) | `"main"` |
| `install` | instala las dependencias tal como están fijadas; lo usan el hook que prepara el worktree, el principal tras juntar una tarea que cambió dependencias (04) y el cierre tras traer `main` (06). `null` si no hay | `"npm ci"` |
| `test` | ejecuta los tests: las pruebas que escribimos, que ejecutan el código para ver si hace lo que debe. `null` si el proyecto no tiene | `"npm test"` |
| `check` | lee todo el proyecto sin ejecutarlo: lint, comprobación de tipos y formato, lo mismo que comprueba la CI sin ejecutar el código (00). `null` si no hay | `"npx tsc --noEmit && npx prettier --check ."` |
| `format` | formatea un fichero; `{file}` es la ruta. `null` si no hay | `"npx prettier --write {file}"` |
| `skip` | rutas cuyos cambios no necesitan comprobación. `.atlas/**` va siempre, sin escribirlo | `["docs/**", "**/*.md"]` |
| `parallel` | si las tareas pueden ir en paralelo y cómo se separan sus recursos de tests: las variables de cada hueco (`{slot}` es el número), que van en los ficheros de entorno del worktree, y la orden que los prepara. `true` si van en paralelo sin variables; `false` si los recursos no se pueden separar (00) | abajo |
| `close` | cómo se cierra en este proyecto: `"merge"` o `"pr"` (06) | `"merge"` |

Un proyecto en TypeScript con Postgres:

```json
{
  "base": "main",
  "install": "pnpm install --frozen-lockfile",
  "test": "pnpm test",
  "check": "pnpm tsc --noEmit && pnpm prettier --check .",
  "format": "pnpm prettier --write {file}",
  "skip": ["docs/**", "**/*.md"],
  "parallel": {
    "env": { "DATABASE_URL": "postgres://localhost/tienda_test_{slot}", "PORT": "300{slot}" },
    "setup": "pnpm db:create --if-not-exists && pnpm db:migrate"
  },
  "close": "pr"
}
```

Un repo de documentos con un script de bash, sin tests:

```json
{ "base": "main", "install": null, "test": null, "check": "shellcheck scripts/*.sh", "format": null, "skip": [], "parallel": false, "close": "merge" }
```

En un proyecto nuevo, la tarea del plan que instala el framework de tests también escribe `test` (y `install` si hace falta) en el mismo commit. La persona puede cambiar cualquier clave a mano, o relanzar `/atlas:init`.

## `atlas-test`

Una orden del plugin (`bin/atlas-test`, 08) que pasa `check` y `test` de `atlas.json`. No carga variables: en el worktree de una tarea, los ficheros de entorno ya tienen las de su hueco (abajo), así que los tests usan sus recursos igual que cualquier otra orden. Pone su propio límite de 540 s (9 minutos) y, si se pasa, falla con el motivo ("los tests han tardado más de 9 minutos"). Lo que se escriba detrás (`atlas-test export`) se pasa a `test`, para ejecutar solo unos tests durante el TDD; el hook de antes del commit la llama sin nada detrás, con la suite entera.

**Si tarda más de 2 minutos.** Una orden de Bash que pasa de su límite (2 minutos si el agente no pide otro) no se corta: Claude Code la pasa a segundo plano, se lo dice al agente y le avisa cuando termina (documentación de la herramienta Bash). El agente espera ese aviso y lee la salida; no la vuelve a lanzar. Dentro del hook de antes del commit no pasa: el hook tiene su propio límite de 600 s.

Si la preparación del worktree sigue en marcha (instalando dependencias, 04), `atlas-test` **espera** a que termine, y si falló, falla diciendo por qué. También falla si el hook no pudo darle un hueco (abajo).

La usan el implementador, el hook de antes del commit, `design.sh new` (01), init (00), el principal al juntar (04), el cierre al traer `main` y el merger (06). El hook la llama por su ruta completa dentro del plugin. Así los tests se pasan siempre igual.

## El hook de antes del commit

Se declara sobre **todas** las órdenes de Bash, sin el filtro `if`, porque ese filtro es aproximado (probado: deja pasar `git -C carpeta commit` y salta con órdenes que llevan `$(…)`). El script decide si hay un commit, y **ante la duda, pasa los tests**:
- Si la orden es sencilla, decide con precisión. La parte en trozos por `;`, `&&`, `||`, `|`, `&` y saltos de línea, respetando las comillas. En cada trozo quita las variables del principio (`FOO=1`) y los prefijos que solo envuelven otra orden (`env`, `command`, `time`, `nohup`…), mira si la primera palabra es `git`, se salta sus opciones generales (`-C carpeta`, `-c clave=valor`, `--no-pager`…) y mira si lo siguiente es `commit` o un alias de git que lleva a `commit` (se lo pregunta a git: `git config alias.ci`). Si hay `-C carpeta`, los tests se pasan ahí.
- Si un trozo es `bash -c "…"`, `sh -c "…"` o `eval …`, mira dentro del texto con la misma regla.
- Si la orden lleva algo que no sabe leer con seguridad (paréntesis, llaves, `if … then`, `for … do`, funciones, sustituciones) y en su texto aparecen `git` y `commit`, la trata como un commit. No intenta prever todas las formas de la terminal: una lista así nunca está completa, y lo que faltaba entraba sin tests. Lo que cuesta: alguna vez pasa los tests sin hacer falta, por ejemplo con `(cd a && git log --grep commit)`.
- Si no hay ningún commit, termina al momento. Los scripts del proyecto no se miran por dentro: el implementador hace sus commits con `git commit` directamente.

Cuando hay un commit, hace esto, en orden:

1. **Busca la raíz del repo** con `git rev-parse --show-toplevel`, a partir de la carpeta que le pasa Claude Code (`cwd`) o de la del `-C`. Esa carpeta es donde está la terminal, que puede ser una subcarpeta, o el worktree de una tarea. Si ese repo no tiene un diseño en marcha, termina sin hacer nada. De la raíz lee `atlas.json`.
2. **Mira qué ha cambiado con `git status`**, no qué entra en el commit, porque los tests se ejecutan sobre los ficheros del disco. Así da igual si el `git add` va en la misma orden que el commit.
3. **Si todos los cambios están en `.atlas/**` o en `skip`, deja pasar** sin leer nada más. Por eso los commits de las fases 01, 02 y 03 no pasan tests (la comprobación de la rama principal que hace `design.sh new` es otra cosa, 01).
4. **Si falta `atlas.json`, o le falta la clave `test`, bloquea** y explica qué falta ("lanza `/atlas:init`"). Nunca se salta en silencio.
5. **Pasa `atlas-test`** en esa raíz: `check` si existe, y `test` si no es `null`, sobre todo el proyecto. En el worktree de una tarea usa los recursos de su hueco, porque están en sus ficheros de entorno.
6. **Si algo falla, bloquea** y le devuelve al agente la salida del error. El agente lo arregla y vuelve a intentar el commit.

Además:
- **Se declara con `timeout: 600` y `"onFailure": "block"`.** El límite de `atlas-test` (540 s) queda por debajo del de Claude Code, y si aun así el hook se rompe o se pasa de tiempo, la acción se bloquea. Por defecto, Claude Code deja pasar la orden cuando un hook falla o se corta.
- **Es un hook de Claude Code, no de git.** Solo afecta a los commits del agente; los de la persona desde su terminal no pasan por él, y el plugin no toca `.git/hooks`.
- **No choca con el TDD.** El implementador solo hace commit cuando el test ya pasa; el test que falla a propósito nunca llega a un commit.

## El hook de aprobación

Salta antes de un `git push` o un `git merge` cuyo destino es la rama principal (`base`) y que trae atlas. Devuelve "ask", y la persona ve el diálogo de permiso de Claude Code con el comando y el plugin que lo pide.

- **`git merge`**: si la rama actual es `base` y la rama que se fusiona tiene `.atlas/` (`git ls-tree`). Es el merge de 06.
- **`git push`**: si lo que se sube va a `base` (si la orden no lo dice, como en un `git push` a secas, el destino se le pregunta a git: la rama enlazada de la rama actual) y los commits que se suben tocan `.atlas/`, con `git log --full-history <remoto>..<rama> -- .atlas`. Sin `--full-history`, git no ve los commits del diseño detrás de un merge que lo deja fuera. Es el push de 06.
- **Si no puede saberlo**, en un proyecto con atlas (tiene `.claude/atlas.json`), pregunta. Cuenta como "no puede saberlo" una orden compuesta que cambia de rama antes del push o del merge (`git switch main && git merge …`), porque el hook mira la rama antes de que se ejecute nada. En un proyecto sin atlas no pregunta nunca.
- Ve el comando entero, así que también salta con órdenes compuestas (`ls && git push`).
- No pregunta al subir la rama `atlas/<tema>` (04 la sube a menudo), al juntar una tarea en `atlas/<tema>` ni en `git merge main` dentro de `atlas/<tema>` (06, para ponerla al día).

## El hook de fase

Salta al abrir una sesión, al retomarla, después de compactar y después de `/clear` (o de aprobar el plan con la opción de limpiar el contexto, que borra la conversación sin resumen). Si hay un diseño en marcha, lee `phase` y el tema en `_work.yaml` (02) y se lo recuerda al principal, con qué leer para seguir. Por ejemplo: "atlas: tema `csv`, fase `execute`. Lee `${CLAUDE_PLUGIN_ROOT}/protocols/execute.md` y `.atlas/csv/plan.md` antes de seguir".

Así, una sesión nueva, otro ordenador o una compactación recuperan las instrucciones de la fase en la que se estaba, aunque la skill de la fase ya no esté entera en el contexto.

Al abrir una sesión comprueba además, rápido, que están `jq` y la sesión de `gh`, y avisa si falta algo: en otro ordenador, `/atlas:init` no se ha ejecutado.

## El hook de compactar

Compactar es que Claude Code resume la conversación para que quepa en el contexto; lo que el resumen no recoge se pierde. Pasa en cuatro situaciones: cuando el contexto se llena, cuando la persona se aleja un rato (la compactación en reposo, que viene activada en la app de escritorio, así que será habitual), cuando la persona escribe `/compact`, y cuando un subagente llena su propio contexto. El agente no puede compactar por su cuenta.

Un hook `PreCompact` puede decir cómo resumir: lo que escribe son instrucciones para el resumen. El hook de fase actúa después (recuerda qué leer); este, antes (decide qué sobrevive). Con un diseño en marcha:

1. Si la persona escribió instrucciones detrás de `/compact` (`custom_instructions`), las repite primero, literalmente, para que nada de atlas las tape.
2. Escribe los datos que lee del disco, para que el resumen los lleve tal cual: el tema, la fase, la rama y la carpeta del diseño; en `design`, la parte en curso y si falta `design_review`; en `execute`, las tareas hechas (commits `Tarea N · `), los worktrees vivos con su rama y lo que hay en `run`; en `close`, la forma de cerrar y si hay un PR abierto.
3. Escribe qué tiene que conservar el resumen. Lo común a todas las fases: lo que la persona ha dicho o decidido y aún no está en los ficheros del diseño, con sus palabras; las preguntas y propuestas sin respuesta; en qué paso se estaba y qué iba a hacer el agente. El contenido de los ficheros no hace falta: basta con su ruta. Y lo de cada fase:
   - `understand`: lo entendido que aún no está en el brief, las preguntas y respuestas, qué se decidió con cada issue relacionado y lo que dijo el explorer; con un brief de `/atlas:debug`, además, cómo se reproduce, el tipo de fallo, las hipótesis descartadas, la causa con su prueba y lo que hay en `.atlas/tmp/`;
   - `design`: lo discutido de la parte en curso que aún no está escrito, los caminos presentados y el elegido, lo que dijo el explorer y, si se lanzó el checker o la revisión final, sus hallazgos, cuáles ya se le contaron a la persona, qué decidió en cada uno y cuáles quedan;
   - `plan`: fuera de plan mode, las tareas decididas, qué cubre cada una y lo que falta; dentro de plan mode (el plan se vuelve a leer del disco), lo que devolvió el plan-checker y los comentarios de la persona si lo rechazó;
   - `execute`: qué tareas están en marcha, con su subagente y su worktree, cuáles terminaron sin juntar, las preguntas de los implementadores y lo respondido, el escenario en curso y en qué paso va; y que los subagentes siguen trabajando y no hay que relanzarlos;
   - `review`: lo que devolvió el revisor, la decisión de cada hallazgo y su porqué, los arreglos encargados y si se juntaron, y qué se le ha contado ya a la persona;
   - `close`: qué comprobaciones pasaron, cómo acabó poner la rama al día, si la persona dijo que vio funcionar el resultado, el PR y su CI, y si falta la aprobación del push o del merge.
4. Lo deja corto (por debajo de 3.000 caracteres), para que el resumen siga siendo un resumen.

Dentro de un subagente de atlas, si el hook salta allí (sin comprobar), pide conservar su encargo entero y su avance: el implementador, el número de tarea, lo decidido, los tests con sus valores, el paso del TDD, los ficheros tocados y lo que falta; el merger, los conflictos, lo resuelto y sus preguntas; el explorer, los checkers y los revisores, el encargo y lo encontrado con sus pruebas.

Nunca bloquea la compactación, ni siquiera si su script falla: si la bloqueara con el contexto ya lleno, la petición fallaría. Sin un diseño en marcha no escribe nada, y Claude Code compacta como siempre.

**Sin comprobar:** si `PreCompact` salta cuando compacta un subagente y si entonces trae `agent_type`; y cómo junta Claude Code las instrucciones del hook con las que la persona escribe detrás de `/compact`.

## El hook de preparar el worktree

Salta cuando arranca un `atlas:implementer`, que siempre trabaja en su worktree (04). Claude Code espera a que el hook termine antes de que el implementador empiece, así que el hook hace rápido lo imprescindible y deja lo lento en segundo plano:

1. Si el proyecto tiene `parallel` con variables, coge un hueco libre (1, 2 o 3) con un bloqueo en la carpeta común de git (`$(git rev-parse --git-common-dir)/atlas/slots/`), que comparten todos los worktrees y nunca se versiona: en un worktree, `.git` es un fichero y no esa carpeta. El bloqueo se crea de forma atómica (`mkdir`, que falla si ya existe), así que dos implementadores que arrancan a la vez no cogen el mismo. Un hueco está libre si no tiene bloqueo o si su worktree ya no existe.
2. **Pone las variables del hueco en los ficheros de entorno del worktree**: las copias de los ficheros ignorados que Claude Code acaba de traer con `.worktreeinclude` (`.env`, `.env.test`…, 00). En cada copia donde aparece una variable de `parallel.env`, cambia su valor por el del hueco (`DATABASE_URL=…/tienda_test_2`). Los ficheros de la carpeta del proyecto no se tocan. Así, todo lo que se ejecuta en el worktree (los tests, una migración, el servidor) usa su hueco, como hace la forma habitual de trabajar con varios worktrees.
3. Lanza en segundo plano `install` (si no es `null`) y `setup`, y termina. El implementador empieza enseguida a leer y escribir mientras se instala; `atlas-test` espera a que acabe.
4. Deja una marca para no repetir nada si el implementador se retoma (`SubagentStart` también salta al retomar un subagente). La marca va en la carpeta de git propia del worktree (`$(git rev-parse --git-dir)`), no entre sus ficheros: así no aparece en `git status`, no impide quitar el worktree y desaparece con él.

**Si no queda ningún hueco libre** (no debería pasar, porque como mucho hay 3 tareas a la vez y el principal quita los worktrees que deja, 04), no cambia ninguna variable y deja apuntado que la preparación falló por eso. `atlas-test` falla entonces con ese motivo, en lugar de usar sin avisar los recursos del proyecto.

Si algo más falla, no bloquea: el implementador se encontrará un fallo de entorno, y el protocolo de depuración lo trata (09).

## Criterios

- c1. Dado un repo sin ningún `.atlas/<tema>/BRIEF.md` versionado, cuando el agente hace commit, edita un fichero, aprueba un plan o abre una sesión, entonces los hooks de atlas no hacen nada.
  No debe: bloquear commits ni copiar planes fuera de atlas, aunque quede una carpeta `.atlas/` con restos en el disco o falte `jq` (el de aprobación puede preguntar en un proyecto con atlas sin `jq`).
- c2. (quitado 2026-12-02: mezclaba dos casos; se parte en c29 y c30.)
- c3. Dado un push de la rama `atlas/<tema>` o el merge de una tarea en ella, cuando el agente lo ejecuta, entonces el hook de aprobación no pregunta.
  No debe: parar la ejecución pidiendo permiso para lo que no va a la rama principal.
- c4. Dado un commit cuyos cambios están todos en `.atlas/` o en `skip`, cuando el agente ejecuta `git commit`, entonces el hook deja pasar sin ejecutar nada.
  No debe: pasar los tests por un cambio en el diseño.
- c5. Dado un commit con algún cambio fuera de `.atlas/` y de `skip`, cuando el agente ejecuta `git commit`, entonces el hook pasa `atlas-test` sobre todo el proyecto, y bloquea si falla, con la salida del error.
  No debe: comprobar solo los ficheros del commit.
- c6. Dado un repo con un diseño en marcha, un cambio de código y sin `atlas.json` o sin la clave `test`, cuando el agente ejecuta `git commit`, entonces el hook bloquea y explica qué falta.
  No debe: dejar pasar en silencio.
- c7. Dado `"test": null`, cuando el hook comprueba, entonces no pasa tests, pero sí `check` si existe.
  No debe: bloquear por no tener tests.
- c8. (quitado 2026-12-02: que la acción se bloquee lo hace Claude Code y solo se ve en una sesión real; lo que un test comprueba es la declaración, c31.)
- c9. Dados unos `check` y `test` que tardan más de 9 minutos, cuando `atlas-test` los ejecuta, entonces los corta y falla con el motivo.
  No debe: llegar al límite de Claude Code.
- c10. Dado un `git commit` dentro de una orden compuesta, o ejecutado desde una subcarpeta o un worktree, cuando el agente lo lanza, entonces el hook salta y comprueba el repo de esa carpeta.
  No debe: buscar `atlas.json` solo en la carpeta de la terminal.
- c11. (quitado 2026-12-02: ya no hay `.env.atlas`; lo sustituye c19.)
- c12. Dado un proyecto que separa recursos por hueco y dos implementadores que arrancan a la vez, cuando el hook los prepara, entonces cada uno recibe un hueco distinto, con el bloqueo en la carpeta común de git.
  No debe: dar el mismo hueco a dos worktrees vivos.
- c13. Dada una sesión que se abre, se retoma o se compacta con un diseño en marcha, cuando salta el hook de fase, entonces le dice al principal la fase, el tema y qué leer.
  No debe: hacerlo fuera de un diseño en marcha.
- c14. Dado que se edita un fichero fuera de `.atlas/` y de `skip`, y hay `format`, cuando termina la edición, entonces el hook lo formatea.
  No debe: bloquear la edición si el formateador falla.

- c15. Dado un commit escrito de cualquier forma (`git -C carpeta commit`, `git -c clave=valor commit`, dentro de una orden compuesta), cuando el agente lo ejecuta, entonces el hook lo reconoce y comprueba.
  No debe: dejar entrar un commit sin tests porque su forma no empieza por `git commit`.
- c16. (quitado 2026-12-03: chocaba con "ante la duda, pasa los tests"; pasa a c50.)
- c17. (quitado 2026-12-03: mezclaba casos y prohibía una lista de caracteres; pasa a c36 y c37.)
- c18. Dado un worktree cuya instalación sigue en marcha, cuando alguien pasa `atlas-test`, entonces espera a que termine; si falló, falla diciendo por qué.
  No debe: pasar los tests sin las dependencias instaladas.
- c19. Dado un proyecto con `parallel.env` y un worktree de implementador con copias de `.env` y `.env.test` donde aparece `DATABASE_URL`, cuando el hook de preparar el worktree le da el hueco 2, entonces en las dos copias `DATABASE_URL` pasa a valer el del hueco 2, y una orden cualquiera ejecutada en el worktree (no solo `atlas-test`) lee ese valor.
  No debe: tocar los ficheros de entorno de la carpeta del proyecto ni los de otro worktree.
- c20. Dado que los tres huecos están ocupados por worktrees vivos, cuando arranca otro implementador, entonces el hook deja apuntado que no hay hueco y `atlas-test` en ese worktree falla diciendo que no hay hueco libre.
  No debe: dejar que los tests usen sin avisar los recursos del proyecto o de otro hueco.
- c21. Dado un implementador que se retoma en el mismo worktree, cuando vuelve a saltar `SubagentStart`, entonces el hook no coge otro hueco ni vuelve a instalar; la marca está en la carpeta de git del worktree.
  No debe: dejar entre los ficheros del worktree nada que salga en `git status` o impida quitarlo.
- c22. Dada una sesión que se abre con un diseño en marcha y sin `jq` o sin la sesión de `gh`, cuando salta el hook de fase, entonces avisa de lo que falta y de cómo arreglarlo.
  No debe: callarse que falta.
- c23. Dado `atlas-test export`, cuando se ejecuta, entonces pasa `check` y pasa `test` con `export` detrás.
  No debe: pasar la suite entera sin el argumento.
- c24. (quitado 2026-12-03: mezclaba dos casos; se parte en c48 y c49.)
- c25. Dado `format` en `atlas.json`, cuando se edita un fichero de `.atlas/` o de una ruta de `skip`, entonces el hook de formato no lo toca.
  No debe: reformatear el diseño.
- c26. Dada la lectura de un fichero cuya ruta, con los `..` resueltos, está dentro de la carpeta del plugin, en el modo que pregunta, cuando el agente la pide, entonces el hook de usar el plugin la aprueba.
  No debe: aprobarla en modo automático.
- c27. Dado un subagente que no es `atlas:implementer`, o que no está en un worktree, cuando salta `SubagentStart`, entonces el hook de preparar el worktree no hace nada.
  No debe: coger un hueco ni cambiar ficheros de entorno.
- c28. Dado un `git commit` dentro de `bash -c "…"`, `sh -c "…"` o `eval …`, cuando el agente lo ejecuta, entonces el hook de antes del commit lo reconoce; dentro de un script del proyecto no mira.
  No debe: pasar la suite por un script del proyecto que no es un commit.
- c29. Dado un `git push` o un `git merge` hacia la rama principal que trae `.atlas/`, incluso dentro de una orden compuesta, cuando el agente lo ejecuta, entonces el hook de aprobación pregunta.
  No debe: dejar pasar sin preguntar el merge o el push final de 06.
- c30. Dado un proyecto con atlas y un push o un merge cuyo destino el hook no puede saber (una orden que cambia de rama antes, o sin `jq`), cuando el agente lo ejecuta, entonces el hook de aprobación pregunta.
  No debe: dejarlo pasar por no saber adónde va.
- c31. Dado `hooks/hooks.json`, cuando se lee, entonces el hook de antes del commit y el de aprobación llevan `"onFailure": "block"`, y el de antes del commit, `timeout: 600`.
  No debe: faltar en ninguno de los dos.
- c32. Dado un worktree cuya instalación sigue en marcha y un `format` en `atlas.json`, cuando se edita un fichero, entonces el hook de formato espera a que termine la instalación y después lo formatea.
  No debe: dejar el fichero sin formatear porque el formateador aún no está instalado.
- c33. Dada una orden que el hook no sabe leer con seguridad y cuyo texto lleva `git` y `commit` (`(git commit -m x)`, `sleep 1 & git commit -m x`, `if [ -f a ]; then git commit -m x; fi`), cuando el agente la ejecuta, entonces el hook de antes del commit pasa los tests.
  No debe: dejar entrar un commit sin tests porque no ha sabido leer la orden.
- c34. Dado un `git commit` con un prefijo que solo envuelve la orden (`env`, `command`, `time`, `nohup`) o hecho con un alias de git que lleva a `commit` (`git ci`), cuando el agente lo ejecuta, entonces el hook de antes del commit lo reconoce y pasa los tests.
  No debe: tratarlo como una orden que no es un commit.
- c35. Dada una orden con `&` entre dos órdenes (`npm run build & git commit -m x`), cuando el agente la ejecuta, entonces el hook de antes del commit la parte y reconoce el commit.
  No debe: tomar `&` como parte de una orden.
- c36. Dada una orden que es únicamente un script del plugin con argumentos de letras, números, rutas, `-`, `=`, `.`, `/`, `:` y comillas simples, en el modo que pregunta, cuando el agente la ejecuta, entonces el hook de usar el plugin la aprueba.
  No debe: aprobarla en modo automático.
- c37. Dada una orden que empieza por un script del plugin pero lleva cualquier otra cosa (`atlas-test & rm -rf build`, un salto de línea, `;`, `|`, `$`, comillas invertidas o dobles, una redirección), cuando el agente la ejecuta, entonces el hook de usar el plugin no dice nada y Claude Code le pregunta a la persona.
  No debe: aprobar una orden que no encaja entera en la forma permitida.
- c38. Dado un repo sin un diseño en marcha, cuando salta `PreCompact`, entonces el hook de compactar no escribe nada.
  No debe: bloquear la compactación.
- c39. Dado un diseño en marcha en cualquier fase, cuando salta `PreCompact`, entonces el hook escribe el tema, la fase, la rama y la carpeta del diseño, lo común a todas las fases y lo de la fase que dice `_work.yaml`, en menos de 3.000 caracteres.
  No debe: escribir lo de otra fase.
- c40. Dado un `/compact` con instrucciones de la persona, cuando salta `PreCompact`, entonces el hook las escribe primero, literalmente.
  No debe: omitirlas ni cambiarlas.
- c41. Dado un diseño en `phase: execute` con dos tareas hechas, un worktree vivo y algo en `run`, cuando salta `PreCompact`, entonces el hook escribe esas dos tareas, ese worktree con su rama y lo de `run`.
  No debe: inventar tareas en marcha que no tienen worktree.
- c42. Dado que el script del hook de compactar falla, cuando salta, entonces la compactación sigue.
  No debe: bloquearla.
- c43. Dada una sesión que se limpia con `/clear` con un diseño en marcha, cuando salta `SessionStart` con `source: clear`, entonces el hook de fase le dice al principal la fase, el tema y qué leer.
  No debe: callarse porque no es una compactación.
- c44. Dado un hueco con bloqueo cuyo worktree ya no existe, cuando arranca otro implementador y los demás huecos están ocupados, entonces el hook de preparar el worktree le da ese hueco.
  No debe: dar el hueco por ocupado para siempre.
- c45. Dado un `install` que no es `null`, con cualquier valor de `parallel` (`false`, `true` o variables), cuando arranca un implementador en su worktree, entonces el hook de preparar el worktree lanza `install`, y `setup` si existe, en segundo plano, y termina sin esperarlos.
  No debe: dejar un worktree sin dependencias porque el proyecto no separa recursos.
- c46. Dado `hooks/hooks.json`, cuando se lee, entonces cada hook del catálogo está declarado con su evento y su filtro (fase en `SessionStart`, compactar en `PreCompact`, preparar el worktree en `SubagentStart` con `^atlas:implementer$`, formato en `PostToolUse` sobre Edit y Write…), y el de antes del commit, sobre Bash sin filtro `if`.
  No debe: faltar ningún hook ni llevar el de antes del commit un `if`.
- c47. Dado un push o un merge a la rama principal que no trae nada de `.atlas/` en un proyecto con atlas, o cualquier push o merge en un proyecto sin `.claude/atlas.json`, cuando el agente lo ejecuta (con `jq`), entonces el hook de aprobación no pregunta.
  No debe: preguntar en todo push a `main`.
- c48. Dado un repo con un diseño en marcha y sin `jq`, cuando el hook de antes del commit recibe una orden cuyo texto en bruto contiene `commit`, entonces bloquea diciendo que falta `jq` y cómo instalarlo.
  No debe: dejar pasar un commit sin tests porque falta `jq`.
- c49. Dado un repo con un diseño en marcha y sin `jq`, cuando el hook de antes del commit recibe una orden cuyo texto en bruto no contiene `commit`, entonces no hace nada.
  No debe: bloquear una orden que no nombra `commit`.
- c50. Dada una orden que no es un commit y cuyo texto no lleva a la vez `git` y `commit`, aunque lleve `$(…)` o comillas invertidas, cuando el agente la ejecuta, entonces el hook de antes del commit no pasa los tests.
  No debe: bloquear una orden que no tiene nada que ver con un commit.

## Instrucciones

- i1. `agents/implementer.md`, `agents/merger.md`, `protocols/execute.md` y las skills que pasan `atlas-test`, directamente o con `design.sh new` (`skills/init/SKILL.md`, `skills/understand/SKILL.md`, `skills/debug/SKILL.md`, `skills/review/SKILL.md`, `skills/close/SKILL.md`): si `atlas-test` pasa a segundo plano, el agente lo espera con Monitor y lee la salida antes de seguir o de dar su vuelta. No la vuelve a lanzar mientras sigue en marcha.

## Decisiones

**Hooks en general**

- 2026-12-01: todo lo que no admite excepciones y que otras partes llamaban "regla de permisos" es un hook. Porque un plugin no puede traer reglas de permisos, solo hooks; y un hook ve la orden entera, también dentro de órdenes compuestas.
- 2026-12-02: solo dos hooks bloquean o preguntan: el de antes del commit y el de aprobación. Los dos se declaran con `"onFailure": "block"` (desde la 2.1.295). Los demás preparan, informan o arreglan sin parar el trabajo. Porque según la documentación de hooks, un hook que falla o no arranca deja pasar la acción, y ese campo hace que la bloquee; y el tope de pocos hooks, solo para reglas sin excepciones, cuenta los que paran el trabajo: los demás no lo paran. Se descartó un tercero que comprobaba el plan, porque la búsqueda por texto daba falsos aciertos y la persona prefirió un agente (03).
- 2026-12-02: cada hook mira primero si le toca actuar, y si no, termina sin hacer nada: los de trabajo, si hay un diseño en marcha; el de aprobación, si el proyecto usa atlas y lo que va a la rama principal trae atlas; el de usar el plugin, en cualquier repo. Lo mira en el repo donde se ejecuta la orden: el `cwd` de su entrada, que sigue a los `cd` del agente, o el de un `git -C carpeta`. Porque los hooks de un plugin saltan en todas las sesiones (08), la persona quiere que atlas solo actúe en atlas, `/atlas:init` y `design.sh` se usan antes de que exista un diseño, y un `cd` a otro repo se tiene que tratar igual que un `-C`.
- 2026-12-02: "hay un diseño en marcha" se decide por lo versionado: `git ls-files`, buscado desde la raíz del repo, encuentra algún `.atlas/<tema>/BRIEF.md`. Porque git deja en el disco los ficheros ignorados al cambiar de rama, y una carpeta con restos en `main` activaba los hooks para siempre (comprobado con git el 2026-12-02). Se descartó mirar si existe la carpeta en el disco, y mirar el nombre de la rama, porque el worktree de una tarea está en una rama `worktree-agent-…`.
- 2026-12-02: sin `jq`, cada hook decide si le toca mirando con git el repo de la carpeta donde arranca, y busca las palabras en el texto en bruto de su entrada: el de antes del commit bloquea si contiene `commit`, el de aprobación pregunta si contiene `push` o `merge`, y los demás no hacen nada (el de fase avisa de que falta). Fuera de atlas, ninguno hace nada. Porque sin `jq` no se puede leer la orden; con `onFailure: "block"`, un script que fallara antes de saber si le toca bloquearía commits y pushes en cualquier proyecto; un hook que no bloquea no puede empezar a bloquear por falta de `jq`; y frenar todas las órdenes habría bloqueado un `ls`. Coste aceptado: sin `jq` se frena de más (un `git log --grep commit`, cada push de la rama), y es mejor eso que dejar pasar un commit sin tests o un push a la rama principal sin preguntar. Init exige `jq` (00) y el hook de fase avisa. Los criterios de esta parte dan `jq` por instalado, salvo c1, c22, c30, c48 y c49, que prueban justo lo que pasa sin él.
- 2026-12-02: un hook de atlas solo da "permitir" en el modo que pregunta; en modo automático no dice nada. "Preguntar" y "bloquear" valen en cualquier modo. Porque un "permitir" de un hook aprueba la orden entera y se salta el clasificador del modo automático; y "preguntar" es una aprobación que quiere la persona, que el clasificador podría dejar pasar. La idea de apoyarse en el modo automático la propuso la persona.

**El hook de antes del commit**

- 2026-12-02: antes de cada commit se pasan `check` y `test` sobre todo el proyecto, con la suite entera; no después de cada edición. Porque a mitad de una tarea el código está a medias y los tests fallan por eso, y al cerrar llega tarde (06); y renombrar una función en un fichero rompe otro que la llama aunque ese otro no se haya tocado y ningún test lo ejecute (el bug de la función renombrada): solo lo ve un `check` de todo el proyecto, no el lint por fichero al editar. Coste aceptado: tiempo, sobre todo con tareas en paralelo y una suite lenta. Pasar en el commit solo `check` y los tests de la tarea, y la suite entera al juntar, va al backlog, igual que los tests por zona (dos lenguajes) o por fichero (`vitest related`): hoy ningún proyecto lo necesita.
- 2026-12-01: el hook es de Claude Code, no de git. Porque solo tiene que vigilar al agente, y un plugin no debe meterse en `.git/hooks` de la persona.
- 2026-12-03: se declara sobre toda orden de Bash, y su script decide si hay un `git commit`: parte la orden por `;`, `&&`, `||`, `|` y saltos de línea, se salta las variables y las opciones generales de git (`-C`, `-c`…), y mira dentro de `bash -c`, `sh -c` y `eval`, pero no dentro de los scripts del proyecto. Porque, probado en Claude Code 2.1.330 con once órdenes, el filtro `if: Bash(git commit*)` dejó pasar `git -C sub commit` y `git -c … commit` sin saltar, y saltó con tres órdenes que no eran commits (con `$(…)` o comillas invertidas); la documentación dice que es aproximado. Y mirar dentro de los scripts del proyecto habría disparado la suite entera en mitad del TDD. Se descartó el filtro `if`. Y ante la duda, pasa los tests: si la orden lleva algo que no sabe leer con seguridad y en su texto aparecen `git` y `commit`, la trata como un commit; además entiende `&`, los prefijos que envuelven una orden y los alias de git. Porque cada revisión encontraba una forma nueva de escribir un commit que la lista no preveía (subshells, `&`, `if … then`, `time`, alias), y lo que faltaba entraba sin tests; con la duda del lado seguro, lo imprevisto solo cuesta unos tests de más. Lo aprobó la persona.
- 2026-12-02: el script busca la raíz del repo con `git rev-parse --show-toplevel` desde el `cwd` que recibe, o desde el `-C`. Porque, probado en Claude Code 2.1.330, el `cwd` es la carpeta de la terminal en ese momento (puede ser una subcarpeta) y, cuando hace commit un subagente en un worktree, es la carpeta del worktree.
- 2026-12-01: el hook decide si comprueba mirando `git status`, no los ficheros del commit. Porque los tests se ejecutan sobre el disco; así funciona aunque el `git add` vaya en la misma orden, y en el peor caso comprueba de más, nunca de menos. Se descartó una regla para el implementador y un hook que hiciera `git add` al editar, que no vería los ficheros cambiados por Bash y se llevaría los ficheros sueltos.
- 2026-12-01: los cambios en `.atlas/**` nunca pasan comprobación, y cada proyecto añade sus rutas en `skip`. Se pregunta "cuándo se puede saltar" y no "qué tests pasar", y si hay dudas se pasa todo. Porque elegir tests por extensión no ve los ficheros rotos que no se han tocado.
- 2026-12-01: `"test": null` para proyectos sin tests; si falta la clave, se bloquea. Porque así nunca se salta la comprobación en silencio.
- 2026-12-02: el hook se declara con `timeout: 600`, y `atlas-test` pone su propio límite de 540 s, por debajo, y falla él si se pasa. Porque los tests de un proyecto grande tardan más que el tiempo por defecto, y, probado en Claude Code 2.1.330, cuando Claude Code corta un hook por tiempo la orden se ejecuta igual; un límite largo sí se respeta (un hook de 70 s con `timeout: 600` terminó entero).

**El hook de aprobación**

- 2026-12-02: pregunta solo en el `git push` y el `git merge` hacia la rama principal (`base`) que traen atlas: un merge en `base` de una rama con `.atlas/` (`git ls-tree`), o un push a `base` de commits que tocan `.atlas/` (`git log --full-history`). Si la orden no dice el destino del push, se le pregunta a git; si no puede saberlo (una orden que cambia de rama antes del push o del merge), en un proyecto con atlas pregunta. Porque son el push y el merge finales de 06, difíciles de deshacer; las ramas de los worktrees y la propia `atlas/<tema>` llevan `.atlas/`, y la ejecución se pararía en cada junta y en cada push de la rama; y en `main` no hay diseño versionado, así que la reserva tiene que mirar si el proyecto usa atlas. Probado el 2026-12-02 en un repo de prueba: `git ls-tree` ve `.atlas/` en la rama a fusionar, y tras un merge que lo deja fuera solo `git log --full-history` ve los commits del diseño. Se descartó preguntar en todo merge estando en `main` y en todo push, y se quitó `gh pr merge`, que atlas no usa.

**`.claude/atlas.json`**

- 2026-12-02: los comandos de cada proyecto y su forma de trabajar van en `.claude/atlas.json`, versionado, y lo escribe `/atlas:init` (00). Porque un hook es un script y necesita la orden exacta, así todos (hooks y agentes) usan la misma, y la configuración del proyecto se prepara una vez y en un sitio. Se descartó que lo propusieran `/atlas:plan` la primera vez o `/atlas:close` la forma de cerrar.
- 2026-12-01: no se usan opciones del plugin (`userConfig`) hasta que algo las necesite; la forma de cerrar es del proyecto y va en `atlas.json`. Porque las opciones del plugin son de la persona para todos sus proyectos, y hoy todo lo configurable depende de cada proyecto; el único candidato, el tope de tareas en paralelo, va escrito en las instrucciones de ejecución (04).

**`atlas-test`**

- 2026-12-02: los tests se pasan siempre con `atlas-test`, que pasa `check` y `test` de `atlas.json`, acepta lo que se escriba detrás y se lo pasa a `test`, y espera a que termine la preparación del worktree. No carga variables: en el worktree de una tarea, las del hueco ya están en sus ficheros de entorno. Si el hook no pudo darle un hueco, falla con ese motivo. Porque así los tests se pasan siempre igual, el implementador puede ejecutar solo los de su tarea durante el TDD, y sin hueco los tests usarían en silencio los recursos del proyecto. Se descartó que cargara un `.env.atlas`.
- 2026-12-02: una orden de Bash que pasa de 2 minutos no se corta: Claude Code la pasa a segundo plano y avisa al terminar, y el agente espera el aviso sin relanzarla. Según la documentación de la herramienta Bash. Porque relanzarla pisaría los mismos recursos.

**Los demás hooks**

- 2026-12-02: el hook de preparar el worktree, al arrancar un `atlas:implementer` en su worktree, coge un hueco libre con un bloqueo atómico en la carpeta común de git, cambia las variables del hueco en las copias de los ficheros de entorno del worktree, lanza `install` y `setup` en segundo plano y deja una marca en la carpeta de git propia del worktree para no repetir nada al retomarlo. Porque el implementador no tiene que acordarse de instalar; poner el hueco en los ficheros de entorno es la forma habitual de trabajar con varios worktrees, y así todo lo que se ejecuta allí usa su hueco (lo decidió la persona); en un worktree `.git` es un fichero; dos arranques a la vez podían coger el mismo hueco; una marca entre los ficheros del worktree impedía quitarlo; y `SubagentStart` también salta al retomar un subagente. Lo lento va en segundo plano porque el implementador puede empezar a leer y escribir mientras se instala, y así trabajar siempre en worktree (04) apenas cuesta tiempo. Probado en Claude Code 2.1.330: el hook lanzó un trabajo de 20 s con `setsid nohup … &` y terminó al momento, el subagente empezó un segundo después y el trabajo terminó solo. Se descartó un `.env.atlas` que solo leía `atlas-test`.
- 2026-12-03: el hook de usar el plugin aprueba, solo en el modo que pregunta, leer un fichero cuya ruta, con los `..` resueltos, está dentro del plugin, y una orden que es únicamente un script del plugin, sin nada pegado. Porque el permiso de `allowed-tools` de una skill solo dura el turno en que se lanza, y `design.sh`, `atlas-test` o el protocolo de depuración pedirían permiso casi siempre; y un "permitir" vale para la orden entera, así que `atlas-test && rm -rf …` habría pasado sin preguntar. La aprobación de la lectura se probó en Claude Code 2.1.330; la de los scripts, no. Ante la duda, no aprueba: solo aprueba la orden que encaja entera en una forma muy simple (el script y argumentos de caracteres permitidos), y con cualquier otra cosa deja que Claude Code pregunte. Se descartó prohibir una lista de caracteres peligrosos, porque nunca estaba completa (le faltaban `&` solo y el salto de línea) y lo que faltaba se aprobaba sin preguntar. Lo aprobó la persona.
- 2026-12-03: el hook de formato no actúa en `.atlas/` ni en `skip`, y en un worktree espera a que termine la instalación. Porque en un worktree recién creado el formateador aún no está instalado y los primeros ficheros quedarían sin formatear, cosa que `check` bloquearía después (00); y porque salta justo después de cada edición y reformatearía el diseño, y los diffs del diseño se volverían difíciles de revisar.
- 2026-12-03: el hook de fase (`SessionStart`) le recuerda al principal la fase, el tema y qué leer al abrir o retomar una sesión, al compactar y tras `/clear` (que borra la conversación sin resumen), y comprueba que están `jq` y la sesión de `gh`. Porque lo que se perdía al compactar o al cambiar de sesión eran las instrucciones de la fase, y en otro ordenador nadie ha pasado por `/atlas:init`. Se descartó un hook de registro (`_run.yaml`), porque el estado de la ejecución sale de los commits y de `_work.yaml` (04).

**Criterios**

- 2026-12-02: los criterios de esta parte siguen siendo criterios, porque los hooks y `atlas-test` son código y se prueban con tests (02). De lo que solo se ve en una sesión real (que Claude Code bloquee cuando un hook falla), se prueba la declaración en `hooks.json`. Esperar a `atlas-test` en segundo plano es una instrucción para quien lo lanza.
- 2026-12-03: un hook de compactar (`PreCompact`) le dice a Claude Code qué tiene que conservar el resumen, con los datos del disco y una parte común y otra de cada fase; repite primero las instrucciones de la persona, nunca bloquea y no actúa sin un diseño en marcha. Porque compactar pasa a menudo (también sola, en reposo, en la app de escritorio) y el agente no puede elegir cuándo; lo que se pierde es lo que aún no está escrito (lo que la persona acaba de decidir, los hallazgos que faltan por contar, las tareas en marcha); y bloquearla con el contexto lleno haría fallar la petición. Probado en Claude Code 2.1.330 con `claude -p`: tras `/compact`, el resumen conservó al pie de la letra lo que pedía el hook. Lo pidió la persona, que quería un resumen distinto en cada fase y todas las situaciones analizadas.
- 2026-12-03: se añaden criterios para lo que el código de los hooks tiene que hacer y ningún test comprobaba: reutilizar un hueco cuyo worktree ya no existe, instalar en todo worktree, declarar cada hook con su evento en `hooks.json` y no preguntar en un push sin atlas. Porque cada criterio se convierte en un test, y sin ellos un descuido al programar el hook (por ejemplo, mirar solo si el hueco tiene bloqueo) pasaría todos los tests y solo se vería usando atlas de verdad.
