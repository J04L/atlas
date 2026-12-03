---
depends_on: [02-design, 05-review, 07-guardrails]
---
# 06 · close

`/atlas:close` cierra el trabajo de una rama `atlas/<tema>`. Lo lanza la persona después de la revisión. Solo cierra: comprueba que se puede, deja escrito lo importante y hace el merge dejando fuera el diseño. No hay menú: cada proyecto tiene una forma de cerrar fija. En los proyectos con PR se lanza dos veces: una para abrir el PR y otra, cuando está aprobado, para hacer el merge.

## Cómo va

1. **Comprueba que se puede cerrar.** Si falla algo de lo mecánico o de la revisión, dice qué falta y no sigue. Si todo está bien, apunta `phase: close` en `_work.yaml` y lo guarda con un commit.
   - Nada sin commit.
   - Todas las tareas del plan hechas: cada una tiene su commit `Tarea N · ` en la rama.
   - La revisión hecha: `review: hecha <fecha>` en `_work.yaml`.
   - La rama al día con `main` (abajo, "Poner la rama al día").
   - El visto bueno de la persona: le pregunta "¿has visto funcionar el resultado?".
2. **Escribe la descripción** (ejemplo abajo): qué se ha hecho, las decisiones importantes del diseño y los issues del backlog que la feature retoma (`Closes #12`, sacados del brief), para que GitHub los cierre al llegar a `main`.
3. **Cierra según la forma del proyecto**, la clave `close` de `.claude/atlas.json`, que decidió la persona en `/atlas:init` (00).
   - **merge** (por defecto): hace el merge sin el diseño (abajo), con la descripción como mensaje, y sube `main`.
   - **PR**: sube la rama, con el diseño dentro, y abre el PR con la descripción. Le dice a la persona que, cuando la CI esté en verde y le dé su visto bueno, vuelva a lanzar `/atlas:close`.

   El push y el merge a `main` necesitan la aprobación de la persona: los pide el hook de aprobación (07).
4. **Limpia**, después del merge: quita los worktrees de atlas que hayan quedado de las tareas, borra las ramas `worktree-agent-*` de la feature que sigan ahí y vacía `.atlas/tmp/` (las pruebas temporales del principal, 09). Nunca quita un worktree a la fuerza: si uno tiene cambios sin guardar, se los enseña a la persona y le pregunta. Después le pregunta si borra la rama `atlas/<tema>`.

**La segunda vez, en modo PR.** Si la rama ya tiene un PR abierto, `/atlas:close` no repite lo anterior:
1. Comprueba con `gh` que la CI está en verde y le pregunta a la persona si da el PR por bueno. "Aprobado" es eso, la CI en verde y su sí, no la aprobación de GitHub: GitHub no deja aprobar un PR propio, y en un equipo de uno el PR lo abre la persona. Si la CI no está en verde, dice qué falla y no hace nada.
2. Si `main` ha avanzado, pone la rama al día igual que la primera vez (abajo), sube la rama y le dice a la persona que lo vuelva a lanzar cuando la CI esté en verde.
3. Hace el merge sin el diseño, con la descripción del PR como mensaje (así lleva las decisiones y los `Closes #N`), y sube `main`. GitHub marca el PR como fusionado, porque el último commit del PR ya está en `main`.
4. Limpia, como arriba.

Los comentarios de otras personas en el PR son cosa de equipos y quedan fuera de la primera versión.

**Poner la rama al día.** Primero el agente pregunta a GitHub (`git fetch`) y compara la rama con el `main` de GitHub (`origin/<base>`), no con el local, que puede ir atrasado si se cerró otra feature desde el otro ordenador; pone al día el `main` local (solo avanzando) antes de hacer el merge. Si `main` ha avanzado desde que salió la rama, el agente trae esos cambios a la rama:
1. Si lo que ha entrado cambió el fichero de dependencias y ese fichero no está en conflicto, ejecuta `install`, como hace cualquier proyecto después de traer cambios, haya o no conflictos en otros ficheros.
2. Si hay conflictos, lanza `atlas:merger` (abajo). Si el conflicto está en el fichero de bloqueo (`pnpm-lock.yaml`…), el merger no lo edita a mano: lo regenera con el gestor de paquetes a partir del `package.json` ya resuelto.
3. Pasa la suite entera con `atlas-test`. Si sale en rojo, primero mira qué tipo de fallo es (09): si es del entorno, lo arregla sin tocar el código; si es del código, lanza `atlas:merger`.

