---
depends_on: [00-init, 03-plan, 07-guardrails]
---
# 04 · execute

Cómo ejecuta el principal un plan aprobado, en la rama del trabajo (`atlas/<tema>`). No es una fase con comando: empieza al aprobar el plan con el botón de plan mode, en la misma sesión y con el mismo contexto. Al aprobar, el principal apunta `phase: execute` en `_work.yaml` y lee sus instrucciones, que son un fichero del plugin (`${CLAUDE_PLUGIN_ROOT}/protocols/execute.md`) y no el final de la skill `/atlas:plan`. Así no se pierden al compactar: un hook al abrir sesión y al compactar le recuerda la fase y le manda volver a leerlas (07).

## Los agentes de atlas

| Agente | Modelo | Herramientas | Lo usa | Definido en |
|---|---|---|---|---|
| `atlas:explorer` | sonnet | solo lectura | 01, 02, 03, 04, 09 | 02 |
| `atlas:design-checker` | opus, esfuerzo alto | solo lectura | 02, 04 (escenario 3) | 02 |
| `atlas:design-reviewer` | opus, esfuerzo alto | solo lectura y Bash para pruebas en `.atlas/tmp/` | 02 (revisión final) | 02 |
| `atlas:plan-checker` | haiku | solo lectura y Bash para `atlas-criteria` | 03, 04 (al replanificar) | 03 |
| `atlas:implementer` | el que diga la tarea | todas menos Agent (leer, escribir, Bash, Monitor…) | 04, 05 | aquí |
| `atlas:reviewer` | opus | solo lectura y Bash; sus instrucciones lo limitan a git | 05 | 05 |
| `atlas:merger` | opus | todas menos Agent (leer, escribir, Bash, Monitor…) | 06 | 06 |

Un tipo de agente es un fichero `agents/<nombre>.md` del plugin. Su definición lleva las reglas fijas de quien lo usa, para que no dependan de que el principal se acuerde de explicarlas. El modelo del implementador no va en su fichero: lo pone el principal en cada lanzamiento, el que dice la tarea.

**`atlas:implementer`** lleva en su definición:

1. Orden de trabajo de cada tarea: escribir el test, verlo fallar, implementar, verlo pasar y hacer commit con `git commit` **solo de sus ficheros**, con un mensaje que empieza por `Tarea N · ` (o `Arreglo N · ` en la revisión, 05).
2. Pasa los tests con `atlas-test` (07), nunca con la orden del proyecto a mano: `atlas-test` espera a que termine la instalación de su worktree y pasa lo mismo que el hook de antes del commit. No da nada por terminado sin haberlos ejecutado y leído la salida en ese momento.
3. Si algo falla sin que lo esperara, lee el protocolo de depuración (`${CLAUDE_PLUGIN_ROOT}/protocols/debugging.md`, 09) y lo sigue antes de arreglar nada.
4. Consulta al principal (vuelve con "pregunta") cuando el arreglo cambiaría algo que el encargo no pedía, cuando la causa está fuera de los ficheros de su tarea o cuando lleva tres hipótesis fallidas. Cuenta la causa y su propuesta, y espera la respuesta.
5. No lanza subagentes: su lista de herramientas no tiene Agent.
6. Trabaja siempre en su worktree: su fichero lleva `isolation: worktree`, así que Claude Code se lo crea en cada lanzamiento sin que el principal tenga que pedirlo.
7. Su vuelta empieza siempre con `Estado: <estado>` y, si hizo commit, `Commit: <sha>`.
8. Puede opinar si quiere.

## El encargo

El principal escribe cada encargo con sus palabras, para alguien que programa bien pero no ha visto ni el código ni el diseño:

- Cómo están las cosas ahora: ficheros, nombres y firmas que existen.
- Lo que hay que hacer y **lo decidido en el diseño que toca la tarea**, con la parte de donde sale. Por ejemplo, "el separador es punto y coma (decisión de 02)", aunque otra exportación del repo use comas. Es lo que el implementador usa para saber si un arreglo cambiaría algo decidido.
- Los tests, con valores concretos.
- Que trabaja en su propio worktree, con sus propios recursos de tests, y que no toque nada ajeno; si va en paralelo, que otro agente trabaja a la vez en otros ficheros.

No menciona el plan ni pega el historial de lo hecho antes, salvo al relanzar una tarea que no terminó: entonces cuenta lo que ya está hecho. El subagente puede investigar por su cuenta lo que le falte. La descripción del lanzamiento empieza por `Tarea N · …` y el modelo va siempre explícito.

