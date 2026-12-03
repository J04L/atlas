---
depends_on: [01-understand]
---
# 02 · design

`/atlas:design` convierte el `BRIEF.md` en un diseño hecho parte por parte. Persona y agente principal trabajan una parte a la vez. Para cada parte, `atlas:explorer` investiga, el principal trae un borrador y se discute. Con el visto bueno de la persona la parte se escribe como borrador, y se cierra cuando `atlas:design-checker` no encuentra choques con lo ya cerrado. Con todas las partes cerradas, uno o varios `atlas:design-reviewer` revisan el diseño entero antes del plan.

Lo lee sobre todo el agente que escribe el plan (03): los criterios de cada parte se convierten en tests, y las instrucciones en el texto de las skills o los agentes que las llevan. También lo leen la persona, para ver el conjunto, y el agente que retoma el diseño otro día. Los implementadores que ejecutan las tareas no lo leen: el principal les escribe el encargo con sus palabras, con lo decidido que toca cada tarea (04).

## Carpeta del diseño

Vive en el repo, en la rama del trabajo (`atlas/<tema>`), en la carpeta `.atlas/<tema>/`, y se versiona con commits como el código. Nunca llega a `main`: `/atlas:close` hace el merge dejando fuera la carpeta (06), así que el último commit de la rama la conserva. La carpeta y la rama las crea `/atlas:understand` (01), o `/atlas:debug` (09) cuando se parte de un error.

| Fichero | Qué es | Quién lo escribe |
|---|---|---|
| `BRIEF.md` | El brief: problema, para quién, hecho cuando, imprescindible / deseable, fuera, restricciones conocidas, supuestos sin comprobar, dudas que resolverá el diseño y, si la hay, una línea "Retoma" con los issues del backlog que entran (01). Si sale de `/atlas:debug`, además "Cómo se reproduce" y "Causa" | `/atlas:understand` (01) o `/atlas:debug` (09) |
| `_work.yaml` | El esqueleto: la fase actual (`phase`), por cada parte su estado, una línea de qué es y, si está reabierta, el motivo con fecha. Al terminar la revisión final del diseño, `design_review: hecha <fecha>`; durante la ejecución, `run` (04), y al terminar la revisión, `review` (05). Es provisional: si al diseñar se ve que no encaja, se cambia | el principal |
| `NN-parte.md` | Una parte. Se crean todas, vacías, al aprobar el esqueleto | el principal |
| `plan.md` | Copia del plan aprobado | un hook, al aprobar (03) |

```yaml
phase: design
parts:
  02-design:
    status: reopened
    what: "Dibujar el diseño parte por parte"
    reason: "2026-12-01: <por qué se reabre>"
```

**La fase** (`phase`) es una de `understand`, `design`, `plan`, `execute`, `review` o `close`. La apunta cada fase al empezar, y el hook de fase (07) la usa para recordarle al principal dónde está tras abrir una sesión o compactar.

**Commits y push.** Todo lo de la carpeta se guarda con un commit en estos momentos, y después se sube la rama `atlas/<tema>`, así que el otro ordenador siempre está al día:
- al confirmar el brief (01), también el de `/atlas:debug` (09);
- al cerrar o reabrir una parte (02), y al terminar la revisión final, con `design_review`;
- al aprobar el plan, con `plan.md` (03);
- al terminar cada tarea, al juntarla y al apuntar algo en `run` (04);
- al terminar la revisión (05);
- al empezar el cierre, con `phase: close` (06).

El hook de aprobación no pregunta al subir la rama `atlas/<tema>`: solo pregunta lo que va a la rama principal (07). Si Claude Code pide permiso para un `git push` depende del modo de permisos de la persona, no de atlas.

## Formato de una parte

```markdown
---
depends_on: [01-otra-parte]
---
# NN · Nombre

Qué hace, en dos o tres frases.

## Criterios
- c1. Dado <situación>, cuando <acción>, entonces <resultado>.
  No debe: <lo que no puede pasar>.

## Instrucciones
- i1. `<fichero>`: <lo que dice ese texto, también lo que el agente no debe hacer>.

## Decisiones
- AAAA-MM-DD: <decisión>, porque <motivo>.

## Apuntes (sin decidir)
- AAAA-MM-DD, desde <parte>: <lo que se vio y conviene tener en cuenta>.
```

Solo se apuntan las decisiones que alguien desharía sin querer por no saber el porqué.

