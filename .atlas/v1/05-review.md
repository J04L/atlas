---
depends_on: [03-plan, 04-execute]
---
# 05 · review

`/atlas:review` responde a una pregunta: **¿hace lo acordado?** Lo lanza la persona cuando termina la ejecución, normalmente en la misma sesión. El agente principal es el juez: el revisor le trae hallazgos y él decide qué se hace con cada uno. Nada se aplica solo.

## Cómo va

1. La persona lanza `/atlas:review`. El agente encuentra el diseño con `design.sh list` y comprueba que todas las tareas del plan están hechas (cada una tiene su commit `Tarea N · `). Si falta alguna, dice cuáles y no empieza. Si están todas, apunta `phase: review`.
2. Lanza `atlas:reviewer` para lo que no se comprueba ejecutando. La suite no se vuelve a pasar: cada commit de tarea y cada junta ya la pasaron (04, 07), y lo que dicen los tests de los criterios ya está comprobado.
3. Decide cada hallazgo (abajo).
4. Hace una sola pasada de arreglos y no vuelve a revisar. Cada arreglo pasa los tests en su commit y al juntarlo, como cualquier tarea.
5. Apunta `review: hecha <fecha>` en `_work.yaml`, hace commit y sube la rama, para que `/atlas:close` sepa en cualquier ordenador que la revisión está hecha.
6. Le da a la persona la lista final: lo arreglado, lo descartado con su porqué y lo que ha ido al backlog. Dice que el siguiente paso es `/atlas:close`.

## `atlas:reviewer`

| Modelo | Herramientas | Lo usa |
|---|---|---|
| opus | solo lectura y Bash para git | 05 |

**Recibe** del principal: la carpeta del diseño y qué revisar: los cambios de la rama del trabajo frente a `main`, sin la carpeta del diseño. El brief, las partes y el plan (`plan.md`) los lee él.

**Comprueba** que lo construido cumple los criterios y las decisiones de las partes cerradas y el brief, que cada instrucción está en el fichero que nombra (02), y repasa uno por uno los puntos de "Para la revisión" del plan.

**Devuelve:**
- **Incumplimientos**, cada uno con su prueba: fichero:línea y el criterio, la instrucción o la decisión que no se cumple, con la explicación de por qué. Una instrucción no se cumple si el fichero que nombra no la dice, o dice lo contrario. "Sin incumplimientos" es la respuesta normal.
- **"Para la revisión"**, punto por punto: se cumple, no se cumple o no se puede verificar.
- **Lo que no ha podido juzgar**, con el motivo.
- **Bugs claros**, si los ha visto al revisar. No sale a buscarlos.

Un hallazgo sin prueba no cuenta. Las tensiones, las mejoras y el estilo no son incumplimientos. Puede opinar si quiere.

## Qué hace el principal con cada hallazgo

| Salida | Qué pasa |
|---|---|
| aplicar | lo arregla un `atlas:implementer` (el principal no arregla código), con un test que falle primero y un commit `Arreglo N · `, en su worktree; el principal lo junta como cualquier tarea (04) |
| descartar | se dice por qué |
| preguntar | se le pregunta a la persona |
| al backlog | es real pero menor y no se arregla ahora; con el sí de la persona, se abre un issue con la etiqueta `atlas` y su porqué (02), y `/atlas:understand` lo ofrece al empezar otra feature (01) |

Antes de decidir, el principal comprueba la prueba de cada hallazgo. Si un hallazgo contradice algo que la persona decidió, se le pregunta.

## Criterios

La revisión la hacen el principal y el revisor al leer sus textos, así que sus antiguos criterios son instrucciones (2026-12-02).

- c1. (quitado 2026-12-02: pasa a i1.)
- c2. (quitado 2026-12-02: pasa a i2.)
- c3. (quitado 2026-12-02: pasa a i3.)
- c4. (quitado 2026-12-02: pasa a i4.)
- c5. (quitado 2026-12-02: pasa a i5.)
- c6. (quitado 2026-12-02: pasa a i6.)
- c7. (quitado 2026-12-02: pasa a i7.)
- c8. (quitado 2026-12-02: pasa a i8.)
- c9. (quitado 2026-12-02: pasa a i9.)

## Instrucciones

