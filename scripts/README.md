# scripts/ — instalación, rollback y verificación

> Punto de entrada recomendado para usuarios: **`../install.sh`** (instalación guiada con comprobación
> de entorno y dependencias; también funciona suelto vía `curl .../install.sh | bash`, descargando el
> proyecto a un directorio temporal) y **`../uninstall.sh`** (atajo de `../install.sh --uninstall`).
> Estos scripts son la base que invoca el instalador y también se pueden usar por separado.

- `lib.sh` — rutas y funciones compartidas (hashes baseline, detección de parche aplicado y de
  archivos parcheados por versiones anteriores mediante `patches/prior.sha256`).
- `apply.sh` — valida el baseline, hace backup con timestamp en
  `~/.local/state/ii-github-tab/backups/`, copia `overlay/` y aplica los parches. Si un archivo
  procede de una versión anterior, restaura el original y reaplica el parche actualizado. Es idempotente.
  Acepta `--dry-run` y `FORCE=1` (si upstream cambió pero el parche aún aplica limpio).
- `revert.sh` — restaura los archivos upstream originales, retira los archivos del overlay y conserva
  config/caché/token. Con `--purge` borra también la config y la caché de GitHub (el token del keyring
  se elimina aparte).
- `verify.sh` — solo lectura: parches aplicados, overlay idéntico, sintaxis bash/Python, JSON válidos,
  proceso `qs` y presencia de token en keyring (sin imprimirlo).

Ninguno reinicia Quickshell automáticamente. Destino por defecto: `~/.config/quickshell/ii`
(se puede cambiar con `QS_DIR=...`). La Fase 1 ya se instaló; tras actualizar `overlay/` (por ejemplo,
con el panel de contribuciones y la actividad) hay que volver a ejecutar `apply.sh` y reiniciar el shell.
