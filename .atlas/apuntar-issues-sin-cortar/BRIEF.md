# Apuntar issues sin cortar el trabajo

Retoma #12

## Problema

Mientras trabaja con Claude, a la persona se le ocurren ideas o ve fallos que quiere guardar para más adelante. Unas veces son del proyecto en el que está y otras son de atlas. Hoy tiene que pedirle al agente principal que cree la issue, y eso llena su contexto de cosas que no tienen que ver con la tarea.

Quiere algo que funcione como `/btw`: escribir una frase, seguir con lo suyo y que la issue quede creada y bien redactada, sin que el agente principal intervenga. `/btw` no sirve tal cual porque no tiene herramientas y no puede crear la issue. Crearla a mano tampoco es lo que busca, porque para eso ya tiene la terminal: quiere que la redacte la IA con el contexto que tiene.

## Para quién

Para quien usa atlas en sus proyectos. Hoy es una sola persona, que trabaja en la app de escritorio.

## Hecho cuando

1. Con el agente principal a mitad de una tarea, en la app de escritorio, la persona apunta una idea y la issue se crea antes de que la tarea termine, sin cortarla.
2. El agente principal no recibe ni el borrador ni el texto de la issue. Como mucho, una línea corta que diga que se usó.
3. Lo apuntado para el proyecto acaba como issue en el repositorio del proyecto, con la etiqueta `atlas`, y la persona recibe el enlace. Lo apuntado sobre atlas acaba en el repositorio de atlas.
4. Ninguna issue llega al repositorio de atlas sin que la persona la haya visto y aceptado. Si no se le puede enseñar, no se crea.
5. Se prueba con cinco frases: una idea suelta sin relación con la conversación, una relacionada, una ambigua, un fallo de atlas y una idea para atlas. La persona entiende cada issue leyendo solo la issue, la de la idea suelta no menciona lo que se estaba haciendo, y la ambigua lleva sus dudas apuntadas.
6. Si la issue no se puede crear (sin red, `gh` sin sesión), la persona se entera y no pierde lo que escribió.

## Imprescindible / deseable

Imprescindible:

- Dos destinos separados: el backlog del proyecto y los avisos sobre atlas.
- Escribir y olvidarse: si la frase es ambigua no se le pregunta nada; las dudas quedan escritas en la issue.
- En el backlog del proyecto la issue se crea directamente. En la de atlas, la persona la ve antes y la acepta o la descarta.
- La redacta la IA, siguiendo unas directrices simples:
  1. Se entiende sin haber estado en la conversación.
  2. Dice qué pasa o qué se quiere.
  3. Usa la conversación solo si tiene que ver con la idea. De dónde sale y por qué importa se ponen si se saben; si no, no se rellenan.
  4. No se inventa nada: lo que no está claro queda como duda.
- Si es un fallo de atlas, además: qué se estaba haciendo (fase o comando, y versión de atlas), qué hizo atlas y qué se esperaba, con el mensaje exacto si lo hubo, y sin adivinar la causa, que se investiga después en el repositorio de atlas.
- La issue para atlas no lleva nombres, código ni datos del otro proyecto, porque el repositorio de atlas es público.

Deseable:

- Que ni siquiera la frase que escribe la persona llegue al contexto del agente principal.
- Que funcione igual en la terminal y en VS Code.

## Fuera

- Tener una conversación con la IA sobre la idea en ese momento. Las preguntas llegan cuando `/atlas:understand` retoma la issue.
- Medir cómo trabaja atlas (#14), los evals de las instrucciones (#8) y otros usos de los mods en atlas (#15).
- Reescribir las issues que ya existen.
- Las sesiones WSL de la app y `claude -p`.

## Restricciones conocidas

Comprobado el 2026-12-17 con un mod temporal, ya borrado. Un mod es código JavaScript que va dentro de un plugin y que Claude Code ejecuta:

- Un comando de un mod escrito a media tarea en la app espera a que termine el turno, aunque se registre con `immediate: true`. Además, su línea queda en el contexto del agente principal; lo que muestra o responde, no.
- Un campo de texto encima de donde se escribe sí responde a media tarea en la app, y al agente principal no le llegó nada.
- Un mod puede hacer una consulta aparte a la IA que ve la conversación. Esa consulta no tiene herramientas: no puede leer ficheros ni ejecutar `gh`. En la prueba tardó 2 segundos.
- El cuadro de pregunta con botones se ve en la app, también a media tarea. El panel lateral también se ve, pero si está pequeño la persona puede no darse cuenta.

De la documentación y del código:

- Una skill escrita a media tarea espera al final del turno, y su resultado vuelve a la conversación.
- Un mod se ejecuta con los permisos de la persona y sin aislamiento. No funciona en sesiones WSL.
- atlas es hoy bash y texto, y sus tests son de bats. Pide Claude Code 2.1.330 o posterior, y la API de los mods cambia a menudo.
- Las issues de atlas tienen hoy un formato fijo (Desde, Qué, Ahora no porque, Tiene sentido cuando), que escriben también `/atlas:design` y `/atlas:review` y que lee `/atlas:understand`.

## Supuestos sin comprobar

- Que un mod puede crear la issue con `gh`. La documentación dice que puede ejecutar programas, pero no se probó.
- Cómo se comporta en la terminal y en VS Code.
- Que la redacción sale bien en conversaciones largas y que su coste es asumible.
- Que la IA, desde otro proyecto, sabe lo suficiente de atlas para describir bien un fallo.

## Dudas que resolverá el diseño

- La persona propone que sea con comandos, `report-issue` para atlas y `backlog` para el proyecto: ¿es ese el camino, si en la app los comandos esperan al final del turno? ¿O un campo de texto, o las dos cosas?
- ¿Es un mod la forma de hacerlo?
- ¿Cómo se elige el destino si no es con dos comandos?
- ¿Cómo se enseña la issue de atlas antes de crearla: cuadro de pregunta o panel?
- ¿Qué información sobre atlas necesita la consulta para describir bien un fallo?
- ¿Cómo encajan las directrices con el formato fijo que ya tienen las issues?
- ¿Qué pasa con lo que escribió la persona si la creación falla?
- ¿Cómo se prueba esto en un proyecto cuyos tests son de bats?
