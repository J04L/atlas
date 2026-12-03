---
depends_on: [01-understand, 04-execute, 07-guardrails, 08-packaging]
---
# 09 · debugging

Qué hace atlas cuando algo falla. Hay dos piezas, con el mismo método de fondo:
- **El protocolo del implementador** (`protocols/debugging.md`, un fichero del plugin): lo lee `atlas:implementer` cuando algo le falla dentro de su tarea sin esperarlo. Va desde entender el fallo hasta arreglarlo.
- **`/atlas:debug`**: un comando que lanza la persona cuando trae un error que ha visto y los tests no cazan: un bug silencioso. Ocupa el lugar de `/atlas:understand` como primera fase: entiende el error, encuentra la causa y deja un `BRIEF.md`. No arregla nada: después vienen `/atlas:design`, `/atlas:plan` y el resto.

## Qué tipo de fallo es

Va antes de tocar código, en las dos piezas: comprobar que el código es el culpable. En el implementador es lo primero; en `/atlas:debug`, justo después de reproducir el fallo.

| Tipo | Cómo se reconoce | Qué se hace |
|---|---|---|
| Bug del código | falla siempre, también con el test solo, y el error apunta a código | el método de abajo |
| Entorno | el error nombra algo que falta o no responde: un módulo (`Cannot find module`), un puerto, la base de datos (`ECONNREFUSED`) | arreglar el entorno (instalar, arrancar) sin tocar el código; si no se puede, decirlo |
| Recurso compartido | solo falla con otra tarea en paralelo, o el error nombra un recurso que otra tarea usa | no debería pasar, porque cada worktree tiene su hueco cuando el proyecto separa recursos, y si hay recursos compartidos que no se pueden separar, no hay paralelo (00, 04); si pasa, la separación de recursos de `atlas.json` está mal: el implementador vuelve con "pregunta" y no toca el código |
| Test inestable | unas veces pasa y otras no al repetirlo | buscar la causa, casi siempre una espera por tiempo en vez de por condición; nunca desactivar el test sin el sí de la persona |

Ejemplo de entorno: el implementador ejecuta los tests en su worktree y sale `Cannot find module 'csv-stringify'`. La instalación en segundo plano de su worktree falló o se quedó a medias. Lo que se hace es instalarlas, no quitar el import ni escribir el CSV a mano. Otro: en un worktree, Node busca las librerías también en las carpetas de arriba, así que si al worktree le falta una, puede usar la de la carpeta del proyecto, en otra versión; los tests pasan en el worktree y fallan al juntar.

## El método

Tomado de `systematic-debugging` de Superpowers, sin su tono (las mayúsculas, la "Iron Law", las tablas de excusas):
1. **Leer el error entero y reproducirlo**, a ser posible con un test, porque ese test es luego la prueba de que el arreglo funciona. Si no se puede reproducir, no se adivina: se reúnen datos o se pregunta.
2. **Buscar el origen**: mirar los cambios recientes, seguir el dato malo hacia atrás hasta donde nace, y comparar con código parecido que funciona.
3. **Una hipótesis escrita y un solo cambio para probarla.** Si falla, otra hipótesis, sin amontonar arreglos.
4. **Test que falla, un solo arreglo y verificar** con la suite.

El detalle (cómo seguir un dato hacia atrás, cómo cambiar esperas por tiempo por esperas por condición, cómo encontrar qué test ensucia a otro) va en ficheros de referencia junto al protocolo (`protocols/debugging/`), que se leen solo si hacen falta. El protocolo los nombra por su ruta relativa a su propia carpeta (`debugging/…`), porque en un fichero que se lee con Read `${CLAUDE_PLUGIN_ROOT}` no se sustituye. Tratan los mismos temas que los de Superpowers, así que se escriben con palabras propias, a partir de la idea y no del texto.

## El protocolo del implementador

`atlas:implementer` lo lee cuando algo falla sin que lo esperara:
- el test sigue fallando después de implementar;
- un test que antes pasaba se rompe;
- el hook de antes del commit lo bloquea;
- aparece un error que no entiende.

El test que se escribe primero y falla, como pide el TDD, no cuenta: ese fallo es el esperado.

Su definición le dice: "si algo falla sin que lo esperes, lee `${CLAUDE_PLUGIN_ROOT}/protocols/debugging.md` y síguelo antes de arreglar nada". El protocolo no se precarga: solo ocupa contexto cuando hace falta. Un hook del plugin aprueba la lectura de sus propios ficheros en los modos que preguntan (07), así que leerlo no pide permiso; en modo automático lo decide el clasificador de Claude Code.

