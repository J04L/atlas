---
depends_on: [02-design, 07-guardrails]
---
# 03 · plan

`/atlas:plan` convierte un diseño con todas sus partes cerradas en un plan. Se planifica fuera de plan mode y se entra solo para aprobarlo con el diálogo nativo de Claude Code. El plan es el guion de la ejecución (04): al aprobarlo con el botón de plan mode, el principal lo ejecuta tal cual.

Lo leen el principal, que lo ejecuta con el mismo contexto, y la persona, que lo aprueba. Como los dos tienen el contexto, el plan puede ser escueto. Los agentes de implementación y de exploración no lo leen: el principal les escribe el encargo con sus palabras al lanzar cada tarea (04). El revisor de la 05 sí lo lee (la copia `plan.md`), para su sección "Para la revisión".

## Cómo se escribe

**Tamaño de una tarea**: la unidad más pequeña que tiene su propio test y que tiene sentido revisar por separado. Lo que solo existe para dar soporte (configuración, andamiaje, documentación) va dentro de la tarea que lo necesita, no en una tarea aparte. Cada tarea termina en algo que se puede comprobar por sí solo.

**El orden dentro de una tarea** (escribir el test, verlo fallar, implementar, verlo pasar y hacer commit) no se repite en cada tarea: lo lleva el tipo de agente que la ejecuta (04).

**Antes de pedir la aprobación**, el agente repasa lo que el `atlas:plan-checker` no mira: que las firmas coinciden entre "Produce" y "Depende de" y que ninguna tarea trae el código escrito. Y anota en "Para la revisión" lo que el diseño pide pero ningún test comprueba, para que 05 lo mire.

## Cómo va

1. La persona lanza `/atlas:plan`. El agente encuentra el diseño con `design.sh list`, comprueba que todas las partes están `closed` y que la revisión final está hecha (`design_review` en `_work.yaml`, 02), y apunta `phase: plan`.
2. Planifica fuera de plan mode, sin editar nada: para saber qué ficheros toca cada tarea usa `atlas:explorer`, y escribe el plan con el formato de abajo.
3. Con el plan terminado, entra en plan mode con `EnterPlanMode` y, en ese mismo turno, escribe el plan en el fichero que le indica el harness.
4. Lanza `atlas:plan-checker` (abajo) sobre ese fichero. Si devuelve faltas, corrige el plan y lo vuelve a lanzar. Después, en el mismo turno, pide la aprobación con `ExitPlanMode`.
5. La persona aprueba, rechaza con comentarios o edita, con el diálogo nativo. Al aprobar, un hook copia el plan a `plan.md` en la carpeta del diseño; el principal apunta `phase: execute`, hace commit de `plan.md`, sube la rama y lee las instrucciones de ejecución (`${CLAUDE_PLUGIN_ROOT}/protocols/execute.md`, 04). Si rechaza, el agente corrige el fichero sin salir de plan mode, vuelve a lanzar el plan-checker si ha cambiado qué cubre cada tarea, y vuelve a pedir la aprobación. Al aprobar no se limpia el contexto.

Al entrar en plan mode, Claude Code inyecta su propio flujo de planificación (explorar con agentes Explore, lanzar agentes Plan…). No se puede quitar, y por eso se entra al final: cuando llega, el plan ya está hecho. Un hook sobre `ExitPlanMode` recibe el plan (`plan`) y su ruta (`planFilePath`), según la documentación oficial de hooks.

## Formato del plan

```markdown
# Plan: <tema>

Diseño: <ruta de la carpeta del diseño>

## Ya cubiertos
- 02 c2: lo da requireAuth (src/app.ts:40); se comprueba con un test en la tarea 2.

## Para la revisión
- 03 c1 pide que la barra avance cada 2 s; los tests comprueban que llegan
  avisos de avance, pero no cada cuánto con 500.000 pedidos reales.

## Tareas

### Tarea 2 · Endpoint de descarga
- Cubre: 02 c1, 04 i2
- Quién: atlas:implementer
- Modelo: sonnet
- Depende de: tarea 1 (generateCsv(orders: Order[]): string)
- Produce: GET /orders/export → text/csv, fichero pedidos.csv
- En paralelo con: tarea 3
- Ficheros: crear src/routes/export.ts, tests/export.test.ts
- Qué hace: descarga de los pedidos del cliente con sesión, en CSV.
- Tests: cliente con 3 pedidos → 200, 3 filas más cabecera;
  sin sesión → 401. Comando: atlas-test export
- Hecha cuando: pasan los tests y tsc --noEmit no da errores.
```

