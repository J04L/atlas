---
depends_on: [01-los-dos-comandos]
---
# 02 · El texto de la issue

Cómo redacta el agente la issue que propone (01): un formato, el mismo que ya usa atlas para su backlog, y unas directrices para rellenarlo. Las directrices hablan de los campos de la issue y no de cómo llegó la idea, para que las entienda un agente de cualquier proyecto. Un fallo de atlas tiene además sus propias reglas, porque se investiga en otro repositorio, público. El formato se define en un solo sitio, `skills/design/formats.md`, y las instrucciones de los dos comandos (`protocols/atlas-backlog.md` y `protocols/atlas-report.md`, 04) lo siguen.

## Instrucciones
- i1. `skills/design/formats.md`, sección de la issue del backlog: es la única definición del formato de las issues de atlas, en inglés como el resto del fichero. Campos, en este orden: "What" (obligatorio), "From", "Not now, because", "Makes sense when" y "Questions" (estos cuatro solo si hay algo que poner). El título dice en pocas palabras qué es. El texto de la issue, nombres de los campos incluidos, va en el idioma de la persona.
- i2. `protocols/atlas-backlog.md` y `protocols/atlas-report.md`: el agente redacta la issue con el formato de i1 y estas directrices:
  1. El título dice en pocas palabras qué es.
  2. La issue se entiende sin haber estado en la conversación.
  3. "What" dice qué pasa o qué se quiere. Si en la conversación se aclaró algo sobre ello, lo incluye: qué se comprobó, qué se descartó y por qué. Si el agente investigó, dice qué miró y dónde.
  4. "From" dice en qué tarea surgió la idea, solo si surgió de ella; si no tiene que ver con lo que se estaba haciendo, no se pone. "Not now, because" y "Makes sense when" se ponen solo si se saben.
  5. "Questions" recoge lo que no está claro, escrito como preguntas concretas: lo que falta por decidir, lo que se cree pero no se ha comprobado y cualquier solución propuesta. Solo aparece si hay alguna.
- i3. `protocols/atlas-report.md`, cuando la issue es un fallo de atlas: "From" es obligatorio y dice qué se estaba haciendo (el comando o la fase de atlas) y la versión de atlas instalada. "What" dice qué hizo atlas y qué se esperaba, con el mensaje exacto si lo hubo. La causa va siempre en "Questions", porque se investiga en el repositorio de atlas. Si la issue es una idea para atlas y no un fallo, valen solo las directrices de i2.
- i4. `protocols/atlas-report.md`: la issue no lleva nada del otro proyecto: ni nombres del proyecto, de la empresa o de personas, ni rutas, ficheros o ramas, ni código, contenido o datos, ni claves, tokens o direcciones de servidores. Lo que haga falta se cuenta de forma general ("un proyecto con dos lenguajes", `<ruta del proyecto>` dentro de un mensaje copiado). Los nombres de atlas (comandos, fases, hooks, ficheros de atlas) van tal cual.
- i5. `protocols/atlas-report.md`: para usar bien los nombres de atlas, el agente puede leer los ficheros de atlas instalados (los de la carpeta del plugin), sin cambiar nada.

## Decisiones
- 2026-12-18: las issues de los dos comandos usan el mismo formato que el resto del backlog de atlas, con "What" obligatorio, los demás campos opcionales y un campo nuevo, "Questions", porque así `/atlas:understand` las lee todas igual. Se descartó un formato libre solo para estos comandos, porque habría dos formas de issue en el mismo backlog. Ningún script ni test lee los campos; solo agentes.
- 2026-12-18: el título importa más que el resto, porque `/atlas:understand` y `/atlas:debug` eligen qué issues leer solo por el título; con uno vago, la issue no se ofrece nunca.
- 2026-12-18: cada directriz habla de un campo de la issue y no de momentos de la conversación ("antes del comando", "el trabajo de antes"), porque un agente de otro proyecto no sabría a qué momentos se refiere. Una directriz sobre cuándo usar la conversación se repartió entre "What" y "From", y otra sobre separar lo comprobado de lo supuesto entre "What" (lo que se sabe) y "Questions" (lo demás, como preguntas).
- 2026-12-18: "From", "Not now, because" y "Makes sense when" se ponen solo si se saben, porque `/atlas:understand` los usa para decidir si una issue entra, se descarta o espera, y un motivo inventado le haría decidir mal. Una idea que surgió sin relación con la tarea no lleva "From", para que no parezca ligada a ella.
- 2026-12-18: el texto de la issue va en el idioma de la persona, también en el repositorio de atlas, como ya decía `formats.md`. Se descartaron todo en inglés y el backlog en el idioma de la persona con las de atlas en inglés: la persona prefiere leer todas sus issues en su idioma.
- 2026-12-18: "What" pasa a ser el primer campo, antes de "From", porque es el único obligatorio y lo que más ayuda a decidir si una issue tiene que ver con lo que se va a hacer. Hasta ahora `formats.md` y review ponían primero el origen.
- 2026-12-18: el formato se define solo en `formats.md` y en inglés, porque hoy está escrito también en `skills/review/SKILL.md`, en español y con nombres de campo distintos (`Ahora no, porque:` frente a `Not now, because:`). Qué cambia en review y en design se decide en la 04.
- 2026-12-18: en un fallo de atlas la causa va siempre como pregunta, porque el agente que redacta está en otro proyecto, sin el código de atlas delante, y una causa dada por segura mandaría a investigar en la dirección equivocada.
- 2026-12-18: la regla de no sacar nada del otro proyecto (i4) es la primera de atlas sobre privacidad; atlas no tenía ninguna. La segunda barrera es que la persona ve la issue entera antes de aceptarla (01 i8).
