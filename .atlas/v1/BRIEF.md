# atlas

<!-- 2026-12-01: reconstruido a partir de map.md y de la conversación del 2026-11-30, porque atlas no pasó por /atlas:understand. 2026-12-03: puesto al día con el diseño terminado y confirmado por la persona. -->

## Problema
La persona trabaja con Claude Code y ha probado flujos ya hechos. Superpowers le gusta en parte, pero tiene reglas que no le encajan (por ejemplo, la regla del 1 %). Everything Claude Code lo descarta casi entero. Los consejos de Anthropic son buenos, pero no forman un flujo. Hoy, para una feature, no tiene una forma de trabajar propia en la que entender, diseñar, planificar, ejecutar, revisar y cerrar encajen entre sí.

## Para quién
Una persona y un agente que trabajan como equipo de dos en Claude Code. La persona marca el ritmo y decide; el agente le lleva la contraria con argumentos cuando ve un problema. La persona trabaja desde dos ordenadores.

## Hecho cuando
- atlas se instala como plugin de Claude Code y aparecen sus siete comandos: `/atlas:init`, `/atlas:understand`, `/atlas:design`, `/atlas:plan`, `/atlas:review`, `/atlas:close` y `/atlas:debug`.
- La persona prepara un proyecto real con `/atlas:init` y lleva una feature de principio a fin, de `/atlas:understand` a `/atlas:close`, sin tener que salirse del flujo.
- La persona lleva un error real de `/atlas:debug` a `/atlas:close` de la misma forma.

## Imprescindible / deseable
- Imprescindible: las fases de entender, diseñar, planificar y ejecutar, revisar y cerrar, cada una lanzada por la persona.
- Imprescindible: el diseño parte por parte, con criterios que el plan convierte en tests e instrucciones que van al texto de las skills y los agentes.
- Imprescindible: poder partir de un error que trae la persona, no solo de una feature nueva.
- Imprescindible: que el trabajo de una feature viaje entre los dos ordenadores de la persona.
- Deseable: que otras personas puedan instalarlo y usarlo.

## Fuera
- Seguir de forma automática a Superpowers, ECC o Anthropic (la "distribución reactiva" está abandonada).
- Copiar texto de esos proyectos: se toman ideas y se reescriben.
- Equipos de más de una persona.

## Restricciones conocidas
- Es un plugin de Claude Code: solo puede usar lo que Claude Code ofrece (skills, agentes, hooks, permisos, plan mode).
- De los proyectos de terceros no se citan más de 15 palabras seguidas.

## Supuestos (sin comprobar)
- Una skill puede entrar en plan mode con `EnterPlanMode`. (Comprobado el 2026-12-02 en Claude Code 2.1.330: sí, 03.)
- `/code-review` acepta contexto extra (por ejemplo, el diseño). (Ya no hace falta: atlas no usa `/code-review`, 05.)
- Un tipo de agente propio puede precargar skills. (Ya no hace falta: ningún agente de atlas precarga skills, 08 y 09.)

## Dudas que resolverá el diseño
- Cómo se ejecuta el plan: qué agentes, qué modelos y qué va en paralelo (04).
- Cuándo se puede dar por cerrada una feature (06).
