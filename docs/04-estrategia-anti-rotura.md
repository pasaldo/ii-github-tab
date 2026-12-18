# 04 · Estrategia para no romper nada (ni las actualizaciones)

## Principios

1. **Upstream = solo lectura.** Todo lo nuevo va en archivos/carpetas nuevas bajo `~/.config/quickshell/ii/`.
2. **Parche mínimo y explícito.** Solo `SidebarLeftContent.qml` y una línea en `LeftSidebarButton.qml`,
   guardados como diffs unificados en este repo contra el commit base `cbd6bd02`.
3. **Fuente de verdad = este repo** (`ii-github-tab/`), no `~/.config`. `apply` copia desde `overlay/` y
   aplica el parche; `revert` deshace.
4. **Idempotencia.** `apply` comprueba hashes/estado: si ya está aplicado no duplica; si el archivo upstream
   cambió tras un update, avisa y **no** pisa a ciegas (aplica con backup o pide revisión).
5. **Backup antes de tocar.** Copia con timestamp de cada archivo upstream modificado, fuera de `~/.config`.
6. **Nada de secretos en archivos versionados ni en `config.json`.**

## Por qué esta estrategia sobrevive a updates de end-4

El instalador (`~/.cache/dots-hyprland/sdata/subcmd-install/3.files.sh`) hace `rsync -a` de `dots/.config`
sobre `~/.config` **sin `--delete`**:

- Carpetas nuevas como `modules/ii/sidebarLeft/github/` y `services/GitHub.qml` permanecen.
- Archivos upstream parcheados (`SidebarLeftContent.qml`) se **sobrescriben** → hay que reaplicar.
- `~/.config/hypr/custom/*.lua` no se tocan.
- `~/.config/illogical-impulse/*` es del usuario; no se sobrescribe.

### Flujo tras actualizar los dots

```bash
cd ~/Documentos/"Proyecto predeterminado"/ii-github-tab
./scripts/verify.sh        # compara hashes upstream, detecta si el parche se perdió o cambió el archivo
./scripts/apply.sh         # reaplica solo lo que falte; avisa si el upstream cambió de contexto
# y reiniciar el shell: Ctrl+Super+R  (o recarga en caliente si solo cambiaron QML)
```

Si `SidebarLeftContent.qml` cambió upstream y el diff ya no aplica limpio:
`verify.sh` muestra el diff de contexto y se actualiza el parche en `patches/` tras revisar. El código
propio (servicio + página) no requiere cambios.

## Scripts implementados (Fase 1)

```
scripts/
├── lib.sh       # rutas y helpers compartidos (baseline, patch aplicado/can aplicarse)
├── apply.sh     # valida baseline, backup, copia overlay/ → destino, aplica parches, recuerda reiniciar
├── revert.sh    # restaura originales upstream, retira archivos nuevos; --purge borra config/caché
└── verify.sh    # solo lectura: parches, overlay, sintaxis bash/Python, JSON, proceso qs y keyring
```

- `apply.sh`:
  - Verifica `~/.config/quickshell/ii`, `patch`, `python3`, `cmp` y avisa si falta `secret-tool`.
  - Hash SHA-256 de `SidebarLeftContent.qml` y `LeftSidebarButton.qml` contra `patches/baseline.sha256`.
  - Si el parche ya está aplicado (dry-run inverso) → no lo duplica; si el archivo está en baseline →
    exige que el parche aplique limpio; si upstream cambió → aborta sin tocar nada salvo `FORCE=1` y que
    el parche siga aplicando limpio.
  - Guarda el original en `~/.local/state/ii-github-tab/upstream-originals/` (para `revert`) y una copia
    con timestamp en `~/.local/state/ii-github-tab/backups/<timestamp>/`. Si un archivo del overlay ya
    existía con otro contenido, lo respalda en `overlay-originals/` antes de pisarlo.
  - Copia `overlay/` y aplica los parches con `patch -p1` sin dejar `.rej`; si un parche falla, restaura
    los archivos ya parcheados en esa ejecución. `--dry-run` muestra el plan sin modificar nada.
  - No reinicia el shell automáticamente; imprime el recordatorio (`Ctrl+Super+R`).
  - Comprueba también que el repo de dots cacheado (`~/.cache/dots-hyprland/dots/.config/quickshell/ii`)
    existe; es el fallback de `revert.sh` si faltara el backup.