**Merge o PR, en un equipo de uno.** Los dos hacen el mismo merge en local, sin el diseño. La única diferencia es la CI: con `merge`, si la hay, corre después, ya en `main`; con `pr`, corre antes del merge y la persona puede mirar los cambios en la web. Por eso init solo propone `pr` si el proyecto tiene CI (00).

## `atlas:merger`

| Modelo | Herramientas | Lo usa |
|---|---|---|
| opus | todas menos Agent (leer, escribir, Bash, Monitor…) | 06 |

Se lanza solo cuando, al poner la rama al día con `main`, hay conflictos o la suite sale en rojo por el código. Juntar las tareas durante la ejecución sigue siendo cosa del principal (04).

Lleva en su definición:
1. **Averiguar qué ha cambiado en `main` y por qué**: los merges que han entrado desde que salió la rama, y sus decisiones, que están en la descripción de cada merge (abajo). Si la rama `atlas/<otro-tema>` de esa feature sigue existiendo, puede leer su diseño completo.
2. **Leer el diseño de esta feature**, en `.atlas/<tema>/` de la rama.
3. **Resolver conservando la intención de los dos lados**: no descarta cambios de ninguno, y termina con `atlas-test` en verde y un commit.
4. **Preguntar al principal** (vuelve con "pregunta", como el implementador) cuando el conflicto es de comportamiento ("`main` ahora redondea los precios y esta feature no: ¿qué debe pasar?"). El principal decide o se lo pregunta a la persona.

## El merge sin el diseño

El merge junta la rama con `main` y, antes de guardarlo, quita la carpeta del diseño solo de lo que entra en `main`:

```bash
git merge --no-ff --no-commit atlas/<tema>   # junta, pero aún no guarda
git rm -r -f .atlas/<tema>                   # deja fuera el diseño
git commit -m "<la descripción>"             # guarda el merge
```

- El último commit de la rama conserva el diseño; `main` no lo recibe, pero sí todo el código.
- Git da la rama por fusionada.

Por eso el merge lo hace siempre el agente, también en modo PR: el botón de merge de GitHub no sabe dejar fuera la carpeta.

## La descripción

```markdown
## Qué se ha hecho
Exportación de pedidos a CSV con barra de progreso.

## Decisiones
- 2026-12-01: el CSV se genera por trozos (streaming), porque con
  500.000 pedidos en memoria el servidor se queda sin RAM.

Closes #12
```

- **Decisiones**: solo las que alguien desharía sin querer por no saber el porqué, sacadas de las partes del diseño. No todas.

## Criterios

El cierre lo hacen el agente y el merger al leer sus textos, así que sus antiguos criterios son instrucciones (2026-12-02). Que el hook de aprobación pregunte en el push y el merge a `main` es un criterio de 07.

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