**Las decisiones están siempre al día.** Cada parte tiene solo las decisiones que valen ahora. Cuando entra una nueva, el principal busca las que toca, del todo o en parte, en esa parte y en las demás, y las junta en una sola que dice lo que vale ahora, con su porqué. La fecha es la del último cambio. Si lo que se deja importa, porque alguien podría volver a esa idea sin saber que ya falló, la decisión lo dice en una frase: "se descartó X, porque Y". El texto anterior queda en el historial de git.

Así, quien lee una parte no tiene que juntar de cabeza varias decisiones para saber lo que vale, y una decisión leída sola nunca da una idea falsa. Ejemplo: en vez de tres decisiones seguidas ("hay un registro `_run.yaml`", "corrige: queda fuera de git", "corrige: no hay registro"), queda una: "no hay registro aparte: lo hecho sale de los commits `Tarea N · `. Se descartó un `_run.yaml`, porque…".

**Criterios e instrucciones.** Son dos cosas distintas, y cada una se comprueba de una forma:
- Un **criterio** es un resultado que un test comprueba sin pasar por un modelo: lo que hace el código, un script o un hook. Ejemplo: "dado un commit con los tests en rojo, el hook lo bloquea". Un test rompe un test, intenta el commit y mira si se bloquea.
- Una **instrucción** es algo que tiene que hacer un agente y que solo se consigue escribiéndolo en su texto: una skill, la definición de un agente o un protocolo. Dice en qué fichero va (o en cuáles) y qué dice ese texto, también lo que el agente no debe hacer. Ejemplo: "`protocols/execute.md`: el principal no toca el código; todo cambio de código lo hace un implementador".

La pregunta para separarlos es: **¿lo garantiza código que un test puede ejecutar, o depende de lo que decida el modelo al leer un texto?** Si es lo primero, es un criterio. Si es lo segundo, es una instrucción, aunque su resultado se vea después (un commit, un mensaje). Una regla que no admite excepciones se lleva a un hook, y entonces el hook tiene su criterio; la skill puede llevar además la instrucción que explica el porqué.

El plan cubre cada criterio con tests, y cada instrucción con la tarea que escribe el fichero que nombra (03). El revisor comprueba que ese fichero la dice (05). La sección "Instrucciones" solo existe en las partes de un proyecto que tiene textos para un agente; en la mayoría de proyectos no hay.

**Apuntes.** Cuando, trabajando una parte, sale algo que sirve para otra, el principal lo apunta en la sección de apuntes de esa otra parte y se lo dice a la persona en una línea ("apuntado en 07"). Un apunte no es definitivo, pero sí es algo que creemos que se va a aplicar. Al empezar una parte, lo primero es repasar sus apuntes con la persona: cada uno se convierte en criterio, instrucción o decisión, o se descarta. Una parte en `draft` o `closed` no tiene apuntes.

Si lo que sale es para una parte `closed`, no se apunta: la parte pasa por el ciclo corto (`reopened` → `draft` → checker → `closed`), aunque lo nuevo no choque con nada.

## El backlog

Lo que sale y no se va a hacer en esta feature, pero no se quiere perder ("esto ahora no, pero algún día"), se abre como **issue de GitHub** en el repo del proyecto, con la etiqueta `atlas`. No queda en ningún fichero, así que `main` sigue limpio y el backlog sobrevive a las features. Lo escriben el diseño (02) y la revisión (05), siempre con el sí de la persona. Lo lee `/atlas:understand` (01) al empezar cada feature, y ahí cada issue se retoma o se cierra.

```
Título:  Tests por zona en proyectos con dos lenguajes
Cuerpo:  Desde: 07 del diseño de atlas (2026-12-01).
         Qué: un comando de tests para web/ y otro para api/.
         Ahora no, porque: ningún proyecto lo necesita todavía.
         Tiene sentido cuando: un proyecto tenga web y api con tests distintos.
```

Cada issue dice de dónde sale, qué es, por qué no ahora y cuándo tendría sentido.

## Ciclo de una parte

`pending` → `in_progress` → `draft` → `closed`. Una parte cerrada puede pasar a `reopened`.

- `in_progress`: se investiga y se discute.
- `draft`: la persona ha dado el visto bueno y el fichero está escrito.
- `closed`: el checker no ha encontrado choques.
- `reopened`: algo nuevo la contradice; en `_work.yaml` queda el motivo con fecha.