Sigue el tipo de fallo y el método. No puede usar `atlas:explorer`, porque no lanza subagentes (04): investiga él mismo. Los fallos de su propio código los arregla solo. **Para y consulta al principal** (vuelve con "pregunta", 04) cuando:
- **el arreglo cambiaría algo que el encargo no pedía**, en particular algo que el encargo dice que está decidido en el diseño;
- **la causa está fuera de los ficheros de su tarea**;
- **lleva tres hipótesis fallidas sin entender la causa**.

En la pregunta cuenta la causa (con la prueba, fichero:línea), lo que ha descartado y su propuesta de arreglo. El principal, que conoce el diseño, decide si es el escenario 1, 2 o 3 (04) y le responde.

## `/atlas:debug`

La persona lo lanza con el error: "la exportación da un 500 cuando el cliente no tiene pedidos". Con atlas, la rama principal está siempre en verde (`design.sh new` no crea una rama en rojo y cada commit pasa la suite), así que lo normal es un bug silencioso: algo que funciona mal y ningún test lo caza. Si un error le llega a la persona, el flujo no lo cazó a tiempo, así que se trata como trabajo que merece diseño, no como un parche.

1. Si el proyecto no tiene `.claude/atlas.json`, le dice que lance `/atlas:init` (00) y para.
2. Lista los issues abiertos con la etiqueta `atlas` (02) y, si alguno es este error, lo dice; entra en el brief con su número, como en 01.
3. **Pasa `atlas-test` en la rama principal.** Si está en verde, sigue. Si está en rojo, solo puede ser porque alguien hizo commits fuera de atlas o porque algo del entorno ha cambiado, y ese rojo es otro problema que va antes: se lo dice a la persona. Si es del entorno, le dice cómo arreglarlo. Si es del código, le propone que ese rojo sea el error de este `/atlas:debug`, en lugar del que traía; si no quiere, para, porque con la rama principal en rojo ninguna feature puede hacer commits.
4. **Lo reproduce**, con el paso 1 del método. Si no puede, se lo dice a la persona y le pide los pasos, el error completo o los datos. No adivina.
5. **Qué tipo de fallo es**, ya reproducido. Si es solo del entorno (un servicio parado, una variable sin poner), se lo dice a la persona con cómo arreglarlo y termina, sin rama ni brief. Si no, **busca la causa** con el paso 2 del método. Puede usar `atlas:explorer` para localizar el código, y para saber por qué el código es como es: las decisiones de cada feature están en la descripción de su merge en `main` (06). Hace pruebas temporales (abajo).
6. Pregunta a la persona lo que haga falta para entender qué debería pasar, de una en una, como en 01.
7. Crea la rama y la carpeta con `design.sh new` (con `--allow-red` solo si el error es el rojo de la suite, paso 3), apunta `phase: understand` en `_work.yaml` y escribe `BRIEF.md` con las secciones de siempre (02) y dos más (ejemplo abajo). Si resulta que no es un fallo sino un cambio de comportamiento que se quiere, el brief lo dice así.
8. Le pide a la persona que lo lea. Cuando dice "sí, es eso", hace commit del brief y de `_work.yaml`, sube la rama y dice que el siguiente paso es `/atlas:design`, igual que 01.

No arregla nada ni escribe el test: eso lo hará un implementador, desde el plan.

```markdown
## Cómo se reproduce
1. Cliente sin pedidos (en el seed, el cliente 7).
2. GET /api/export?cliente=7
3. Responde 500; el log dice "TypeError: cannot read 'map' of undefined"
   (src/routes/export.ts:31).

## Causa
`getOrders()` devuelve `undefined` en lugar de una lista vacía cuando el
cliente no tiene pedidos (src/db/orders.ts:18), y export.ts hace `.map`
sobre el resultado. Comprobado con un script temporal que llama a
`getOrders(7)`.
```

Si no encuentra la causa, la sección lo dice y explica lo que se sabe y lo que se ha descartado.

## Pruebas temporales del principal

El principal no toca el código del proyecto (04), pero puede hacer pruebas: ejecutar órdenes, reproducir errores y escribir scripts temporales. Los escribe en `.atlas/tmp/`: está dentro del proyecto, así que encuentran sus dependencias y su configuración, pero git nunca lo versiona (init la ignora, 00), y Claude Code no la protege como protege `.git/`. Los borra al terminar, y `/atlas:close` vacía la carpeta por si quedó algo (06). Si la prueba no necesita nada del proyecto, puede ir en una carpeta temporal fuera. Lo que descubre va al brief o al diseño. Vale en todas las fases, no solo aquí.

## Criterios