- **Cubre**: los criterios y las instrucciones del diseño que resuelve la tarea (`<parte> c<n>`, `<parte> i<n>`). Un criterio se cubre con los tests de la tarea; una instrucción, con la tarea que escribe el fichero que nombra (02). Una tarea puede cubrir varios y uno puede repartirse entre varias tareas. No se hace una tarea por criterio.
- **Ya cubiertos**: criterios o instrucciones que el código ya cumple, con el motivo y la prueba (fichero:línea). No llevan tarea, pero no se olvidan en silencio.
- **Quién**: siempre `atlas:implementer`; el principal no hace tareas de código (04). **Modelo**: siempre explícito.
- **Depende de / Produce**: lo que la tarea necesita de otras y lo que crea para otras, con la firma exacta. Una tarea no va en paralelo con aquellas de las que depende.
- **Para la revisión**: lo que el diseño pide pero ningún test comprueba. Lo usa 05.
- **En paralelo con**: tareas que se pueden hacer a la vez. Solo si el proyecto lo permite (`parallel` en `atlas.json` no es `false`, 00), no comparten ningún fichero y ninguna depende de la otra. Cómo se ejecutan en paralelo lo decide 04.
- **Qué hace**: una línea. El encargo completo lo escribe el principal al lanzar la tarea (04).

**Cada línea decide algo o sobra.** Decide: un fichero, un nombre, una firma, un valor, un test. Sobran el código que la firma y los tests ya determinan y las frases que no deciden nada ("manejar los casos límite", "TBD"). El plan puede ser largo; lo que no puede es escribir el código dos veces.

## Replanificar

Si durante la ejecución hay que cambiar el plan o el diseño (escenarios 2 y 3, 04), el principal escribe un **plan nuevo entero**, con el mismo formato y por el mismo camino (plan mode, plan-checker y aprobación de la persona):
- Empieza por un apartado **"Ya hechas"**, con cada tarea hecha tal como estaba (también lo que cubre) y su commit (`- Hecha: a1b2c3d`).
- Después van las tareas nuevas, que siguen la numeración: si iban por la tarea 5, la siguiente es la 6. Una tarea nueva puede deshacer algo de una ya hecha ("Tarea 7 · quitar la tabla que creó la tarea 2").
- "Para la revisión" conserva los puntos de lo ya hecho.

Así `plan.md` nunca pierde nada: el revisor (05) sigue viendo qué cubre cada tarea hecha y qué tiene que mirar a mano.

## `atlas:plan-checker`

| Modelo | Herramientas | Lo usa |
|---|---|---|
| haiku | solo lectura y Bash para `atlas-criteria` | 03, 04 (al replanificar) |

Comprueba una sola cosa: **que el plan no olvida nada del diseño**.
- **Recibe** del principal la ruta del fichero de plan, la carpeta del diseño y, si hay varios plan-checkers, qué partes le tocan.
- **Lee** por su cuenta la lista con `atlas-criteria` (08), que da los criterios y las instrucciones vigentes de las partes cerradas con su número y su texto, y el plan.
- **Comprueba**, para cada criterio e instrucción, que aparece en el "Cubre" de alguna tarea o en "Ya cubiertos", por su número exacto (`07 c1` no es `07 c10`), y que la tarea que lo cubre tiene que ver con él: una instrucción la cubren las tareas que escriben los ficheros que nombra, todos (si nombra tres ficheros, cada uno tiene que escribirlo alguna tarea que la cubra), y un criterio, una tarea cuyos tests lo comprueban. Que aparezca solo en "Para la revisión" no cuenta.
- **Devuelve** lo que falta o está mal cubierto, cada uno con su número y el motivo. "Sin faltas" es la respuesta normal. No propone tareas ni reescribe el plan.

Si el diseño tiene muchos criterios e instrucciones, el principal decide si lanza varios a la vez, cada uno con unas partes.

Nada obliga a lanzarlo: es una instrucción de esta skill, no un hook. Coste aceptado, a cambio de que mire si la tarea de verdad cubre cada punto y no solo si aparece su número.

Lo demás (que cada tarea tenga sus campos, que las tareas en paralelo no compartan ficheros, que "Depende de" tenga sentido, que no haya relleno como "TBD") lo repasa el agente antes de pedir la aprobación, y lo juzga la persona al aprobar.

## Sin comprobar (prototipo)

- Que en plan mode el principal pueda lanzar un subagente de solo lectura, como el plan-checker, y que este pueda ejecutar `atlas-criteria`.

## Criterios