## Agentes

**`atlas:explorer`** investiga una parte en el código. Usa Sonnet.
- Encargo (va en la descripción del agente, que es lo que lee el principal): preguntas concretas y numeradas y, si hace falta, qué cuenta como "parecido" en este caso.
- Vuelta: por cada pregunta, la respuesta con su prueba (fichero:línea) o "sin respuesta" con el motivo; los ficheros relevantes, con una línea de por qué; los límites encontrados, cada uno con su prueba. Un límite es un hecho del código o del entorno que, si el diseño lo ignora, hace que falle o que haya que rehacerlo. Ejemplo: el proxy corta las respuestas de más de 30 s.
- El principal puede seguir preguntándole (SendMessage) en vez de lanzar otro.

**Los criterios y las instrucciones se numeran** (c1, c2… e i1, i2…) dentro de cada parte, y el número no cambia nunca: uno nuevo coge el siguiente número libre de su lista, y uno que se quita se queda en ella como `c3. (quitado AAAA-MM-DD: motivo)`. Un criterio que resulta ser una instrucción se quita así y dice adónde pasa (`pasa a i3`). El plan los cita como `02 c3` o `04 i2` (03).

**`atlas:design-checker`** busca contradicciones de una parte en `draft`. Usa Opus con esfuerzo alto: es la mirada que más pesa sobre el diseño.
- El principal le dice qué parte revisar y en qué carpeta. Si lo reutiliza, le dice también qué ha cambiado desde la última vez.
- Lee por su cuenta `BRIEF.md`, `_work.yaml`, las partes `closed`, los apuntes de las partes `pending` y la parte en `draft`.
- Contradicción: un criterio, instrucción o decisión de la parte nueva que no se puede cumplir sin romper un criterio, instrucción o decisión de una parte cerrada o del brief. También cuentan dos decisiones que se contradicen del todo o en parte, aunque una diga que corrige a la otra: deberían estar juntas en una. Las tensiones, las mejoras y el estilo no cuentan.
- Vuelta: solo los choques. De cada uno, dónde está cada lado y, sobre todo, la explicación de por qué no pueden ser verdad los dos a la vez. "Sin choques" es la respuesta normal.
- Aparte, los avisos: un apunte de una parte `pending` que contradice a la parte nueva. Un aviso no impide cerrar. El principal se lo cuenta a la persona y, si no se descarta el apunte, añade debajo de él con qué choca y por qué, para que quien empiece esa parte lo encuentre.
- No propone arreglos.
- Se reutiliza durante la sesión; otro día se lanza uno nuevo.

## La revisión final

El checker mira una parte contra lo ya cerrado. Lo que solo se ve con el diseño entero (un flujo que se rompe al pasar de una fase a otra, algo que Claude Code no permite, una conducta que nadie escribió) lo busca una revisión final, cuando se cierra la última parte y antes de decir que el diseño está listo para `/atlas:plan`.

1. **El principal propone a la persona cuántos revisores y qué ángulos**, según el tamaño del diseño. Con varias partes, los cuatro ángulos; en un diseño de una o dos partes, basta con uno o dos. La persona decide.
2. **Los lanza a la vez**, un `atlas:design-reviewer` por ángulo:
   - **Coherencia**: choques entre partes, mirando el diseño entero y no una parte contra las cerradas, y decisiones que dicen cosas distintas sobre lo mismo y no están juntas.
   - **Viabilidad**: lo que el diseño da por hecho de Claude Code, de git o de las herramientas del proyecto. Puede probarlo en `.atlas/tmp/`.
   - **Recorrido**: historias concretas de principio a fin ("la persona trae un error, cambia de ordenador a mitad de la ejecución…"), siguiendo el diseño paso a paso hasta donde se rompe.
   - **Criterios e instrucciones**: si cada uno está bien clasificado, qué conductas importantes del cuerpo no tienen ni criterio ni instrucción, y cuáles están mal formados.