## La vuelta

Sin límite de longitud: si tiene cosas que decir, las dice. Empieza con uno de cuatro estados:

| Estado | Cuándo | Qué hace el principal |
|---|---|---|
| hecha | pasan los tests y hay commit | junta sus cambios y sigue |
| hecha con dudas | funciona, pero algo le preocupa | lee las dudas y las resuelve antes de seguir |
| pregunta | necesita una decisión: un arreglo que cambia algo no pedido, una causa fuera de su tarea, tres hipótesis fallidas, o contexto que le falta | decide (los tres escenarios, abajo) y le responde con SendMessage |
| bloqueada | no puede seguir | analiza y clasifica (abajo) |

No hay revisor por tarea: los tests y el hook de antes de cada commit comprueban lo mecánico, y lo que necesita criterio se revisa al final (05).

## Worktrees y paralelismo

**Cada tarea trabaja en su propio worktree**, vaya sola o en paralelo. La carpeta del proyecto nunca tiene código a medias de una tarea: solo el principal la usa, para juntar.

- El worktree parte de los commits locales (`worktree.baseRef: "head"`, puesto por init).
- Al crear el worktree, Claude Code le copia los ficheros de entorno ignorados que dice `.worktreeinclude` (`.env`…, 00).
- Al arrancar el implementador, el hook de preparar el worktree (07) le da su hueco si el proyecto separa recursos: cambia en esas copias las variables del hueco (por ejemplo `DATABASE_URL=…/tienda_test_2`, `PORT=3002`). Después lanza en segundo plano `install` y `setup`. El implementador empieza enseguida a leer y escribir; `atlas-test` espera a que la instalación termine. Las bases de los huecos se crean la primera vez y se reutilizan: no se borran al juntar.
- Así, todo lo que se ejecuta en el worktree (los tests, también los del hook de antes del commit, una migración, el servidor) usa solo los recursos de su hueco, y los ficheros de entorno de la carpeta del proyecto no se tocan.

**Paralelismo**, solo si `atlas.json` lo permite (`parallel`, 00). Si es `false`, el plan no pone tareas en paralelo (03) y van de una en una, cada una en su worktree.
- Como mucho, 3 tareas a la vez. El número va escrito en las instrucciones de ejecución; no es una opción del plugin.
- Mientras tanto, el principal termina su turno y espera; Claude Code lo despierta cuando vuelve un subagente.
- Una tarea que depende de otra se lanza después de juntar los cambios de esa otra.

**Juntar una tarea**, cuando vuelve hecha (sola o en paralelo):
1. El principal hace merge de su rama (`worktree-agent-<id>`) en `atlas/<tema>`. No pide permiso: no va a la rama principal (07).
2. Si hay conflicto, deshace el merge (`git merge --abort`), quita el worktree (su rama, con el commit de la tarea, se queda, y `run` la apunta como dejada) y lo trata como escenario 2: dos tareas tocaron lo mismo, y el plan se equivocó al ponerlas en paralelo.
3. Si la tarea cambió el fichero de dependencias, ejecuta `install` en la carpeta del proyecto.
4. Si la tarea trae una migración (o algo que haya que preparar en la base de datos), la aplica en la carpeta del proyecto con `setup` o con la orden del proyecto. Después pasa `atlas-test` en la carpeta del proyecto: un merge no pasa por el hook de antes del commit, y dos tareas que pasaban por separado pueden fallar juntas. Si sale en rojo, primero mira qué tipo de fallo es (09): si es del entorno, lo arregla sin tocar el código; si es del código, lo trata como una tarea bloqueada. Mientras siga en rojo, no sube la rama ni lanza más tareas.
5. Quita el worktree, con lo que su hueco queda libre, borra su rama `worktree-agent-<id>` (su commit ya está en `atlas/<tema>`) y sube la rama de la feature.

## Si algo falla

Casi todos los fallos los resuelve el implementador dentro de su tarea, con el protocolo de depuración. Una vuelta con "pregunta" o "bloqueada" es una señal de que algo no cuadra. El principal primero entiende qué ha pasado: pregunta al propio subagente con SendMessage y, si hace falta mirar el código, usa `atlas:explorer` (el código a medias de la tarea está en su worktree). Después clasifica con dos preguntas:

1. ¿El arreglo cambia algún criterio o decisión de una parte cerrada del diseño? → **escenario 3**.
2. ¿Cambia alguna tarea del plan (añadir, quitar, partir, cambiar lo que produce o de qué depende)? → **escenario 2**.
3. Si no → **escenario 1**.

**Escenario 1, se corrige sin tocar el plan.** El principal le responde o le da lo que falta y lo retoma. Si la misma tarea vuelve por lo mismo, no era el escenario 1: se vuelve a clasificar.

**Escenario 2, hay que cambiar el plan.** El principal deja de lanzar las tareas afectadas, y **espera a que terminen las que están en marcha antes de entrar en plan mode**: plan mode frena a los subagentes que siguen trabajando. Propone el cambio a la persona (qué cambia, por qué, a qué tareas afecta) y, con su sí, escribe el plan nuevo y vuelve a plan mode para pasarlo por el plan-checker y aprobarlo con el diálogo nativo (03).

**Escenario 3, hay que cambiar el diseño.** El principal deja de lanzar tareas, todas, no solo las afectadas; las que están en marcha terminan. Le cuenta a la persona qué parte falla y por qué. Con su sí, reabre la parte (la marca `reopened` con su motivo, la cambia, la pasa a `draft`, lanza `atlas:design-checker` y la cierra), y después hace un plan nuevo, igual que en el escenario 2.

**Al replanificar** (escenarios 2 y 3), el plan nuevo es el plan entero (03): empieza por "Ya hechas", con cada tarea hecha y su commit, conserva "Para la revisión" y las tareas nuevas siguen la numeración del anterior: si iban por la tarea 5, la siguiente es la 6. Así un commit `Tarea 1 · ` antiguo nunca se confunde con una tarea nueva.

**Worktrees que se dejan.** Cuando el principal deja de usar el worktree de una tarea, lo quita en ese momento, y su hueco queda libre:
- en los escenarios 2 y 3, cuando la tarea se rehace o desaparece en el plan nuevo, después de entender qué pasaba (preguntando al subagente o con el explorer);
- en un conflicto al juntar (arriba);
- al relanzar en otra sesión una tarea que no terminó (abajo).

Si git no lo deja quitar porque está bloqueado (Claude Code bloquea el worktree de un agente mientras trabaja), y su subagente ya terminó, lo desbloquea antes con `git worktree unlock`. Lo que tuviera a medias sin commit se pierde: la tarea se rehace desde el plan nuevo o desde un encargo nuevo. Lo que tenga commit sigue en su rama. `/atlas:close` limpia al final los que queden (06). Así un worktree que nadie usa no ocupa un hueco durante el resto de la ejecución.

**Al terminar.** Cuando todas las tareas del plan están hechas y juntadas, el principal se lo dice a la persona, con lo que ha quedado para "Para la revisión", y le dice que el siguiente paso es `/atlas:review`. No lo lanza él.

## El estado de la ejecución

No hay fichero de registro aparte. El estado se saca de lo que viaja con la rama:

- **Qué tareas están hechas**: los commits `Tarea N · ` de la rama.
- **Lo que no sale de los commits** (una tarea bloqueada, una pregunta sin responder, un escenario 2 o 3 en curso): el principal lo apunta en `_work.yaml`, en `run`, con fecha y motivo, y hace commit. Cuando se resuelve, lo quita de `run` y hace commit.

```yaml
phase: execute
run:
  "3": "2026-12-03: bloqueada; la causa choca con una decisión de 02. Escenario 3 en curso."
```

**Commits y push.** El implementador hace commit al terminar cada tarea. El principal hace commit al juntar y al apuntar algo en `run`. El principal sube la rama cada vez que vuelve una tarea hecha, tras juntarla, y después de cada commit suyo, así que el otro ordenador siempre está al día.

**Seguir tras compactar.** Compactar no es empezar de cero: los subagentes en segundo plano siguen trabajando, y Claude Code le recuerda al principal cuáles siguen en marcha para que no lance otros iguales (documentación de Claude Code, "What survives compaction"). El hook de fase le recuerda además la fase y que vuelva a leer las instrucciones de ejecución (07). El principal no relanza ninguna tarea ni toca sus worktrees: espera sus vueltas y sigue donde estaba, mirando `plan.md`, los commits `Tarea N · ` y `run` si necesita recordar algo.

