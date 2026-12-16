---
depends_on: [01-control-git]
---
# 03 · El control de antes del commit

## Apuntes (sin decidir)
- 2026-12-16, del brief (#9): cuando no se sabe en qué carpeta se hace el commit, ¿se pasan los tests siempre o se bloquea pidiendo la carpeta escrita tal cual?
- 2026-12-16, de las pruebas al empezar: estando en un repo o rama sin diseño en marcha, entran sin tests `cd "$x" && git commit` y también `git -C "$x" commit`. La #9 solo hablaba de la primera. Desde una rama con diseño en marcha, las dos pasan los tests.
- 2026-12-16, de 01: un hook de git `pre-commit` sabe siempre en qué repo se hace el commit. Puede servir para la #9, pero corre dentro de la orden de Bash, que se corta a los 2 minutos si no se le da más tiempo, y la suite puede tardar más.
- 2026-12-16, de 02: `approval.sh` deja de usar el lector de órdenes (`cmd.sh`); solo lo usa ya el control de antes del commit.