3. **Comprueba cada hallazgo** antes de contarlo, y los separa en graves (rompen el flujo), medios y menores.
4. **Se los cuenta a la persona de pocos en pocos**, cada uno con el contexto que hace falta para entenderlo, un ejemplo concreto, por qué es un problema y lo que propone. No suelta la lista entera de golpe.
5. Lo que se decide aplicar pasa por el ciclo corto (`reopened` → `draft` → checker → `closed`); lo que no se hace ahora, al backlog. Las decisiones y lo aplicado se apuntan con fecha, como siempre.
6. Es **una sola ronda**: volver a cerrar las partes que se reabren por sus hallazgos no la repite. Si la persona quiere otra, la pide. Al terminar, el principal apunta `design_review: hecha <fecha>` en `_work.yaml`, hace commit, sube la rama y dice que el diseño está listo para `/atlas:plan`. Si se retoma un diseño con todas las partes cerradas y sin `design_review`, falta la revisión final, y es lo siguiente.

**`atlas:design-reviewer`** revisa el diseño entero desde un ángulo. Usa Opus con esfuerzo alto.
- El principal le dice la carpeta del diseño y su ángulo, con lo que debe mirar en especial si hace falta.
- Lee por su cuenta `BRIEF.md`, `_work.yaml` y todas las partes.
- La consigna es no dar falsos positivos: comprobar cada hallazgo en todas las partes, mirar que no lo resuelva otra decisión del diseño, dar un caso concreto con fichero:línea y marcarlo como "duda" si no está seguro. Si le falta saber algo, no lo supone: lo pone como pregunta en su vuelta.
- Solo lee el diseño: no lo edita. Sus pruebas van en `.atlas/tmp/` y las borra al terminar.
- Vuelta: los hallazgos separados en graves, medios y menores, cada uno con su prueba, el caso y, si la ve, una dirección corta para arreglarlo; y lo que da por bueno. Las preferencias de estilo no cuentan.

## Criterios

Todo lo de esta parte lo hace el agente al leer su texto, así que sus antiguos criterios son instrucciones (2026-12-02).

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
- c12. (quitado 2026-12-02: pasa a i12.)
- c13. (quitado 2026-12-02: pasa a i13.)
- c14. (quitado 2026-12-02: pasa a i14.)
- c15. (quitado 2026-12-02: pasa a i15.)

## Instrucciones