**Seguir en otra sesión o en otro ordenador.** El hook de abrir sesión (07) le dice al principal que está en `phase: execute` y le manda leer las instrucciones de ejecución. El principal:
1. lee `plan.md`, los commits `Tarea N · ` y `run`; si `run` tiene un escenario 2 o 3 a medias, lo retoma antes de lanzar nada;
2. junta las ramas de worktree que tengan terminada una tarea que sigue pendiente en el plan actual (solo existen en el ordenador donde se lanzaron), salvo las que `run` marca como dejadas por un conflicto;
3. vuelve a lanzar, con un encargo nuevo que cuenta lo ya hecho, las tareas que estaban en marcha y no terminaron, y quita antes su worktree viejo si está en este ordenador. Los IDs de los subagentes solo sirven dentro de la misma sesión.
4. sigue con lo que falta.

## Sin comprobar (prototipo)

- Si, con el sandbox activado, se puede hacer commit dentro de un worktree.
- Si `bin/` del plugin (donde está `atlas-test`) está en el PATH de los subagentes.
- Si dos implementadores que arrancan a la vez cogen huecos distintos con el fichero de bloqueo.

## Criterios

La ejecución la hacen el principal y el implementador al leer sus textos, así que sus antiguos criterios son instrucciones (2026-12-02). Lo que hacen el hook de preparar el worktree y `atlas-test` tiene sus criterios en 07.

- c1. (quitado 2026-12-02: pasa a i1.)
- c2. (quitado 2026-12-02: pasa a i2.)
- c3. (quitado 2026-12-02: cada tarea trabaja en su worktree, 08 c11.)
- c4. (quitado 2026-12-02: pasa a i4.)
- c5. (quitado 2026-12-02: pasa a i5.)
- c6. (quitado 2026-12-02: pasa a i6.)
- c7. (quitado 2026-12-02: pasa a i7.)
- c8. (quitado 2026-12-02: pasa a i8.)
- c9. (quitado 2026-12-02: pasa a i9.)
- c10. (quitado 2026-12-02: pasa a i10.)
- c11. (quitado 2026-12-02: pasa a i11.)
- c12. (quitado 2026-12-02: pasa a i12.)
- c13. (quitado 2026-12-02: pasa a i13.)
- c14. (quitado 2026-12-02: pasa a i14.)
- c15. (quitado 2026-12-02: pasa a i15.)
- c16. (quitado 2026-12-02: pasa a i16.)
- c17. (quitado 2026-12-02: lo garantiza `isolation: worktree` en el frontmatter del implementador, 08 c11.)

## Instrucciones