Planificar lo hace el agente al leer su skill, así que casi todos los antiguos criterios son instrucciones (2026-12-02). Quedan como criterios lo que hacen `atlas-criteria` y el hook de copiar el plan.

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
- c12. (quitado 2026-12-02: el hook de comprobación desaparece; lo sustituye el plan-checker, i12.)
- c13. (quitado 2026-12-02: pasa a i13.)
- c14. (quitado 2026-12-02: pasa a i14.)
- c15. Dadas partes `closed` con criterios e instrucciones, algunos quitados, y una parte que no está `closed`, cuando se ejecuta `atlas-criteria` en la carpeta del diseño, entonces lista los criterios y las instrucciones vigentes de las partes cerradas, cada uno con su parte, su número (`02 c3`, `04 i2`) y su texto.
  No debe: listar los quitados ni los de partes que no están `closed`.
- c16. Dado un diseño en marcha, cuando la persona aprueba el plan, entonces el hook de copiar el plan escribe el plan aprobado en `.atlas/<tema>/plan.md`.
  No debe: escribir nada fuera de un diseño en marcha.

## Instrucciones

- i1. `skills/plan/SKILL.md`: con alguna parte que no está `closed`, dice qué partes faltan y no empieza. No planifica sobre un diseño abierto.
- i2. `skills/plan/SKILL.md`: en un proyecto con `"test": null` y tareas que llevan tests, la tarea que instala el framework de tests también escribe `test` en `atlas.json`, y `install` si hace falta.
- i3. `skills/plan/SKILL.md`: planifica fuera de plan mode y sin editar ningún fichero. No toca el código ni sigue el flujo de planificación que inyecta plan mode.
- i4. `skills/plan/SKILL.md`: con el plan terminado, entra en plan mode, escribe el plan en el fichero de plan, lanza el plan-checker y llama a `ExitPlanMode`, todo en el mismo turno. No vuelve a explorar ni rehace el plan al entrar en plan mode.
- i5. `skills/plan/SKILL.md`: para saber qué ficheros toca una tarea, lanza `atlas:explorer`. No lee el código él mismo para eso.
- i6. `skills/plan/SKILL.md`: lo que el código ya cumple va a "Ya cubiertos", con el motivo y la prueba (fichero:línea). No crea una tarea para eso ni lo deja fuera sin decirlo.
- i7. `skills/plan/SKILL.md`: agrupa en una tarea los criterios que se resuelven juntos. No hace una tarea por criterio.
- i8. `skills/plan/SKILL.md`: cada tarea lleva el tipo de agente (siempre `atlas:implementer`) y el modelo. No deja el modelo sin poner.
- i9. `skills/plan/SKILL.md`: no pone en paralelo dos tareas que comparten un fichero, ni una que depende de otra, ni ninguna si `atlas.json` dice `"parallel": false`.
- i10. `skills/plan/SKILL.md`: un valor del diseño (un límite, un mensaje, un nombre) se copia tal cual en los tests de la tarea. No se resume ni se cambia por una palabra vaga ("a menudo", "un error").
- i11. `skills/plan/SKILL.md`: antes de pedir la aprobación, repasa que las firmas de "Produce" y "Depende de" coinciden y que ninguna tarea trae el código escrito, y anota en "Para la revisión" lo que ningún test comprueba.
- i12. `skills/plan/SKILL.md`: antes de pedir la aprobación con `ExitPlanMode` lanza `atlas:plan-checker`, y de nuevo tras un rechazo si ha cambiado qué cubre cada tarea, con la ruta del fichero de plan y la carpeta del diseño (varios, cada uno con unas partes, si hay muchos criterios); si devuelve faltas, corrige el plan y lo vuelve a lanzar. No pide la aprobación con faltas sin resolver.
- i13. `skills/plan/SKILL.md`: si la persona rechaza el plan con comentarios, lo corrige y vuelve a pedir la aprobación. No empieza a ejecutar.
- i14. `skills/plan/SKILL.md`: al aprobar, el principal apunta `phase: execute`, hace commit de `plan.md`, sube la rama, lee `protocols/execute.md` y ejecuta el plan tal cual (04), con el mismo contexto. No lanza otro comando de ejecución ni limpia el contexto.
- i15. `skills/plan/SKILL.md`: usa `atlas-criteria` para armar la cobertura, la misma lista que mira el plan-checker.
- i16. `skills/plan/SKILL.md`: al empezar, después de comprobar que todas las partes están `closed`, apunta `phase: plan`.
- i17. `agents/plan-checker.md`: lee la lista con `atlas-criteria` y el plan; comprueba que cada criterio e instrucción de sus partes aparece por su número exacto en el "Cubre" de una tarea que tiene que ver con él, o en "Ya cubiertos" (no cuenta si solo está en "Para la revisión"); devuelve lo que falta o está mal cubierto con su número y el motivo, o "Sin faltas". No propone tareas ni reescribe el plan.
- i18. `protocols/execute.md`: un plan nuevo tras el escenario 2 o 3 es el plan entero: "Ya hechas" con cada tarea hecha y su commit, las tareas nuevas con la numeración siguiente y "Para la revisión" con los puntos de lo ya hecho. Pasa por el plan-checker y por la aprobación de la persona como el primero.
- i19. `skills/plan/SKILL.md`: si `_work.yaml` no tiene `design_review`, dice que falta la revisión final del diseño y no empieza.
- i20. `agents/plan-checker.md`: una instrucción que nombra varios ficheros solo está cubierta si cada uno de esos ficheros lo escribe alguna tarea que la cubre; si falta alguno, lo devuelve con el fichero que falta.
- i21. `skills/plan/SKILL.md`: el plan sigue el formato de esta parte: "Ya cubiertos", "Para la revisión" y, por tarea, "Cubre" (con citas como `02 c3` o `04 i2`), "Quién", "Modelo", "Depende de" y "Produce" con la firma exacta, "En paralelo con", "Ficheros", "Qué hace", "Tests" con valores y "Hecha cuando"; al replanificar, además "Ya hechas".