- `revert.sh`:
  - Restaura los archivos upstream desde `upstream-originals/` o, si falta, desde el repo cacheado de dots
    (solo si el parche sigue aplicado).
  - Retira los archivos del overlay listados en `overlay-installed.txt` y, después, restaura cualquier
    archivo previo del usuario que se hubiera respaldado en `overlay-originals/`.
  - Conserva config (`~/.config/illogical-impulse/github`), caché y token salvo `--purge` (que borra
    config y caché; el token del keyring se elimina aparte con `secret-tool clear service ii-github-tab`).
  - No reinicia el shell automáticamente.
- `verify.sh`:
  - No modifica nada. Comprueba parches aplicados, overlay idéntico byte a byte, sintaxis bash de los
    scripts, sintaxis Python de `fetch.py`, JSON válidos (config global, config GitHub y caché), proceso
    `qs` en ejecución y presencia de token en keyring **sin imprimirlo**.
  - No valida el render QML en vivo (eso requiere la prueba en una instancia aislada o real).

## Alternativa de configuración sin tocar `Config.qml`

`Config.qml` declara un `JsonAdapter`; las claves no declaradas se pierden al reescribir
`~/.config/illogical-impulse/config.json`. Por eso:

- **Fase 1**: config propia en `~/.config/illogical-impulse/github/config.json` con su propio
  `FileView` + `JsonAdapter` dentro de `GitHub.qml`, y una pequeña UI de ajustes dentro de la pestaña.
  Cero cambios en `Config.qml` / `settings.qml` / `modules/settings/*`.
- **Fase 2 (opcional)**: si se quiere toggle/intervalo en la app de ajustes (`Super+I`), añadir
  `property JsonObject github` dentro de `sidebar` en `Config.qml` y una `ContentSection` en
  `modules/settings/ServicesConfig.qml`. Son 2 parches más que habría que reaplicar tras updates.

Ventaja de la Fase 1: menos superficie de parche, menos riesgo, y la app de ajustes queda intacta.

## Seguridad del token

- Implementado: el PAT se guarda en el keyring de sesión (gnome-keyring) con
  `secret-tool store --label="ii-github-tab GitHub token" service ii-github-tab`, enviando el secreto por
  `stdin` (`Process.stdinEnabled` + `write()`) igual que `KeyringStorage`, y se recupera con
  `secret-tool lookup service ii-github-tab` dentro de `scripts/github/fetch.py`.
- **Nunca** se escribe en `config.json`, `cache.json`, logs ni argumentos de proceso (no aparece en
  `/proc/<pid>/cmdline`). `fetch.py` pasa el token a la API solo como cabecera HTTP en memoria.
- La caché guarda perfil, repositorios, actividad y contribuciones (sin token; `schema: 2`). El script
  auxiliar usa solo la biblioteca estándar de Python y el HTML público de contribuciones se pide sin
  credenciales.
- Alternativa opcional ya soportada: si no hay token en keyring, `fetch.py` prueba `gh auth token` si `gh`
  está instalado; si tampoco hay, usa el modo público con `--username` (60 peticiones/hora).

## Comprobaciones (Fase 1 y ampliaciones)

> La Fase 1 ya se instaló. Para sincronizar cambios posteriores del repo (contribuciones y actividad):
> `./install.sh` (o `./scripts/apply.sh && ./scripts/verify.sh`) y reiniciar con `Ctrl+Super+R`.
> El instalador `./install.sh` comprueba el entorno y las dependencias antes de llamar a `apply.sh`;
> `./uninstall.sh` restaura el estado original.


1. `cp -a ~/.config/quickshell/ii /tmp/ii-backup-pre-github` o backup del proyecto.
2. Probar con una config aislada `~/.config/quickshell/ii-gh-test` (copia) y `qs -c ii-gh-test` **solo con
   el shell principal detenido**, o aplicar con `revert` listo.
3. Revisar salida de `qs -c ii` (logs) por errores QML: no debe aparecer ningún `TypeError` ni bucle de
   binding.
4. Verificar las 4 pestañas (AI/Translator/Anime/GitHub), apertura/cierre del sidebar, desacople (`Ctrl+D`),
   pin (`Ctrl+P`), ancho extendido (`Ctrl+O`) y cambio de pestaña con `Ctrl+PageUp/Down`.
5. Probar sin token, con token inválido, sin red y con rate limit agotado: la pestaña debe degradar con
   mensajes y nunca bloquear el shell.