- i1. `protocols/execute.md`: al empezar, el principal apunta `phase: execute` y lanza las tareas en el orden del plan, con la descripción `Tarea N · …` y el modelo de cada tarea. No lanza un subagente sin modelo explícito.
- i2. `protocols/execute.md`: el encargo lo escribe el principal con sus palabras: cómo están las cosas, qué hacer, lo decidido en el diseño que toca la tarea (con la parte de donde sale) y los tests con valores. No menciona el plan ni pega el historial de lo hecho antes, salvo al relanzar una tarea que no terminó, donde cuenta lo que ya está hecho.
- i3. (no existe: c3 no pasó a instrucción.)
- i4. `protocols/execute.md`: con `"parallel": false`, las tareas van de una en una. No lanza dos implementadores a la vez.
- i5. `protocols/execute.md`: con tareas en paralelo, el encargo de cada una le explica que otro agente trabaja a la vez en otros ficheros. Nunca hay más de 3 a la vez.
- i6. `agents/implementer.md`: pasa los tests con `atlas-test`, nunca con la orden del proyecto a mano.
- i7. `protocols/execute.md`: al juntar una tarea hecha, el principal hace el merge de su rama en `atlas/<tema>`, ejecuta `install` si la tarea cambió el fichero de dependencias, pasa `atlas-test`, quita el worktree y sube la rama, antes de lanzar las tareas que dependen de ella. No deja un merge a medias ni lanza una tarea dependiente sin esos cambios.
- i8. `protocols/execute.md`: con un conflicto al juntar, el principal deshace el merge, quita el worktree y lo trata como escenario 2. No resuelve el conflicto él mismo.
- i9. `protocols/execute.md`: con una vuelta "hecha con dudas", el principal resuelve las dudas antes de seguir. No la da por buena sin leerlas.
- i10. `agents/implementer.md`: si el arreglo cambiaría algo que el encargo no pedía, la causa está fuera de los ficheros de su tarea o lleva tres hipótesis fallidas, vuelve con "pregunta", la causa y su propuesta. No aplica ese arreglo sin la respuesta del principal.
- i11. `protocols/execute.md`: con una pregunta o una tarea bloqueada, el principal pregunta al subagente o usa el explorer hasta entender la causa, y la clasifica en uno de los tres escenarios con las dos preguntas. No la retoma con otro intento sin entender qué pasa.
- i12. `protocols/execute.md`: una tarea que vuelve por la misma causa después de un arreglo se vuelve a clasificar. No se trata otra vez como escenario 1.
- i13. `protocols/execute.md`: en el escenario 2, el principal no lanza las tareas afectadas; en el 3, no lanza ninguna. En los dos deja terminar las que están en marcha (en el 2, antes de entrar en plan mode, porque plan mode frena a los subagentes), lo apunta en `run` y se lo cuenta a la persona. No cambia el plan ni el diseño sin el sí de la persona.
- i14. `protocols/execute.md`: un plan nuevo tras el escenario 2 o 3 sigue la numeración del anterior. No vuelve a empezar en la tarea 1.
- i15. `protocols/execute.md`: un fallo en una tarea lo arregla el subagente, o un implementador con una tarea nueva. El principal no toca el código.
- i16. (quitado 2026-12-03: trataba igual compactar y una sesión nueva; pasa a i27 e i28.)
- i17. (quitado 2026-12-02: es frontmatter, que un test puede leer; pasa a 08 c11.)
- i18. `agents/implementer.md`: en cada tarea escribe el test, lo ve fallar, implementa, lo ve pasar y hace commit con `git commit` solo de sus ficheros, con un mensaje que empieza por `Tarea N · ` (o `Arreglo N · ` en la revisión). No hace `git add .` ni da nada por terminado sin haber ejecutado los tests y leído la salida en ese momento.
- i19. `agents/implementer.md`: su vuelta empieza con `Estado:` y uno de los cuatro estados (hecha, hecha con dudas, pregunta, bloqueada) y, si hizo commit, `Commit: <sha>`.
- i20. (quitado 2026-12-02: es frontmatter, que un test puede leer; pasa a 08 c11.)
- i21. `protocols/execute.md`: el principal hace commit al juntar y al apuntar o quitar algo de `run`, y sube la rama después de cada junta y de cada commit suyo. Lo que apuntó en `run` lo quita cuando se resuelve.
- i22. `protocols/execute.md`: cuando el principal deja de usar el worktree de una tarea (escenarios 2 y 3, conflicto al juntar, relanzar en otra sesión), lo quita en ese momento, después de entender qué pasaba. No lo deja ocupando un hueco hasta el cierre.
- i23. `protocols/execute.md`: en el escenario 3, con el sí de la persona, el principal reabre la parte con el ciclo corto de 02: la marca `reopened` con su motivo, la cambia, la pasa a `draft`, lanza `atlas:design-checker` y la cierra. No cambia una parte cerrada directamente.
- i24. `protocols/execute.md`: tras un conflicto al juntar, apunta en `run` la rama de la tarea como dejada; al seguir en otra sesión, no junta las ramas que `run` marca así. Cuando la persona aprueba el plan nuevo, quita la marca: la tarea ya no está pendiente en el plan (se rehace con otro número), así que su rama no se junta en ningún ordenador.
- i25. `agents/implementer.md`: si la tarea trae una migración, la aplica en su worktree, sobre la base de su hueco, antes de pasar los tests.
- i26. `protocols/execute.md`: si `atlas-test` sale en rojo al juntar, primero mira qué tipo de fallo es (09): si falta aplicar una migración, la aplica en la carpeta del proyecto; si es del entorno, lo arregla sin tocar el código; si es del código, lo trata como una tarea bloqueada. Mientras siga en rojo, no sube la rama ni lanza más tareas.
- i27. `protocols/execute.md`: tras compactar, el principal no relanza tareas ni toca sus worktrees: los subagentes siguen trabajando y Claude Code le recuerda cuáles; espera sus vueltas y sigue donde estaba.
- i28. `protocols/execute.md`: en una sesión nueva o en otro ordenador, el principal lee `plan.md`, los commits `Tarea N · ` y `run`; si `run` tiene un escenario 2 o 3 a medias, lo retoma antes de lanzar nada; después junta las ramas de worktree con una tarea terminada que sigue pendiente en el plan actual (salvo las que `run` marca como dejadas) y relanza lo que no terminó. No vuelve a lanzar tareas que ya tienen commit.
- i29. `protocols/execute.md`: al juntar la tarea que instala los tests en un proyecto que no los tenía, el principal le propone a la persona relanzar `/atlas:init` para decidir si las tareas pueden ir en paralelo; hasta entonces van de una en una.
- i30. `agents/implementer.md`: si `atlas-test` (u otra orden suya) pasa a segundo plano, la espera con Monitor y no da su vuelta con `Estado:` hasta que termine y haya leído la salida.
- i31. `protocols/execute.md`: al juntar una tarea, después de quitar su worktree, borra su rama `worktree-agent-<id>`, porque su commit ya está en `atlas/<tema>`; y al seguir en otra sesión, solo junta ramas `worktree-agent-*` que salen de `atlas/<tema>`.
- i32. `protocols/execute.md`: cuando todas las tareas del plan están hechas y juntadas, el principal se lo dice a la persona y le dice que el siguiente paso es `/atlas:review`. No lanza la revisión.
- i33. `protocols/execute.md`: si git no deja quitar un worktree porque está bloqueado (Claude Code bloquea el de un agente mientras trabaja), y su subagente ya no está trabajando, lo desbloquea con `git worktree unlock` antes de quitarlo. Nunca desbloquea el de un subagente vivo.