## Decisiones

- 2026-11-30: plan y ejecución son una sola cosa: el plan aprobado se ejecuta tal cual, sin otro comando y sin limpiar el contexto. 03 y 04 van separados solo para diseñar la ejecución con más detalle. Porque separarlos llevaría a tratar la ejecución como una fase desconectada del plan, y el principal ejecuta con lo que entendió al planificar.
- 2026-12-02: `/atlas:plan` es un comando propio que planifica fuera de plan mode y entra con `EnterPlanMode` solo para pedir la aprobación; el `/plan` nativo sigue para cambios sin diseño. Porque `/plan` no se puede modificar (activa un modo de permisos), y lo que atlas quiere de plan mode (el diálogo nativo de aprobar, el hook sobre `ExitPlanMode` que copia el plan, un momento fijo para el plan-checker justo antes y que el harness lo guarde como el plan) ocurre al salir. Se descartó planificar dentro de plan mode, porque al entrar Claude Code inyecta su propio flujo de planificación (por ejemplo, usar solo agentes Explore), que choca con el de atlas y no se puede quitar. Se pierde la garantía del harness de no editar mientras se planifica; queda en las instrucciones de la skill. Probado en Claude Code 2.1.330: el agente entra en plan mode con `EnterPlanMode` sin pedir confirmación (en `claude -p` la herramienta no existe), lo que comprueba el supuesto del brief de que una skill puede entrar en plan mode.
- 2026-12-01: el plan se escribe para el principal y la persona, que tienen el contexto, y puede ser escueto; lo que se escribe para alguien sin contexto es el encargo que el principal manda a cada subagente (04). Porque al plan solo lo leen ellos dos, y el principal, que construyó el diseño con la persona, sabe explicar cada tarea mejor que una copia. Se descartó escribir el plan para un ejecutor sin contexto, como hace Superpowers.
- 2026-12-02: los agentes de implementación y de exploración nunca leen el plan ni se les habla de él: reciben solo su encargo, y el principal coordina (si un subagente falla, decide él y puede volver a escribirle con SendMessage). Sí lo leen `atlas:reviewer` (05), por "Para la revisión", y `atlas:plan-checker`. Porque quien ejecuta una tarea solo necesita la suya, y la ruta del fichero de plan cambia con `/clear` o con un fork.
- 2026-12-01: cada tarea es la unidad más pequeña con su propio test, y el orden de trabajo dentro de ella (test, verlo fallar, implementar, verlo pasar, commit) no va en el plan, sino en el tipo de agente que la ejecuta. Porque así cada tarea se puede comprobar y revisar por separado, y repetir el orden en cada tarea alarga el plan sin decidir nada.
- 2026-12-01: cada línea del plan decide algo o sobra, sin límite de longitud. Porque lo que falla no es un plan largo, sino uno que escribe el código dos veces; y con el paralelismo, la longitud no le pesa a nadie.
- 2026-12-02: el plan cubre criterios e instrucciones (02): un criterio con los tests de una tarea, no con una tarea propia, y una instrucción con la tarea que escribe su fichero; lo que el código ya cumple va a "Ya cubiertos". `atlas-criteria` lista los dos. Porque sin decirlo el agente tiende a hacer una tarea por criterio, y sin "Ya cubiertos" o se fuerza una tarea innecesaria o se olvida en silencio.
- 2026-12-01: "Depende de" en lugar de "Usa". Porque dice mejor que una tarea necesita algo que crea otra.
- 2026-12-02: "Quién" solo admite `atlas:implementer`, y el modelo va siempre explícito. No se usa `opusplan`: el principal es Opus siempre, también después de aprobar. Porque el principal no toca código (04), y una tarea suya no tendría el commit `Tarea N · ` con el que la revisión y el cierre saben que está hecha; `opusplan` pasa el principal a Sonnet al aprobar, y un subagente sin modelo explícito hereda el del principal.
- 2026-12-02: dos tareas van en paralelo solo si no comparten ficheros, ninguna depende de la otra y `atlas.json` no dice `"parallel": false`. Cómo se ejecutan, y qué pasa con lo que los tests comparten (base de datos, puertos), es de 04. Porque qué recursos usan los tests no se sabe hasta que los tests existen, y con `"parallel": false` los recursos de tests no se pueden separar por hueco y dos tareas se pisarían (00).
- 2026-11-30: no se toma el "Pattern Grounding" de ECC. Porque el explorer ya busca en el código lo que hace falta para planificar.
- 2026-12-02: `/atlas:plan` no escribe configuración: `.claude/atlas.json` lo prepara `/atlas:init` (00). Solo en un proyecto con `"test": null`, la tarea que instala el framework de tests escribe `test` en `atlas.json`, y `install` si hace falta. Porque la configuración del proyecto se prepara una vez, en un sitio. Se descartó que el plan propusiera `atlas.json` la primera vez.
- 2026-12-02: que el plan no olvida nada del diseño lo comprueba un agente, `atlas:plan-checker`, con Haiku, que el principal lanza en plan mode antes de pedir la aprobación; lo demás (firmas de "Produce" y "Depende de", que ninguna tarea traiga el código, "Para la revisión") lo repasa el propio agente, y aprobar es de la persona. Porque un agente puede mirar si la tarea de verdad cubre cada punto. Se descartó un hook: primero uno que leía todo el Markdown del plan, que rechazaba por detalles de formato; después uno que buscaba cada criterio por su número, que daba falsos aciertos (`07 c1` dentro de `07 c10`, o un criterio que solo aparecía en "Para la revisión"). Lo decidió la persona. Coste aceptado: nada obliga a lanzarlo.
- 2026-12-01: al aprobar, un hook (PostToolUse sobre `ExitPlanMode`, que recibe el plan) lo copia a `plan.md` en la carpeta del diseño. Porque el fichero de plan de Claude Code es de un solo ordenador y temporal, y el plan tiene que viajar con la rama para que 05 lo pueda leer en cualquier ordenador.
- 2026-12-02: al aprobar el plan, el principal apunta `phase: execute`, hace commit de `plan.md`, sube la rama y lee las instrucciones de ejecución de un fichero del plugin (`protocols/execute.md`). Porque el plan tiene que viajar, y las instrucciones de ejecución no van al final de esta skill, donde se perdían al compactar (04).
- 2026-12-02: al replanificar, el plan nuevo es el plan entero: empieza por "Ya hechas" (cada tarea hecha con su commit), conserva "Para la revisión" y las tareas nuevas siguen la numeración (04). Porque si solo llevara lo que falta, `plan.md` perdería lo que cubre cada tarea hecha y lo que el revisor tiene que mirar a mano. Una tarea nueva puede deshacer algo de una hecha. La persona eligió el nombre "Ya hechas" frente a "antiguas".
- 2026-12-02: los criterios de esta parte que eran conductas del agente son instrucciones de la skill o del plan-checker (02); quedan como criterios `atlas-criteria` y el hook de copiar el plan, que son código.
- 2026-12-03: `/atlas:plan` no empieza sin la revisión final del diseño (`design_review` en `_work.yaml`, 02). Porque si se cierra la última parte y se deja la sesión, al retomar nadie sabría que falta, y el plan se haría sobre un diseño que nadie ha mirado entero.
- 2026-12-03: una instrucción que nombra varios ficheros solo está cubierta si cada fichero lo escribe una tarea que la cubre. Porque varias instrucciones van en varios ficheros a la vez (por ejemplo, esperar a `atlas-test` en segundo plano va en el implementador, el merger, el protocolo de ejecución y varias skills), y con que la cubriera una sola tarea, los demás ficheros se escribirían sin ella y el plan-checker diría "sin faltas". Comprobado en el texto de la 03 y aprobado por la persona.
