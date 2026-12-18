---
depends_on: []
---
# 04 · Cómo entra en atlas

## Apuntes (sin decidir)
- 2026-12-18, del brief: la persona propone llamarlos `backlog` y `report-issue`: ¿son esos los nombres?
- 2026-12-18, de la 03: atlas tendrá por primera vez un mod en JavaScript o TypeScript. Hay que decidir dónde va, cómo se declara (`"modules"` en `hooks/hooks.json`, a la altura de `"hooks"` para no romper `tests/hooks-json.bats`), cómo se prueba (`claude plugin test`, junto a la suite de bats) y que `tests/check.sh` hace `bash -n` sobre todo `bin/` y `control/`, así que el mod no puede ir ahí.
- 2026-12-18, de la 03: las instrucciones de cada comando (01) son ficheros de texto que el fork recibe por su ruta en el encargo. Hay que decidir dónde van y cómo sabe el mod esa ruta dentro de la instalación de atlas.
- 2026-12-18, de la 03: el test que exige exactamente siete skills (`tests/package.bats`) no cambia si no hay skills nuevas; comprobar que el mod y las instrucciones no lo rompen.
- 2026-12-18, de la 03: los comandos solo funcionan en la app de escritorio; el README tiene que decirlo, igual que explicar que fuera de la app el comando avisa y repite la idea.
- 2026-12-18, de la 02: el formato de las issues de atlas está escrito en dos sitios y no dice lo mismo: `skills/design/formats.md` (campos en inglés, `Not now, because:`) y el ejemplo de `skills/review/SKILL.md` (en español, `Ahora no, porque:`). La persona quiere un solo sitio, en inglés como el resto de textos de atlas, y que review remita a él. Ningún test comprueba esos campos; sí la etiqueta `atlas` y que las skills citen `formats.md`.