## Decisiones

- 2026-11-30: atlas tiene tipos de agente propios con las reglas fijas de quien los usa. Porque el plan solo lo ve el principal y no puede depender de que se acuerde de explicárselas a cada subagente.
- 2026-12-03: el catálogo de todos los agentes de atlas está aquí, y cada uno se define en la parte donde nació: el explorer, el design-checker y el design-reviewer en 02, el plan-checker en 03, el reviewer en 05 y el merger en 06. Porque así hay un solo sitio donde ver todos los agentes, sus modelos y sus herramientas, sin mover definiciones que ya estaban cerradas.
- 2026-12-02: el implementador no lanza subagentes: su lista de herramientas no tiene Agent (08 c11). Porque coordinar es trabajo del principal (03), y el implementador investiga él mismo lo que le falta de su tarea. Se descartó el motivo de que Claude Code no deja anidar subagentes, que no es cierto: por defecto un subagente puede lanzar otros.
- 2026-12-02: el implementador lee el protocolo de depuración de un fichero del plugin cuando algo le falla (09). Se descartó precargarlo como skill, porque ocupaba contexto en cada lanzamiento aunque nada fallara, y Claude Code no permite limitar una skill a un agente.
- 2026-12-01: el implementador hace commit solo de sus ficheros. Porque con tareas en paralelo, un `git add .` se llevaría los ficheros a medias de otra.
- 2026-12-02: el implementador pasa los tests con `atlas-test`, no con la orden del proyecto. Porque `atlas-test` espera a que termine la instalación de su worktree y pasa lo mismo que el hook de antes del commit; la orden del proyecto también usaría el hueco, pero no esperaría.
- 2026-12-02: el encargo lo escribe el principal con sus palabras, con lo decidido en el diseño que toca la tarea, y no menciona el plan ni pega el historial, salvo al relanzar una tarea que no terminó, donde cuenta lo ya hecho. Porque el principal construyó el diseño con la persona y sabe explicar cada tarea, y el subagente puede investigar lo que le falte; y lo decidido es lo que el implementador usa para saber si un arreglo cambiaría algo.
- 2026-12-02: la vuelta va en el mensaje, sin fichero de informe ni límite de longitud, y empieza con uno de cuatro estados: hecha, hecha con dudas, pregunta o bloqueada. El implementador pregunta cuando el arreglo cambiaría algo no pedido, la causa está fuera de su tarea o lleva tres hipótesis fallidas. Porque su único lector es el principal, cada estado pide una reacción distinta, y el principal conoce el diseño y sabe si algo choca con él; consultar solo en esos casos no le llena el contexto con cada fallo. Se descartó un estado "espera" para pedir recursos sin bloquearse. "Pregunta" lo propuso la persona.
- 2026-12-01: no hay revisor por tarea. Porque los tests y el hook de antes de cada commit comprueban lo mecánico, lo que necesita criterio se revisa una vez al final (05), y un revisor por tarea es caro; además, el principal ve las vueltas y nota cuando algo no cuadra.
- 2026-12-02: se ejecuta en la rama del trabajo (`atlas/<tema>`), y cada tarea trabaja en su propio worktree, vaya sola o en paralelo, y siempre se junta al terminar. El implementador lleva `isolation: worktree` en su fichero (08 c11). Porque así la carpeta del proyecto nunca tiene código a medias de una tarea (si una tarea se paraba a medias, sus cambios bloqueaban los commits del principal y los heredaba la siguiente), hay una sola forma de trabajar, el coste de instalar se solapa con el trabajo del implementador (07) y no depende de que el principal se acuerde de pedirlo. Se descartó usar worktree solo en las tareas en paralelo. La persona lo tenía entendido así.
- 2026-12-02: el worktree parte de los commits locales (`worktree.baseRef: "head"`, que pone `/atlas:init` en el proyecto, 00), y queda en una rama `worktree-agent-<id>`, que es la que el principal junta. Porque por defecto parte de la rama remota y no vería las tareas ya hechas sin subir; el plugin no puede fijar ese ajuste y en el proyecto sí funciona (probado en Claude Code 2.1.330), y la rama `worktree-agent-<id>` es donde queda el commit de la tarea (visto en la prueba de hooks del 2026-12-01, con Claude Code 2.1.330).
- 2026-12-02: las dependencias de un worktree las instala un hook al arrancar el implementador, en segundo plano, y el principal instala en la carpeta del proyecto tras juntar una tarea que cambió el fichero de dependencias. Porque un worktree solo lleva los ficheros versionados y el implementador no tiene que acordarse; y tras juntar, el `package.json` del proyecto pide lo que su `node_modules` aún no tiene. Probado en Claude Code 2.1.330: un hook `SubagentStart` recibe la carpeta del worktree, y Claude Code espera a que termine antes de que el subagente empiece (por eso lo lento va en segundo plano, 07).
- 2026-12-02: cada worktree tiene su hueco, con sus propios recursos de tests, en las copias de los ficheros de entorno que trae `.worktreeinclude`; el hook de preparar el worktree cambia allí las variables del hueco, y `atlas-test` no carga nada. Si el proyecto no los puede separar, no hay paralelo (`"parallel": false`, 00). Porque es la forma habitual de trabajar con varios worktrees y así todo lo que se ejecuta en el worktree usa su hueco. Se descartó coordinar los recursos con "espera", porque el hook de antes del commit pasa la suite entera y pisaba los recursos que el reparto creía libres, y una tarea bloqueada dejaba su recurso ocupado para siempre; y un `.env.atlas` que solo leía `atlas-test`, porque una migración lanzada a mano usaba la base de datos del proyecto. Lo decidió la persona. Probado en Claude Code 2.1.330: con `isolation: worktree`, Claude Code copia los ficheros de `.worktreeinclude` antes de que salte `SubagentStart`, el subagente lee los valores que el hook pone en la copia y el `.env` del proyecto no cambia.
- 2026-12-02: el principal quita el worktree de una tarea en cuanto deja de usarlo (escenarios 2 y 3, conflicto al juntar, relanzar en otra sesión), sin esperar al cierre. Porque cada worktree que sobra ocupa un hueco, y con tres huecos ocupados la siguiente tarea se quedaría sin recursos propios. `/atlas:close` sigue limpiando lo que quede, como señaló la persona.
- 2026-12-01: como mucho 3 tareas a la vez; el número va escrito en las instrucciones de ejecución. Porque cada vuelta ocupa contexto del principal, y es el tope que usa un plugin oficial de Anthropic. Se descartó que fuera configurable, porque atlas no usa opciones del plugin hasta que algo las necesite (07); si la persona quiere otro número, esa será la primera opción del plugin.
- 2026-12-03: el principal junta cada tarea: merge de su rama, `install` si cambiaron las dependencias, las migraciones que traiga la tarea, `atlas-test`, quitar el worktree y subir la rama; si hay conflicto, deshace el merge y es escenario 2. Porque tiene el plan y entiende un conflicto, y si hay uno es un error del plan que le toca a él; un merge no pasa por el hook de antes del commit, quitar el worktree libera su hueco, y un merge a medias dejaría la carpeta del proyecto rota para las tareas siguientes. Si sale en rojo, primero se mira qué tipo de fallo es (09), y mientras siga en rojo no se sube ni se lanza nada más, porque las tareas siguientes partirían del rojo y el hook les bloquearía cada commit. La tarea aplica sus migraciones en su worktree y el principal en la carpeta del proyecto al juntar, porque cada sitio tiene su base de datos. Al juntar se borra también la rama `worktree-agent-<id>`: quitar el worktree no borra su rama, y sin borrarlas se acumularían decenas de ramas con commits `Tarea N · ` de features distintas, que al seguir en otra sesión se podrían confundir. Lo aprobó la persona.
- 2026-12-02: una tarea bloqueada o con una pregunta se analiza antes de actuar y se clasifica en tres escenarios con dos preguntas. En el escenario 2 se frenan solo las tareas afectadas, y el principal espera a que terminen las que están en marcha antes de entrar en plan mode; en el 3 no se lanza ninguna, y la parte se reabre con el ciclo corto, que el protocolo de ejecución explica porque el principal no tiene cargada la skill de diseño. En ninguno se relanza un comando. Porque un bloqueo indica que algo no cuadra y cada escenario pide un protocolo distinto; el brief, el diseño y el plan ya existen; y, probado en Claude Code 2.1.330, un subagente en segundo plano recibe el aviso de plan mode cuando el principal entra, y se para a medias.
- 2026-12-02: el principal no arregla el código de un subagente, pero puede hacer pruebas temporales en `.atlas/tmp/` (09). Porque arreglar le llenaría el contexto y perdería la mirada de coordinador, y una prueba temporal no hace ninguna de las dos cosas.
- 2026-12-02: al replanificar, el plan nuevo sigue la numeración del anterior (el resto, el plan entero con "Ya hechas", está en 03). Porque lo hecho se reconoce por los commits `Tarea N · `, y una tarea nueva con un número ya usado se daría por hecha.
- 2026-12-02: no hay registro aparte de la ejecución: lo hecho sale de los commits `Tarea N · ` de la rama, y lo que no sale de ahí (una tarea bloqueada, una pregunta, un escenario en curso) lo apunta el principal en `run` de `_work.yaml`, y lo quita al resolverse. Porque `_work.yaml` viaja entre ordenadores y con el mensaje del commit cualquier ordenador sabe qué tareas están hechas. Se descartó un `_run.yaml` mantenido por hooks, porque los IDs de los subagentes no sirven en otra sesión, sus hooks no recibían la vuelta en modo auto y el fichero, ignorado por git, se quedaba en el disco de `main` y activaba los hooks.
- 2026-12-02: al seguir en otra sesión, solo se juntan las ramas de worktree cuya tarea sigue pendiente en el plan actual, y mientras el escenario 2 está en curso, `run` marca como dejada la rama de un conflicto. Porque esa rama tiene una tarea terminada que no se debe juntar, y con el plan nuevo la tarea se rehace con otro número: mirar el plan vale en los dos ordenadores, también en el que no sabe nada del conflicto. La rama se queda hasta que `/atlas:close` limpia.
- 2026-12-03: las instrucciones de ejecución van en un fichero del plugin (`protocols/execute.md`) que el principal lee al aprobar el plan, y el hook de fase le recuerda leerlo al abrir sesión y al compactar (07). Compactar no es una sesión nueva: los subagentes en segundo plano siguen trabajando y Claude Code le recuerda al principal cuáles hay en marcha, así que no relanza nada; en una sesión nueva o en otro ordenador, en cambio, retoma primero el escenario que haya en `run` y relanza lo que no terminó. Porque al compactar Claude Code solo conserva el principio de cada skill, una sesión nueva no tenía de dónde saber que tocaba ejecutar, y relanzar tras compactar duplicaría tareas vivas y les quitaría el worktree. Se descartó ponerlas al final de `/atlas:plan`. Que compactar no es empezar de cero lo señaló la persona; lo confirma la documentación de Claude Code ("What survives compaction").
- 2026-12-01: no hay hook de Stop. Porque el principal termina su turno a propósito mientras espera a los subagentes y cuando pregunta a la persona.
- 2026-12-02: las conductas de esta parte son instrucciones de `protocols/execute.md` y de `agents/implementer.md` (02); lo que va en el frontmatter del implementador son criterios de 08 (c11), porque un test puede leer el fichero.
- 2026-12-03: si `atlas-test` pasa a segundo plano dentro de un implementador, este lo espera con Monitor y no da su vuelta hasta tener el resultado; por eso tiene todas las herramientas menos Agent, en lugar de una lista cerrada. Probado en Claude Code 2.1.330 con `claude -p` (un subagente en segundo plano con una orden de 200 s): esperó con Monitor y devolvió el resultado a los 203 s; mientras tanto, al principal le llegó un aviso provisional de que seguía trabajando, que el principal sabe distinguir de una vuelta sin que haga falta decírselo. La persona pidió comprobarlo antes de decidir.