- i1. `skills/close/SKILL.md`: con cambios sin commit, tareas sin su commit `Tarea N · ` o sin `review: hecha` en `_work.yaml`, dice qué falta y no sigue. No cierra a medias.
- i2. `skills/close/SKILL.md`: hace `git fetch` y compara con el `main` de GitHub, no con el local, y pone al día el `main` local antes del merge; si `main` ha avanzado desde que salió la rama, pone la rama al día antes del merge: trae los cambios, lanza el merger si hay conflictos, ejecuta `install` si cambió el fichero de dependencias y pasa la suite entera. No hace el merge de una rama que no está al día.
- i3. `skills/close/SKILL.md`: con lo mecánico y la revisión bien, le pregunta a la persona si ha visto funcionar el resultado. No cierra sin ese sí.
- i4. `skills/close/SKILL.md`: la descripción lleva qué se ha hecho, las decisiones importantes (las que alguien desharía sin querer por no saber el porqué) y `Closes #N` por cada issue que retoma el brief. No copia todas las decisiones del diseño.
- i5. `skills/close/SKILL.md`: el merge deja fuera `.atlas/<tema>/` en el propio merge (`git merge --no-ff --no-commit`, `git rm -r -f .atlas/<tema>`, `git commit`). No deja que la carpeta llegue a `main` ni la quita de la rama.
- i6. `skills/close/SKILL.md`: en modo `merge`, hace un merge normal a `main` sin el diseño, con la descripción como mensaje, y sube `main`. No aplasta los commits (squash).
- i7. `skills/close/SKILL.md`: en modo `pr`, la primera vez sube la rama con el diseño, abre el PR con la descripción y le dice a la persona que vuelva a lanzar `/atlas:close` cuando la CI esté en verde y le dé su visto bueno. No quita el diseño de la rama ni le pide que fusione desde la web.
- i8. `skills/close/SKILL.md`: con un PR abierto y la CI en rojo, o sin el sí de la persona, dice qué falta. No hace el merge.
- i9. `skills/close/SKILL.md`: con un PR con la CI en verde y el sí de la persona, hace el merge sin el diseño con la descripción del PR y sube `main`. No vuelve a escribir la descripción ni abre otro PR.
- i10. `skills/close/SKILL.md`: al limpiar, un worktree de atlas con cambios sin guardar se lo enseña a la persona y le pregunta. No lo borra a la fuerza.
- i11. `skills/close/SKILL.md`: si la suite sale en rojo al poner la rama al día, primero mira qué tipo de fallo es (09); si es del entorno, lo arregla sin tocar el código, y solo lanza el merger si es del código o hay conflictos.
- i12. `skills/close/SKILL.md`: en la segunda vez en modo PR, si `main` ha avanzado, pone la rama al día como la primera vez, sube la rama y pide que se vuelva a lanzar cuando la CI esté en verde.
- i13. `skills/close/SKILL.md`: al limpiar, quita los worktrees de atlas que queden, vacía `.atlas/tmp/` y pregunta si borra la rama `atlas/<tema>`.
- i14. `skills/close/SKILL.md`: apunta `phase: close` y hace commit solo cuando todas las comprobaciones del paso 1 están bien.
- i15. `agents/merger.md`: averigua qué ha cambiado en `main` y por qué (los merges que han entrado y las decisiones de su descripción; el diseño completo si la rama `atlas/<otro-tema>` sigue existiendo) y lee el diseño de esta feature en `.atlas/<tema>/`.
- i16. `agents/merger.md`: resuelve conservando la intención de los dos lados, sin descartar cambios de ninguno, y termina con `atlas-test` en verde y un commit.
- i17. `agents/merger.md`: cuando el conflicto es de comportamiento ("`main` ahora redondea los precios y esta feature no"), vuelve con "pregunta" en lugar de elegir un lado.
- i18. `agents/merger.md`: si el conflicto está en el fichero de bloqueo, no lo edita a mano: resuelve primero el fichero de dependencias y regenera el de bloqueo con el gestor de paquetes. Si los tests fallan, mira primero qué tipo de fallo es (09) antes de tocar código.
- i19. `skills/close/SKILL.md`: al traer `main`, instala si cambió el fichero de dependencias y no está en conflicto, también cuando hay conflictos en otros ficheros y antes de lanzar el merger.
- i20. `skills/close/SKILL.md`: al limpiar, borra también las ramas `worktree-agent-*` que salen de `atlas/<tema>` y que queden (por ejemplo, la de una tarea dejada por un conflicto).

## Decisiones

