# Comandos para apuntar issues

Retoma #12

## Problema

Mientras trabaja con Claude, a la persona se le ocurren ideas o ve fallos que quiere guardar para más adelante. Unas veces son del proyecto en el que está y otras son de atlas. Hoy se lo pide al agente principal sin ninguna guía, así que cada issue sale como sale, y la conversación principal se llena de cosas que no tienen que ver con la tarea.

Quiere dos comandos que creen una buena issue siguiendo unas directrices: uno para el backlog del proyecto y otro para avisar a atlas. A veces la idea está clara y basta una frase; otras veces quiere entender algo antes, lo habla con el agente y después crea la issue sobre lo que han sacado en claro. Cuando no quiere ensuciar la conversación principal, hace un fork y apunta la issue desde ahí. Cuando termina, quiere quitar ese fork de la lista de sesiones sin tener que buscarlo.

## Para quién

Para quien usa atlas en sus proyectos. Hoy es una sola persona, que trabaja en la app de escritorio.

## Hecho cuando

1. En un proyecto preparado con atlas, el comando del backlog crea una issue en el repositorio del proyecto con la etiqueta `atlas` y deja el enlace en la conversación.
2. El comando de atlas crea la issue en el repositorio de atlas solo después de que la persona la haya visto y aceptado, y la issue no lleva nombres, código ni datos del otro proyecto.
3. Si la persona ha hablado antes de la idea, la issue recoge lo que se sacó en claro de esa conversación.
4. Se prueba con cinco frases: una idea suelta sin relación con la conversación, una relacionada, una ambigua, un fallo de atlas y una idea para atlas. La persona entiende cada issue leyendo solo la issue, la de la idea suelta no menciona lo que se estaba haciendo, y la ambigua lleva sus dudas apuntadas.
5. En la app de escritorio, cuando el comando se usa en un fork, al acabar el agente ofrece archivar esa sesión con un botón. En la sesión principal no lo ofrece.
6. Si la issue no se puede crear (sin red, `gh` sin sesión, falta la etiqueta), la persona ve el motivo y el borrador sigue en la conversación para volver a intentarlo.

## Imprescindible / deseable

Imprescindible:

- Dos comandos: uno para el backlog del proyecto y otro para avisar a atlas.
- La issue la redacta el agente, que puede investigar como en cualquier conversación (el código del proyecto y lo que haga falta) para que la issue sea correcta y no se invente nada.
- El comando no hace preguntas: si la frase es ambigua, las dudas quedan escritas en la issue. Si la persona quiere aclarar algo, lo habla antes de usar el comando.
- En el backlog del proyecto la issue se crea directamente. En la de atlas, la persona la ve antes y la acepta o la descarta.
- Las directrices de la issue:
  1. Se entiende sin haber estado en la conversación.
  2. Dice qué pasa o qué se quiere.
  3. Usa la conversación solo si tiene que ver con la idea. De dónde sale y por qué importa se ponen si se saben; si no, no se rellenan.
  4. No se inventa nada: lo que no está claro queda como duda.
- Si es un fallo de atlas, además: qué se estaba haciendo (fase o comando, y versión de atlas), qué hizo atlas y qué se esperaba, con el mensaje exacto si lo hubo, y sin dar la causa por segura.
- La issue para atlas no lleva nombres, código ni datos del otro proyecto, porque el repositorio de atlas es público.

Deseable:

- Que la sesión sepa por sí misma si es un fork, para ofrecer archivarla solo entonces.
- Que los comandos funcionen igual en la terminal y en VS Code. Archivar con un botón solo existe en la app.

## Fuera

- Hacer el fork por la persona: decide ella si lo hace o no.
- Que atlas cree issues sin pasar por un agente. Se probó con un mod (código que Claude Code ejecuta dentro del plugin) y funcionaba, pero se descartó porque no deja hablar de la idea antes de crearla.
- Medir cómo trabaja atlas (#14), los evals de las instrucciones (#8), otros usos de los mods (#15) y rehacer un brief a mitad del diseño (#16).
- Reescribir las issues que ya existen.

## Restricciones conocidas

- Una skill escrita a media tarea espera a que termine el turno, y lo que hace queda en la conversación donde se escribe.
- Las conversaciones laterales de la app (`/btw`, `Ctrl+;`) leen la conversación principal pero no tienen herramientas: no pueden investigar ni crear la issue. Comprobado por la persona el 2026-12-18.
- En la app, Claude puede archivar sesiones; pide confirmación salvo en los modos automático y sin permisos. Las sesiones archivadas no se borran y se pueden recuperar. En la terminal no existe ese botón.
- Las issues de atlas tienen hoy un formato fijo (Desde, Qué, Ahora no porque, Tiene sentido cuando), que escriben también `/atlas:design` y `/atlas:review` y que lee `/atlas:understand`.
- La etiqueta `atlas` la crea `/atlas:init` en cada proyecto; en el repositorio de atlas ya existe.
- Un test de atlas exige que haya exactamente siete skills.

## Supuestos sin comprobar

- Que la sesión puede saber si es un fork.
- Que, desde otro proyecto, el agente puede leer los ficheros de atlas instalados para describir bien un fallo.
- Que el agente separa bien lo que se habló sobre la idea de lo que se estaba haciendo antes.

## Dudas que resolverá el diseño

- La persona propone llamarlos `backlog` y `report-issue`: ¿son esos los nombres?
- ¿Cómo sabe la sesión que es un fork, y qué hace si no puede saberlo?
- ¿Cómo se enseña la issue de atlas antes de crearla?
- ¿Hasta dónde investiga el agente antes de redactar, para no tardar ni gastar de más?
- ¿Qué información sobre atlas necesita el agente para describir bien un fallo?
- ¿Cómo encajan las directrices con el formato fijo que ya tienen las issues?
- ¿Debe el comando avisar cuando se usa en la sesión principal, por si la persona quería hacer un fork?