- i1. `skills/review/SKILL.md`: con alguna tarea del plan sin su commit `Tarea N · `, dice cuáles faltan y no empieza, ni apunta la fase. No revisa a medias.
- i2. (quitado 2026-12-03: la revisión ya no pasa la suite.)
- i3. `skills/review/SKILL.md`: lanza `atlas:reviewer` con la carpeta del diseño y que revise la rama frente a `main`. No le pega el diseño ni el historial en el mensaje.
- i4. `agents/reviewer.md`: repasa cada punto de "Para la revisión" y dice si se cumple, si no se cumple o si no se puede verificar. No se salta ninguno.
- i5. `skills/review/SKILL.md`: de cada hallazgo, el principal comprueba la prueba y decide entre aplicar, descartar, preguntar o llevarlo al backlog. No lo aplica sin decidir ni lo deja sin salida.
- i6. `skills/review/SKILL.md`: si un hallazgo contradice una decisión de la persona, le pregunta. No lo aplica ni lo descarta por su cuenta.
- i7. (quitado 2026-12-03: decía que al final se pasa la suite entera; pasa a i17.)
- i8. `skills/review/SKILL.md`: al terminar, le da a la persona la lista de lo arreglado, lo descartado con su porqué y lo que ha ido al backlog, y dice que el siguiente paso es `/atlas:close`. No se guarda lo que no ha arreglado.
- i9. `skills/review/SKILL.md`: al terminar, apunta `review: hecha <fecha>` en `_work.yaml`, hace commit y sube la rama.
- i10. (quitado 2026-12-03: la revisión ya no pasa la suite.)
- i11. `agents/reviewer.md`: comprueba que cada instrucción de las partes cerradas está en el fichero que nombra, y devuelve como incumplimiento la que falta o se contradice.
- i12. `agents/reviewer.md`: cada incumplimiento lleva su prueba (fichero:línea) y el criterio, la instrucción o la decisión que no se cumple; un hallazgo sin prueba no cuenta, y las tensiones, las mejoras y el estilo no son incumplimientos. "Sin incumplimientos" es la respuesta normal. Los bugs claros que vea los dice, pero no sale a buscarlos.
- i13. `skills/review/SKILL.md`: si están hechas todas las tareas, apunta `phase: review` en `_work.yaml` antes de lanzar el revisor.
- i14. `skills/review/SKILL.md`: un hallazgo que va al backlog se abre como issue con la etiqueta `atlas`, con su porqué, y solo con el sí de la persona.
- i15. `agents/reviewer.md`: revisa los cambios de la rama frente a `main`, sin la carpeta del diseño, contra los criterios y las decisiones de las partes cerradas y el brief, que lee él mismo junto con `plan.md`.
- i16. `agents/reviewer.md`: usa Bash solo para órdenes de git que leen (diff, log, show). No ejecuta otras órdenes ni cambia nada.
- i17. `skills/review/SKILL.md`: lo que se aplica lo arregla un implementador, con un test que falla primero y un commit `Arreglo N · `, y el principal lo junta como cualquier tarea. No vuelve a lanzar el revisor sobre los arreglos ni pasa la suite aparte.

## Decisiones

- 2026-12-01: `/atlas:review` es un comando aparte que la persona lanza al terminar la ejecución. Porque las fases las lanza la persona, y así puede mirar el resultado antes de revisar. Se descartó que la revisión fueran las últimas tareas del plan.
- 2026-11-30: el juez es el principal y los revisores son subagentes. Porque así no le llenan el contexto y no se aplica nada sin que alguien decida.
- 2026-12-02: al empezar se comprueba que todas las tareas tienen su commit `Tarea N · `, y solo entonces se apunta `phase: review`. Porque lo hecho sale de los commits (04), y si no puede empezar, la fase no debe cambiar.
- 2026-12-03: la revisión no pasa la suite. Porque cada commit de tarea y cada junta ya la pasaron, así que siguiendo el flujo no puede llegar en rojo, y los arreglos de la revisión la pasan en su commit y al juntarlos. Se descartó pasarla al empezar y al terminar la revisión. Lo propuso la persona.
- 2026-12-01: atlas no usa `/code-review`. Porque no acepta el diseño como contexto, tiene opciones que aplican o publican solas (`--fix`, `--comment`) y recuerda el último nivel usado; y lo que busca ya se cubre con los tests, las reglas del implementador y el principal. La persona puede lanzarlo a mano cuando quiera. Coste aceptado: lo que nadie pensó (un caso límite sin test) solo lo atrapa la casualidad o un bug claro que vea el revisor.
- 2026-12-02: `atlas:reviewer` se define aquí y usa Opus. Revisa la rama del trabajo frente a `main`, lee él mismo el diseño y `plan.md`, y solo informa de incumplimientos con prueba: de criterios, decisiones y del brief, de instrucciones que no están en el fichero que nombran (02), y punto por punto de "Para la revisión", que lee en `plan.md` como lista cerrada, porque es lo que el diseño pide y ningún test comprueba. Porque es la última puerta antes de cerrar y lo que juzga es si se ha entendido el diseño; un revisor al que se le pide encontrar problemas siempre encuentra algo; el diseño y el plan viajan con la rama, y la rama frente a `main` es exactamente lo que se ha hecho; y leer el fichero es la única forma de comprobar una instrucción sin lanzar el agente. No es un verificador de que el código funcione: eso lo hacen los tests; juzga si se cumple el diseño, que no se puede ejecutar.
- 2026-12-02: cuatro salidas por hallazgo: aplicar, descartar, preguntar o al backlog, que es abrir un issue con la etiqueta `atlas` con el sí de la persona (02). Porque hay cosas reales pero menores que no merecen arreglarse ahora y no deben perderse, y el backlog tiene un lector fijo, `/atlas:understand` (01). Se descartó llevarlas a la descripción del PR, donde nadie las vuelve a leer.
- 2026-12-02: los arreglos los hace un implementador, con commits `Arreglo N · `, en una sola pasada y sin volver a revisar. Porque el principal no toca código (04), con `Arreglo N` no se confunden con las tareas del plan, y volver a revisar cada arreglo lleva a un bucle sin fin.
- 2026-12-01: al terminar, la revisión apunta `review: hecha <fecha>` en `_work.yaml`, hace commit y sube la rama. Porque `/atlas:close` tiene que saber en cualquier ordenador que la revisión está hecha, y `_work.yaml` viaja con la rama.
- 2026-12-02: las conductas de esta parte son instrucciones de la skill y del revisor (02).