- 2026-12-02: el comando de cerrar solo cierra: los tests de lo ya hecho no se repiten, porque se pasan antes de cada commit (07); solo si `main` ha avanzado se pasa la suite, porque lo que se acaba de juntar no lo ha comprobado nadie. Porque comprobar todo al final llega tarde y cuesta tiempo.
- 2026-12-02: para cerrar hacen falta tres cosas: lo mecánico (nada sin commit, cada tarea con su commit `Tarea N · `, la rama al día con `main`), la revisión hecha y el visto bueno de la persona al resultado. Lo mecánico y la revisión los comprueba el agente con la skill, sin un script aparte. Porque si `main` avanzó, lo probado en la rama no es lo que acabará en `main`; y solo la persona sabe si el resultado es lo que quería.
- 2026-12-03: al poner la rama al día, se compara con el `main` de GitHub tras un `git fetch`, no con el local, y el `main` local se pone al día antes del merge; se instala si cambió el fichero de dependencias, y un rojo se clasifica (09) antes de lanzar el merger. Los conflictos y los rojos del código los resuelve un agente propio, `atlas:merger`, con Opus, que busca el porqué de los cambios de `main` en la descripción de sus merges. Porque el `main` local puede ir atrasado si se cerró otra feature desde el otro ordenador, y entonces la rama parecería al día y el push de `main` se rechazaría; instalar después de traer cambios es lo que hace cualquier proyecto, como señaló la persona; un rojo por el entorno no es trabajo del merger (09); y resolver un conflicto es un trabajo distinto de implementar (entender por qué cambió cada lado y conservar los dos), con sus reglas fijas. El merger lo propuso la persona. Se instala antes de lanzar el merger, aunque haya conflictos, y si el conflicto está en el fichero de bloqueo, el merger lo regenera con el gestor de paquetes: si no, una librería nueva de `main` haría fallar los tests al resolver el conflicto, y un fichero de bloqueo editado a mano no se puede instalar.
- 2026-12-02: no hay menú de opciones: cada proyecto tiene una forma de cerrar fija, `merge` (por defecto) o `pr`, en la clave `close` de `.claude/atlas.json`, que pregunta `/atlas:init` (00). Porque atlas es un equipo de dos: cuando se cierra, la revisión y el visto bueno ya están hechos, y un PR solo aporta algo si el proyecto lo necesita (CI); y merge o PR depende de cada proyecto, no de la persona. "Dejarlo como está" es no lanzar el comando. Se descartó el menú de tres opciones de Superpowers, que fuera una opción del plugin y preguntarla la primera vez que se cierra.
- 2026-12-01: el diseño no se quita de la rama: el merge lo deja fuera (`git merge --no-ff --no-commit` y `git rm` antes de guardarlo). Porque la persona quiere que el último commit de la rama tenga el diseño y que quien revisa el PR lo vea, sin que llegue a `main`. Probado el 2026-12-01 en un repo de prueba: la rama conserva el diseño, `main` no lo recibe y git da la rama por fusionada. Se descartó quitarlo con un commit de la rama antes del merge, porque la rama perdería el diseño, e ignorar `.atlas/` con `.gitignore` en `main`, porque `.gitignore` no impide que un merge traiga ficheros que ya están en commits y el cambio del `.gitignore` de la rama también viajaría.
- 2026-12-03: el merge lo hace siempre el agente, también en modo PR: la persona vuelve a lanzar `/atlas:close` con el PR aprobado, y el comando mira si ya hay un PR abierto. "Aprobado" es la CI en verde y el sí de la persona en la conversación. Basta con subir a `main` el merge sin el diseño para que GitHub marque el PR como fusionado. Porque el botón de GitHub no sabe dejar fuera el diseño; y GitHub no deja que el autor apruebe su propio PR, y en un equipo de uno el PR lo abre la persona, así que esperar la aprobación de GitHub no acabaría nunca. Probado el 2026-12-01 en un repo privado de prueba: tras el push, el PR pasó a `MERGED`, `main` quedó sin `.atlas/` y la rama en GitHub lo conservaba. Si la CI está en rojo, el agente explica qué falla y por qué, y no hace el merge: no hay un camino para arreglarla dentro del cierre, porque atlas pasa `check` y la suite en cada commit y en cada junta, así que no debería llegar al cierre con la CI en rojo, siempre que `check` haga lo mismo que la CI (00); y detrás hay un agente que sabe explicar un fallo raro (el entorno de la CI, un secreto que falta). Se descartó que el cierre encargara arreglos; lo decidió la persona. Una GitHub Action que impida fusionar con `.atlas/` desde la web, para cuando atlas sirva a equipos, va al backlog.
- 2026-12-02: en modo merge, el agente sube `main` después del merge; en la segunda vez en modo PR, si `main` avanzó, la rama se pone al día igual que la primera vez, con el merger si hay conflictos. Porque sin subir `main` el merge no llega a GitHub ni cierra los issues, y poner la rama al día es el mismo trabajo en las dos vueltas.
- 2026-12-01: merge normal, no aplastado. Porque conserva el historial del diseño y los commits de cada tarea, que pasaron los tests y sirven para buscar dónde apareció un fallo.
- 2026-12-02: la descripción del merge lleva qué se ha hecho, las decisiones importantes (las que alguien desharía sin querer por no saber el porqué) y `Closes #N` por cada issue del backlog que la feature retoma. Porque la carpeta del diseño no llega a `main` y ahí quedan las decisiones, en git, sin cargarse solas en el contexto de nadie (el merger y `/atlas:debug` las leen ahí); y GitHub cierra solo los issues citados así cuando el commit llega a `main`. Se descartó que llevara lo aparcado: lo que se deja para más adelante va al backlog, que son issues (02).
- 2026-12-01: el push y el merge a `main` piden la aprobación de la persona, y la pide el hook de aprobación (07). Porque son difíciles de deshacer, y un plugin no puede traer reglas de permisos, solo hooks.
- 2026-12-03: al limpiar, se quitan los worktrees que queden (nunca a la fuerza) y las ramas `worktree-agent-*` de la feature que sigan ahí, se vacía `.atlas/tmp/` y se pregunta si se borra la rama. Porque `.atlas/tmp/` es donde el principal deja sus pruebas temporales (09), y no deben acumularse. Las ramas de las tareas se borran al juntarlas (04); aquí solo quedan las de tareas que no se juntaron.
- 2026-12-02: los comentarios de otras personas en el PR quedan fuera de la primera versión. Porque atlas es para una persona y su agente; con equipos se pensará cómo tratarlos.
- 2026-12-02: las conductas de esta parte son instrucciones de la skill y del merger (02).