- i1. `skills/design/SKILL.md`: si no hay `BRIEF.md`, o le faltan Problema, Hecho cuando o Fuera, o Hecho cuando solo tiene adjetivos sin medida ("rápido", "fácil"), dice qué falta y no empieza. No rellena el hueco suponiendo lo que la persona quiere.
- i2. `skills/design/SKILL.md`: con un brief completo y ningún diseño empezado, propone un esqueleto provisional de partes y la primera que trabajar, la que más condiciona a las demás. Cuando la persona lo aprueba, escribe `_work.yaml`, crea vacíos los ficheros de todas las partes y reparte cada punto de "Dudas que resolverá el diseño" como apunte en la parte a la que toca. No diseña varias partes a la vez ni modifica `BRIEF.md`.
- i3. `skills/design/SKILL.md`: lo que sale para otra parte `pending` se apunta en sus apuntes con fecha y origen, y se le dice a la persona en una línea. No se deja solo en la conversación ni se escribe como decisión.
- i4. `skills/design/SKILL.md`: lo que no se hará en esta feature pero no se quiere perder, con el sí de la persona, se abre como issue con la etiqueta `atlas` que dice de dónde sale, qué es, por qué no ahora y cuándo tendría sentido. No se deja como apunte ni como decisión, ni se abre el issue sin el sí.
- i5. `skills/design/SKILL.md`: al pasar una parte con apuntes a `in_progress`, se repasan con la persona y cada uno se convierte en criterio, instrucción o decisión, o se descarta. Una parte no pasa a `draft` con apuntes sin repasar.
- i6. `skills/design/SKILL.md`: lo nuevo para una parte `closed`, aunque no choque, se añade con el ciclo corto: `reopened` con su motivo, el cambio, `draft` y el checker. Nunca directamente en la parte cerrada.
- i7. `skills/design/SKILL.md`: para saber cómo es el código, el principal lanza `atlas:explorer` con preguntas numeradas. No lee el código él mismo para investigar la parte.
- i8. `skills/design/SKILL.md`: en una bifurcación (caminos que llevan a diseños distintos y serían caros de cambiar después), presenta 2 o 3 caminos reales, lo que cuesta cada uno y cuál recomienda y por qué, y la persona elige. No inventa alternativas cuando solo hay un camino razonable.
- i9. `skills/design/SKILL.md`: si ve un problema en lo que propone la persona, lo dice con su argumento antes de escribir nada. No escribe lo que ha dicho la persona sin más.
- i10. `skills/design/SKILL.md`: con el visto bueno de la persona, escribe `NN-parte.md`, la marca `draft` y lanza (o reutiliza) `atlas:design-checker`. No la marca `closed` sin pasar por el checker.
- i11. `skills/design/SKILL.md`: si el checker devuelve "sin choques", marca la parte `closed` sin volver a escribir el fichero.
- i12. `skills/design/SKILL.md`: si el checker devuelve un choque, comprueba las dos referencias, se lo cuenta a la persona y propone reabrir la parte vieja o cambiar la nueva; si se reabre, la vieja pasa a `reopened` con su motivo y fecha. No cambia una parte cerrada sin que la persona lo decida.
- i13. `skills/design/SKILL.md`: un aviso del checker sobre un apunte de una parte `pending` se le cuenta a la persona y, si el apunte no se descarta, se escribe debajo con qué choca y por qué. Un aviso no impide cerrar la parte.
- i14. `skills/design/SKILL.md`: con un diseño a medias, lee `BRIEF.md` y `_work.yaml` y sigue por la parte en `draft`, `reopened` o `in_progress`. No rehace partes `closed`.
- i15. (quitado 2026-12-03: entre cerrar la última parte y decir que está listo va la revisión final; pasa a i20 e i21.)
- i16. `skills/design/SKILL.md`: al empezar apunta `phase: design`, y al cerrar o reabrir una parte hace commit de la carpeta y sube la rama `atlas/<tema>`.
- i17. (quitado 2026-12-03: decía que una decisión vieja se corrige con otra nueva; pasa a i23, con las decisiones siempre al día.)
- i18. `agents/explorer.md`: devuelve, por cada pregunta, la respuesta con su prueba (fichero:línea) o "sin respuesta" con el motivo; los ficheros relevantes, con una línea de por qué; y los límites encontrados, cada uno con su prueba.
- i19. `agents/design-checker.md`: lee por su cuenta `BRIEF.md`, `_work.yaml`, las partes `closed`, los apuntes de las `pending` y la parte en `draft`. Un choque es un criterio, instrucción o decisión de la parte nueva que no se puede cumplir sin romper un criterio, instrucción o decisión de una parte cerrada o del brief. Devuelve solo los choques, cada uno con dónde está cada lado y por qué no pueden ser verdad los dos a la vez, y aparte los avisos sobre apuntes. "Sin choques" es la respuesta normal. Las tensiones, las mejoras y el estilo no cuentan, y no propone arreglos.
- i20. `skills/design/SKILL.md`: cuando se cierra la última parte por primera vez, el principal propone a la persona cuántos `atlas:design-reviewer` lanzar y con qué ángulos (coherencia, viabilidad, recorrido, criterios e instrucciones), según el tamaño del diseño, y con su sí los lanza a la vez.
- i21. `skills/design/SKILL.md`: de la revisión final, el principal comprueba cada hallazgo, los separa en graves, medios y menores y se los cuenta a la persona de pocos en pocos, cada uno con su contexto, un ejemplo, por qué es un problema y su propuesta; lo que se aplica pasa por el ciclo corto. Es una sola ronda salvo que la persona pida otra: volver a cerrar las partes que se reabren por sus hallazgos no la repite. Al terminar dice que el diseño está listo para `/atlas:plan`. No suelta la lista entera de golpe ni lanza el plan.
- i22. `agents/design-reviewer.md`: revisa el diseño entero desde el ángulo del encargo; comprueba cada hallazgo en todas las partes, mira que no lo resuelva otra decisión del diseño, da un caso concreto con fichero:línea y marca "duda" si no está seguro; lo que no sabe lo pone como pregunta en su vuelta, en lugar de suponerlo. No edita el diseño; sus pruebas van en `.atlas/tmp/` y las borra al terminar. Devuelve los hallazgos por gravedad, con su prueba, el caso y una dirección corta si la ve, y lo que da por bueno.
- i23. `skills/design/SKILL.md`: las partes siguen el formato de esta parte: lo que comprueba un test va en "Criterios" y lo que tiene que decir un texto para un agente va en "Instrucciones", con la pregunta de arriba para separarlos; los números de criterios e instrucciones no se reutilizan; las decisiones llevan fecha y porqué y están siempre al día: al escribir una, el principal busca las que toca, del todo o en parte, y las junta en una sola que dice lo que vale ahora, con "se descartó X, porque Y" cuando importa; una parte en `draft` o `closed` no tiene apuntes.
- i24. `agents/design-checker.md`: marca también como choque dos decisiones que se contradicen del todo o en parte, en la misma parte o en dos, aunque una diga que corrige a la otra.
- i25. `skills/design/SKILL.md`: al terminar la revisión final, apunta `design_review: hecha <fecha>` en `_work.yaml`, hace commit y sube la rama. Al retomar un diseño con todas las partes `closed` y sin `design_review`, lo siguiente es la revisión final.

