# 04 · Estrategia para no romper nada (ni las actualizaciones)

## Principios

1. **Upstream = solo lectura.** Todo lo nuevo va en archivos/carpetas nuevas bajo `~/.config/quickshell/ii/`.
2. **Parche mínimo y explícito.** Solo `SidebarLeftContent.qml` (+ opcional `LeftSidebarButton.qml`),
   guardado como diff unificado en este repo contra el commit base `cbd6bd02`.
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

## Diseño de scripts (Fase 1, todavía no escritos)

```
scripts/
├── apply.sh     # comprueba requisitos, backup, copia overlay/ → destino, aplica parche, recuerda reiniciar
├── revert.sh    # restaura backups/hashes originales, retira archivos nuevos (pregunta antes)
└── verify.sh    # hashes vs. baseline, comprobación de imports/IDs, qmllint si está, estado de qs
```

- `apply.sh`:
  - Verifica que existe `~/.config/quickshell/ii` y `qs` en PATH.
  - Hash SHA-256 de `SidebarLeftContent.qml` (y `LeftSidebarButton.qml` si aplica) contra el baseline
    guardado en `patches/baseline.sha256`.
  - Si coincide → `patch`/`git apply`; si ya está aplicado (marcador/detección) → no-op; si difiere → avisa
    y guarda `.rej`/backup sin dejar el archivo a medias.
  - Backup en `~/.local/state/ii-github-tab/backups/<timestamp>/`.
  - Copia `overlay/...` a destino (solo archivos que no existan o idénticos; nunca pisa ediciones ajenas
    sin backup).
  - No reinicia el shell automáticamente; imprime el recordatorio (`Ctrl+Super+R`).
- `revert.sh`:
  - Restaura los archivos upstream desde backup o desde `~/.cache/dots-hyprland/dots/...` (misma versión),
    elimina `services/GitHub.qml` y `modules/ii/sidebarLeft/github/`, opcionalmente conserva la config/caché.
  - Vuelve a reiniciar shell (manual).
- `verify.sh`:
  - Ejecuta `bash -n` de los scripts, `qmllint` si está disponible, `grep` de puntos de integración,
    comprueba que `qs -c ii` está vivo y que el handler IPC responde. Nunca lanza un segundo `qs` con la
    misma config.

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

- Guardar el PAT en el keyring de sesión (gnome-keyring) con `secret-tool store --label="ii-github-tab"`
  (atributos p. ej. `service ii-github-tab`), o reutilizar el patrón de `KeyringStorage` (que guarda un JSON
  bajo la etiqueta `illogical-impulse Safe Storage`; mejor una entrada propia para no mezclar).
- **Nunca** en `config.json`, `cache.json`, scripts, historial ni en la línea de comandos de `curl`
  (visible en `/proc/<pid>/cmdline`). Opciones: `curl -K -` leyendo la cabecera por stdin (`Process.stdinEnabled`),
  o un script auxiliar que lea `secret-tool lookup` y pase la cabecera por stdin/archivo temporal 600.
- La respuesta de la API se guarda en caché solo con datos públicos/no sensibles; no cachear el token.
- Alternativa opcional: detectar `gh` si el usuario lo instala y usar `gh auth token` / `gh api`.

## Comprobaciones antes de instalar (Fase 1)

1. `cp -a ~/.config/quickshell/ii /tmp/ii-backup-pre-github` o backup del proyecto.
2. Probar con una config aislada `~/.config/quickshell/ii-gh-test` (copia) y `qs -c ii-gh-test` **solo con
   el shell principal detenido**, o aplicar con `revert` listo.
3. Revisar salida de `qs -c ii` (logs) por errores QML: no debe aparecer ningún `TypeError` ni bucle de
   binding.
4. Verificar las 4 pestañas (AI/Translator/Anime/GitHub), apertura/cierre del sidebar, desacople (`Ctrl+D`),
   pin (`Ctrl+P`), ancho extendido (`Ctrl+O`) y cambio de pestaña con `Ctrl+PageUp/Down`.
5. Probar sin token, con token inválido, sin red y con rate limit agotado: la pestaña debe degradar con
   mensajes y nunca bloquear el shell.