Depurar lo hacen el implementador y el principal al leer sus textos, así que los antiguos criterios de esta parte son instrucciones (2026-12-02).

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

- i1. `protocols/debugging.md` y `skills/debug/SKILL.md`: antes de tocar código, comprobar si el fallo es del código, del entorno, de un recurso compartido o un test inestable, con la tabla de esta parte. No cambiar código para arreglar un fallo que no es del código.
- i2. `protocols/debugging.md` y `skills/debug/SKILL.md`: un test inestable se investiga hasta encontrar su causa. No se desactiva ni se marca para saltarlo sin el sí de la persona.
- i3. `protocols/debugging.md`: en un fallo de código, una hipótesis escrita y un solo cambio cada vez para probarla. No se amontonan arreglos sin saber cuál funcionó.
- i4. `agents/implementer.md`: si algo falla sin que lo esperara (el test sigue fallando después de implementar, un test que pasaba se rompe, el hook lo bloquea, un error que no entiende), lee `${CLAUDE_PLUGIN_ROOT}/protocols/debugging.md` y lo sigue antes de arreglar nada. El test que escribió primero y falla a propósito no cuenta.
- i5. `protocols/debugging.md`: si el arreglo cambiaría algo que el encargo no pedía, o la causa está fuera de los ficheros de la tarea, el implementador vuelve con "pregunta", la causa con su prueba (fichero:línea), lo descartado y su propuesta. No aplica el arreglo sin la respuesta del principal.
- i6. `protocols/debugging.md`: tras tres hipótesis fallidas sin entender la causa, el implementador para y vuelve con "pregunta", lo que sabe y lo descartado. No sigue probando arreglos a ciegas.
- i7. `skills/debug/SKILL.md`: con el error que trae la persona, lo reproduce, busca la causa y deja un `BRIEF.md` con "Cómo se reproduce" y "Causa". No lo arregla ni escribe el test, ni escribe el brief sin haberlo reproducido o sin decir que no pudo.
- i8. `skills/debug/SKILL.md`: si no puede reproducir el error, se lo dice a la persona y le pide los pasos, el error completo o los datos. No adivina la causa.
- i9. `skills/debug/SKILL.md`: si el fallo es solo del entorno, le dice a la persona cómo arreglarlo y termina. No crea rama ni brief.
- i10. Todas las skills (`skills/*/SKILL.md`) y `protocols/execute.md`: el principal puede hacer pruebas temporales; escribe sus ficheros en `.atlas/tmp/` (o fuera del proyecto si no necesitan nada de él) y los borra al terminar. No escribe ni arregla código del proyecto, que es trabajo de un implementador; sus commits son de la configuración de atlas (init), del diseño, de `run` o de los merges que juntan el trabajo de otros.
- i11. `protocols/debugging.md` y `protocols/debugging/*.md`: escritos con palabras propias a partir de las ideas de `systematic-debugging` de Superpowers, sin copiar su texto más allá de citas de 15 palabras y sin su tono (mayúsculas, "Iron Law", tablas de excusas).
- i13. `skills/debug/SKILL.md`: si el proyecto no tiene `.claude/atlas.json`, manda a `/atlas:init` y para; lista los issues con la etiqueta `atlas` y, si uno es este error, entra en el brief con su número; crea la rama con `design.sh new` y apunta `phase: understand` al crear la carpeta, como 01; con el "sí, es eso" hace commit del brief y de `_work.yaml`, sube la rama y dice que el siguiente paso es `/atlas:design`.
- i14. `skills/debug/SKILL.md`: después de comprobar la configuración y los issues, y antes de reproducir el error, pasa `atlas-test` en la rama principal. Si está en rojo, se lo dice a la persona: si es del entorno, cómo arreglarlo; si es del código, le propone que ese rojo sea el error de este `/atlas:debug`, y solo entonces crea la rama con `--allow-red`; si no quiere, para. No crea la rama con un rojo que no es el error del brief.
- i15. `protocols/debugging.md`: nombra sus ficheros de referencia por su ruta relativa a su propia carpeta, no con `${CLAUDE_PLUGIN_ROOT}`, que en un fichero leído con Read no se sustituye.
- i12. (quitado 2026-12-03: decía que la rama se crea siempre con `--allow-red`; pasa a i13 e i14.)

## Decisiones

