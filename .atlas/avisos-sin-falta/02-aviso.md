---
depends_on: [01-control-git]
---
# 02 · Cuándo y cómo pregunta atlas

## Apuntes (sin decidir)
- 2026-12-16, de 01: cuando git bloquea un push, Claude lo repite con una marca en la orden y atlas pregunta al ver la marca. Falta decidir la marca y qué dice cada mensaje.
- 2026-12-16, de 01: `pre-push` no ve los merges locales. El del cierre tiene que seguir preguntando (brief); falta decidir cómo se detecta y qué pasa con un merge que no se puede leer.
- 2026-12-16, de 01: `git push --no-verify` se salta el control de git.
- 2026-12-16, del brief: si hay un cambio de rama antes del push o del merge, ¿se puede seguir cuando la rama está escrita en la orden? Hoy pregunta siempre, también con `git checkout -- <archivo>`, que no cambia de rama. Con 01, para el push ya no hace falta saberlo; queda el merge.
- 2026-12-16, del brief: ¿conviene además que las skills y los agentes digan cómo escribir las órdenes de commit y push, o basta con arreglar el aviso?
- 2026-12-16, del brief (deseable): que el aviso diga qué parte de la orden no ha podido leer.
- 2026-12-16, de las pruebas al empezar: estando en main, `git merge --no-ff "$rama"` hoy no pregunta.
