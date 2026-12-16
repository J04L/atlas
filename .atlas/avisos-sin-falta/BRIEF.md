# atlas solo pregunta cuando hace falta

## Problema
atlas interrumpe con confirmaciones que no hacen falta. El aviso de push y merge existe para que el diseño (`.atlas/`) no llegue a la rama principal sin permiso, pero salta también en trabajo normal sobre la rama de la feature. En otro proyecto, 14 de 16 confirmaciones sobraban.

Pasa porque, cuando una parte de la orden no se puede leer (un heredoc, un `$(…)`, un paréntesis), el aviso deja de mirar a qué rama va y pregunta si en el texto aparecen las letras "push" o "merge". "Emergencia" contiene "merge". También pregunta siempre que hay un `git checkout` antes del push, aunque solo descarte los cambios de un archivo. El heredoc es la forma habitual en que Claude escribe los mensajes de commit largos, así que ocurre en todos los proyectos con atlas.

Importa por la interrupción, que es lo que más molesta, y porque a fuerza de avisos inútiles se acaba aprobando sin leer también el que sí importa. Además va contra el diseño de la v1, que dice que no se pide permiso para lo que no va a la rama principal.

## Para quién
Quien usa atlas en cualquier proyecto, hoy Joel.

## Hecho cuando
Con órdenes de ejemplo escritas por nosotros, pasadas por los hooks en los tests:

- No pregunta en ninguna de estas:
  - commit con el mensaje en un heredoc y push a `atlas/<tema>`, en la misma orden;
  - cambiar un archivo con un heredoc, hacer commit y push a `atlas/<tema>`, en la misma orden;
  - una orden sin push ni merge de git cuyo texto contiene "emergencia", "merge" o "push";
  - `git checkout -- <archivo>` y push a `atlas/<tema>`.
- Sigue preguntando en el merge y en el push a la rama principal que llevan `.atlas/`, también si la orden tiene un heredoc.
- Pregunta cuando de verdad no se puede saber a qué rama o repo va un push o un merge, por ejemplo `git push origin "$rama"`.
- Un `cd "$carpeta" && git commit` no entra sin que se hayan pasado los tests (#9).

## Imprescindible / deseable
- Imprescindible: todo lo de "Hecho cuando". Los casos en que pregunta por no saber tienen que ser raros.
- Deseable: que el aviso diga qué parte de la orden no ha podido leer.

## Fuera
- Comprobarlo con el historial de otros proyectos.
- Mejorar cómo se comprueba atlas en el uso real y el comando `/atlas:report-issue` (#12).
- Quitar las confirmaciones del cierre: están puestas a propósito.
- Los permisos que pide Claude Code por su cuenta.

## Restricciones conocidas
- El aviso lee el texto de la orden antes de que se ejecute: no conoce el valor de las variables.
- El lector de órdenes (`scripts/hooks/cmd.sh`) lo comparten el aviso y el control de antes del commit. Un cambio en él afecta a los dos.
- En el control de antes del commit, ante la duda se pasan los tests (decisión de la v1).

## Supuestos sin comprobar
- Que 14 de 16 confirmaciones sobraban lo dijo el agente del otro proyecto. Aquí se han reproducido los tipos de orden que describe, no las órdenes reales.
- Que los ejemplos escritos por nosotros cubren las formas en que los agentes escriben órdenes de verdad.
- Que hoy `git push origin "$rama"` y `git -C "$carpeta" push` pasan sin preguntar aunque vayan a la rama principal: sale de leer el código, no se ha probado.

## Dudas que resolverá el diseño
- ¿Qué tiene que aprender a leer el lector de órdenes, y qué hace el aviso cuando una parte no se lee pero el push sí?
- Si hay un cambio de rama antes del push o del merge, ¿se puede seguir cuando la rama está escrita en la orden?
- ¿Conviene además que las skills y los agentes digan cómo escribir las órdenes de commit y push, o basta con arreglar el aviso?
- En el #9, ¿se pasan los tests siempre o se bloquea pidiendo la carpeta escrita tal cual?

## Retoma
Retoma #9