- 2026-12-02: la depuración son dos piezas: el protocolo del implementador, un fichero del plugin que lee cuando algo le falla, y el comando `/atlas:debug`, que lanza la persona. Porque cada una hace un trabajo distinto (una arregla dentro de una tarea, la otra entiende un error y lo lleva al diseño), y el principal no sigue un protocolo que arregla código. Se descartó una skill, que se activara sola o que el implementador invocara, y precargarla: Claude Code no permite limitar una skill a un agente, así que estaría también al alcance del principal y en todas las sesiones; y precargarla ocuparía contexto en cada lanzamiento aunque nada fallara. Probado en Claude Code 2.1.330: leer un fichero del plugin pide permiso, y un hook del plugin que aprueba solo sus propios ficheros lo evita en los modos que preguntan (07).
- 2026-12-02: el método es el de `systematic-debugging` de Superpowers, sin su tono, con un paso previo: qué tipo de fallo es. Los ficheros de referencia del protocolo se escriben con palabras propias. Porque el método es el único completo de los tres (ECC busca dejar el build en verde con parches y Anthropic no tiene un protocolo), ninguno separa los fallos que no son del código, que con worktrees y tareas en paralelo pasarán a menudo, y el brief no permite copiar su texto.
- 2026-12-02: el implementador consulta al principal ("pregunta") en tres casos: el arreglo cambiaría algo que el encargo no pedía, la causa está fuera de los ficheros de su tarea, o lleva tres hipótesis fallidas. Es el principal quien decide el escenario (04). Porque el implementador no ve el diseño ni el plan, y el principal sí; y una contradicción con algo decidido se puede comprobar, mientras que contar intentos solo es un refuerzo. Que consulte y sea el principal quien decide lo propuso la persona; se descartó que el implementador escalara él mismo por escenarios. De la regla de Superpowers de cuestionar el diseño a los tres arreglos fallidos queda solo el refuerzo: tres hipótesis fallidas son uno de los casos en que consulta.
- 2026-12-02: un fallo de recurso compartido no debería pasar, porque cada worktree tiene sus propios recursos (04); si pasa, la separación está mal y el implementador consulta. Se descartó resolverlo con "espera".
- 2026-12-02: un test inestable nunca se desactiva sin el sí de la persona. Porque desactivarlo esconde el fallo, que es lo que hace ECC.
- 2026-12-03: `/atlas:debug` es una primera fase, en lugar de `/atlas:understand`, para el error que trae la persona, que con atlas es casi siempre un bug silencioso: algo que funciona mal y ningún test caza, porque la rama principal está siempre en verde. Apunta `phase: understand` al crear la carpeta, como 01, y termina en un `BRIEF.md` con "Cómo se reproduce" y "Causa"; después sigue el flujo normal. Antes de reproducir el error pasa la suite: si está en rojo, ese rojo es otro problema y va primero, y solo si la persona quiere que sea el error de este debug se crea la rama con `--allow-red`. Porque un error que le llega a la persona es algo que el flujo no cazó y merece diseño; con su rama y su carpeta los hooks actúan; un brief de debug dejado a medias tiene que encontrarse igual que uno de 01; y una feature que empieza con un rojo que no es el suyo no puede hacer ningún commit de código (el hook pasa la suite entera), mientras que un rojo en la rama principal solo sale de commits hechos fuera de atlas o de un cambio en el entorno. Se descartó crear la rama siempre con `--allow-red`. Lo propuso la persona, y también que el foco sean los bugs silenciosos.
- 2026-12-02: `/atlas:debug` reproduce el fallo antes de clasificarlo, y termina sin rama ni brief cuando es solo del entorno. Porque para saber si un fallo es del código hay que haberlo visto fallar, y si es del entorno no hay nada que diseñar ni cambiar en el código.
- 2026-12-02: para entender por qué el código es como es, `/atlas:debug` lee las decisiones de la descripción de los merges en `main`. Porque el diseño de la feature original no llega a `main`, pero sus decisiones importantes sí, en esa descripción (06).
- 2026-12-02: el principal puede hacer pruebas temporales, y las escribe en `.atlas/tmp/`, que init ignora; las borra al terminar y `/atlas:close` vacía la carpeta. Porque la regla de que el principal no arregla código (04) es para no llenarle el contexto ni que pierda la mirada de coordinador, y una prueba temporal no hace ninguna de las dos cosas (las pruebas de este mismo diseño decidieron varias partes); y `.atlas/tmp/` está dentro del proyecto, así que encuentra sus dependencias y su `.env`, pero fuera de git. Solo van fuera del proyecto si no necesitan nada de él: se descartó hacerlas siempre fuera, donde no encuentran las dependencias, y en `.git/atlas/tmp/`, porque `.git/` es una carpeta protegida y cada script pediría permiso.
- 2026-12-02: las conductas de esta parte son instrucciones del protocolo, del implementador y de `/atlas:debug` (02).
