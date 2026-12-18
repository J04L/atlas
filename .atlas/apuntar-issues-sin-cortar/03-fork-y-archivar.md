---
depends_on: [01-los-dos-comandos]
---
# 03 · El fork y archivarlo

Un mod de atlas (código que Claude Code ejecuta dentro del plugin) intercepta los comandos de las dos skills de la 01. Quita la idea de la conversación principal, abre un fork con la herramienta de sesiones de la app de escritorio y pregunta a la persona dónde quiere verlo. El fork se desanida, hace el trabajo de la skill y, al acabar, ofrece archivarse. Donde la herramienta de la app no existe, el comando sigue como una skill normal en la propia sesión. Los ficheros y cómo se prueba el mod se deciden en la 04.

## Criterios
- c1. Dado el comando de una de las dos skills con una idea, en una sesión donde la herramienta de la app para abrir sesiones (`mcp__ccd_session__start_session`) responde, cuando el mod lo recibe, entonces llama a esa herramienta con `context: "fork"`, `initiation: "user_asked"` y un encargo que contiene la idea y la ruta del fichero de la skill, y deja seguir el comando con los argumentos sustituidos por un texto fijo que no contiene la idea.
  No puede: que la idea llegue a la conversación principal.
- c2. Dado el caso de c1, cuando el mod termina, entonces lo único que deja para el modelo es la nota fija "La persona ha apuntado una issue en otra sesión. No hace falta hacer nada.", y a la persona le enseña una línea gris que el modelo no lee.
  No puede: abrir un turno del agente principal.
- c3. Dado el caso de c1, cuando la sesión se ha abierto, entonces el mod pregunta a la persona con `$.ui.ask` y tres opciones en este orden: "Abrir en lugar de esta", "Abrir al lado" y "Seguir aquí". Con la primera llama a `mcp__ccd_window__open_session_in` con `target: "focus"`, con la segunda con `target: "split"`, y con la tercera o si se cierra el cuadro no hace nada más.
- c4. Dado el comando de una de las dos skills con una idea, cuando la herramienta de la app no existe o la llamada falla o se rechaza, entonces el mod deja seguir el comando con los argumentos originales, para que la skill trabaje en la propia sesión, y una línea gris dice que no se pudo abrir otra sesión.
- c5. Dado el comando de una de las dos skills sin texto, cuando el mod lo recibe, entonces no abre ninguna sesión, no deja nada para el modelo y una línea gris pide escribir la idea a continuación del comando.

## Instrucciones
- i1. Las dos skills: si el encargo dice que la sesión la abrió el mod de atlas, lo primero que hacen es desanidarse con la herramienta de la app para desanidar sesiones (`mcp__ccd_session_mgmt__detach_session`, con `"self"`), para que la sesión original no reciba nada al acabar cada turno. Si la herramienta no está o falla, siguen igual.
- i2. Las dos skills: si la conversación indica que la sesión es un fork (por el encargo del mod de atlas o por el aviso de fork que pone la app), al terminar, con la issue creada o con la de atlas descartada, ofrecen archivar la sesión con el botón de la app. No archivan sin que la persona lo pulse. No lo ofrecen si `gh` ha fallado, porque el borrador está en esa sesión. En la terminal, sin botón, no ofrecen nada.
- i3. Las dos skills: en un fork, el último mensaje solo lleva el enlace de la issue y, si toca, la oferta de archivar. La issue que la persona ve antes de aceptarla, en la de atlas, y el borrador cuando `gh` falla van en mensajes anteriores.
- i4. Las dos skills: sin aviso de fork ni encargo del mod, no ofrecen archivar.

## Decisiones
- 2026-12-18: el fork lo abre el mod en vez de la persona, aunque el brief lo dejaba fuera ("hacer el fork por la persona"). Las pruebas con la app de escritorio demostraron que se puede hacer sin que la idea entre en la conversación principal, que era lo que el brief quería proteger. Hacer el fork a mano antes de hablar sigue sirviendo, y las skills se comportan igual en él (i2).
- 2026-12-18: el mod quita la idea reescribiendo los argumentos del comando antes de dejarlo seguir, y no bloqueándolo. Se descartaron tres caminos probados: un hook de bash que bloquea el comando, que no deja ningún rastro pero enseña un aviso rojo de error; un fork lanzado desde la línea de comandos (`claude --bg --fork-session`), que no aparece ni en la app ni en `/resume`; y que el mod atrape un texto que no es un comando, que no sale en el autocompletado y también enseña el aviso rojo. Con este camino, al agente principal le llega el nombre del comando y la nota, sin la idea.
- 2026-12-18: el fork se desanida a sí mismo (i1) porque el mod solo puede hacer una llamada para abrirlo, y porque un fork anidado manda su último mensaje entero a la sesión original al acabar cada turno. La app permite que una sesión abierta por otra se desanide con `"self"`; probado.
- 2026-12-18: la pregunta de dónde ver la sesión usa el cuadro de pregunta, porque la persona lo prefirió al recuadro encima del cuadro de texto. "Abrir en lugar de esta" va primera porque es la opción que la persona quiere resaltar, y el cuadro no permite colores por opción; redibujar el cuadro entero se descartó por el código que añade para un detalle visual.
- 2026-12-18: el mod no avisa en la sesión principal de que convendría un fork, porque ya lo abre él; donde no puede, lo dice con la línea gris (c4).
- 2026-12-18: el mod intercepta el comando de cada skill, en lugar de registrar comandos propios, para que haya un solo nombre por comando y para que donde no hay app el comando siga siendo la skill. Que `command.run` se dispare para el comando de una skill no está probado (las pruebas usaron comandos registrados por el mod); es lo primero que comprueba el plan, y si no se dispara, el mod registra sus propios comandos con los nombres de la 04 y, sin la app, ejecuta la skill con `$.command.run`.