## Decisiones

- 2026-12-01: no hay arranque defensivo; en su lugar, al empezar se comprueba el `BRIEF.md`. Porque "intenta notar si nos entendemos" no es algo que un agente pueda comprobar, y un brief con campos fijos sí.
- 2026-12-03: el fichero de lo entendido es un brief (`BRIEF.md`), sin sección de solución. Lo escribe `/atlas:understand` o, si se parte de un error, `/atlas:debug` (09), con dos secciones más: "Cómo se reproduce" y "Causa". Al aprobar el esqueleto, las dudas del brief se reparten como apuntes, y el brief no se vuelve a tocar. Porque describe el problema y casi nunca cambia mientras se diseña; una solución en el brief cierra caminos antes de investigar; quien diseña un arreglo necesita saber cómo se reproduce el error y qué lo causa; y así nadie tiene que mantener el brief: la duda sigue el camino de los apuntes y en el brief queda lo que dijo la persona.
- 2026-12-01: el diseño vive en la rama del trabajo, dentro del repo (`.atlas/<tema>/`), versionado, y nunca llega a `main`: el merge de `/atlas:close` lo deja fuera (06), y el último commit de la rama lo conserva. Porque la persona quiere la rama principal limpia y que nadie lea diseños viejos en el futuro, y así no crece una carpeta enorme; además, el diseño viaja entre los dos ordenadores, quien revisa un PR lo ve y sigue ahí si hay que corregir tras los comentarios. Se descartó guardarlo fuera del proyecto (`${CLAUDE_PLUGIN_DATA}/designs/`), porque no viajaba entre ordenadores; y quitarlo con un commit de la rama justo antes del merge, porque la rama perdería el diseño. Si la rama se fusionara sin `/atlas:close`, el diseño acabaría en `main`: por eso el merge lo hace siempre `/atlas:close`.
- 2026-12-02: no hay `map.md`. `BRIEF.md` hace de brief del diseño y `_work.yaml` de esqueleto, con la fase actual (`phase`), el estado de cada parte y, durante la ejecución, lo que no sale de los commits (`run`, 04). Porque un mapa con "qué se construye" repetía el brief, y sus decisiones generales estaban duplicadas en las partes, el checker no las veía y casi todas tenían una parte que era la suya; la fase es lo que necesita saber el principal al abrir una sesión o tras compactar, y `_work.yaml` viaja con la rama. Se descartó un registro aparte de la ejecución, `_run.yaml` (04).
- 2026-12-01: todas las partes se crean al aprobar el esqueleto, y lo que sale para otra parte se apunta en ella en el momento. Porque al hablar de un tema se llega a conclusiones de otros, y si no tienen sitio acaban en un cajón general o se pierden.
- 2026-12-01: cada parte se investiga siempre con `atlas:explorer`, con formato de vuelta fijo. Porque "investiga aparte si da mucho ruido" no se podía definir, y un formato fijo es lo que un agente sigue bien.
- 2026-12-01: 2-3 enfoques solo cuando hay una bifurcación. Porque un agente al que se le piden alternativas siempre las inventa.
- 2026-12-03: las contradicciones las busca `atlas:design-checker`, no el principal, con Opus y esfuerzo alto, y solo hace eso: si cada punto está bien clasificado como criterio o instrucción lo mira la revisión final. Porque no lee las partes con los ojos de quien las escribió (que ahorre contexto es secundario), la persona pidió Opus porque es la revisión que decide si el diseño se sostiene, y la clasificación se ve mejor mirando el diseño entero. Se descartó un modelo barato. Que la persona pueda elegir el modelo de cada agente va al backlog.
- 2026-12-01: la parte se escribe como `draft` antes de pasar por el checker, y no se le pega en el mensaje. Porque así el checker revisa el texto exacto que se guarda: si el principal se lo resume, puede esconder el choque. Además, el borrador sobrevive si se retoma otro día.
- 2026-12-01: el checker mira los apuntes de las partes pendientes y avisa si chocan, sin impedir el cierre. Porque un apunte es algo que creemos que se aplicará, y quien empiece esa parte no debe encontrarse con uno que contradice lo cerrado sin saberlo; pero todavía no es una decisión.
- 2026-12-01: una parte cerrada solo cambia pasando por el ciclo corto, aunque lo nuevo no choque. Porque una parte cerrada nunca cambia en silencio.
- 2026-12-03: al cerrar la última parte, antes del plan, hay una revisión final con uno o varios `atlas:design-reviewer` (Opus, esfuerzo alto), cada uno desde un ángulo: coherencia, viabilidad, recorrido y criterios e instrucciones. El principal propone cuántos según el tamaño, comprueba los hallazgos y se los cuenta a la persona de pocos en pocos, con contexto y ejemplos. Es una sola ronda, salvo que la persona pida otra, y al terminar se apunta `design_review: hecha <fecha>` en `_work.yaml`, para que al retomar se sepa si falta y `/atlas:plan` no empiece sin ella. Porque el checker mira una parte contra lo cerrado, y en este mismo diseño dos rondas de revisores encontraron problemas graves que ninguna parte por separado dejaba ver (un flujo que se rompía entre fases, un filtro de hooks que no funcionaba, conductas sin cubrir). Lo pidió la persona, a quien le gustó cómo funcionó; y que se cuente de pocos en pocos, con el contexto, un ejemplo, por qué es un problema y la propuesta, sale de cuando recibió la lista entera de golpe y no la pudo seguir, y de cómo pidió después que se le explicara. Se descartó ponerlo como regla para todas las skills: es para la revisión final.
- 2026-12-02: lo que no se hará ahora pero no se quiere perder se abre como issue de GitHub con la etiqueta `atlas`, y lo lee `/atlas:understand` al empezar cada feature (01). Porque una idea "para más adelante" sin lector se pierde (en una decisión desaparece con la carpeta del diseño, y en la descripción de un merge nadie la vuelve a leer), así es como lo llevan los proyectos reales, la rama principal queda limpia y se ve en la web sin tocar el código. Se descartó un fichero `.atlas/backlog.md` en el proyecto. Atlas necesita GitHub (08).
- 2026-12-02: cada momento importante (el brief, cada parte, el plan, cada tarea y junta, la revisión) termina con un commit y un push de la rama. Porque todo viaja entre ordenadores con la rama, y no estaba dicho cuándo se guardaba ni se subía. La persona señaló que ya trabajábamos así con este mismo diseño.
- 2026-12-03: las decisiones se escriben con fecha y su porqué, nunca como una descripción del sistema, y están siempre al día: una decisión nueva se junta con las que toca, del todo o en parte, en una sola que dice lo que vale ahora, con "se descartó X, porque Y" cuando importa. Porque una descripción caduca y el agente la leería como verdad; y con decisiones que se corrigen unas a otras, para saber lo que vale había que juntar varias de cabeza, y una vieja leída sola daba una idea falsa. El texto anterior queda en el historial de git. Se descartó acumularlas con "corrige…" y "precisa…". Lo pidió la persona.
- 2026-12-02: cada parte separa "Criterios", lo que un test comprueba sin pasar por un modelo, e "Instrucciones", lo que tiene que decir un texto para un agente (una skill, un agente, un protocolo), con su fichero. Porque, como vio la persona, el diseño mezclaba las dos cosas: "el principal no toca el código" no es un resultado que se pruebe, sino algo que la skill tiene que decir; y cada una se comprueba distinto, con tests o leyendo el fichero (05). La lista de instrucciones solo existe si el proyecto tiene textos para un agente. Se descartó que todo lo de una parte fueran criterios que el plan convierte en tareas y tests. Comprobar las instrucciones además con evals (lanzar Claude con el plugin en un proyecto de prueba) va al backlog.
- 2026-12-02: los criterios y las instrucciones se numeran dentro de cada parte, y el número no se reutiliza nunca: uno que se quita se queda con su número y, si pasa a ser otra cosa, dice adónde (`pasa a i3`). Porque el plan los cita por su número y `atlas:plan-checker` comprueba que todos aparecen (03); si el número dependiera de la posición, al reabrir una parte apuntaría a otro, y así se puede seguir adónde fue cada uno.
