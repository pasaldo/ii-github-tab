# ii-github-tab

Pestaña de **GitHub** para el sidebar izquierdo del shell **end-4 (`ii`)** sobre Hyprland
(Quickshell). Muestra perfil, métricas, panel de contribuciones, actividad reciente, repositorios
y ajustes integrados, con la estética Material 3 de end-4.

Probado sobre **CachyOS / Arch Linux + Hyprland (Lua) + end-4 dots-hyprland** (commit base
`cbd6bd02`) con **Quickshell `0.3.2`** (`qs -c ii`).

## Características

- **Perfil**: avatar, nombre, login, bio y acceso directo al perfil en GitHub.
- **Métricas**: repositorios públicos, seguidores y siguiendo.
- **Panel de contribuciones**: calendario de calor de 53 semanas × 7 días con total del último año.
  Al pasar el cursor por un día muestra la fecha y el número exacto de contribuciones. Se obtiene
  del HTML público de contribuciones de GitHub, sin consumir cuota de la API ni necesitar token.
- **Actividad reciente**: hasta 20 eventos normalizados al español (pushes, estrellas, forks, issues,
  pull requests, revisiones, releases, wiki…), con icono, resumen, detalle y tiempo relativo. Se
  muestran los 6 más recientes y «Ver más actividad (N)» despliega el resto; al hacer clic abre el
  evento en GitHub.
- **Repositorios recientes**: lista clicable con lenguaje, estrellas, forks y descripción.
- **Ajustes en la propia pestaña**: token PAT, usuario para modo público e intervalo de refresco.
- **Credenciales seguras**: el token se guarda en el keyring del sistema (`secret-tool`, servicio
  `ii-github-tab`); nunca se escribe en JSON, logs ni argumentos de proceso. Si no hay token se
  intenta `gh auth token` y, si no, se usa el modo público con el usuario configurado.
- **Caché y tolerancia a fallos**: caché local (`schema: 2`) para mostrar datos al instante; si
  fallan los eventos o las contribuciones, el resto de la pestaña sigue funcionando con un aviso.
- **No invasivo y reversible**: todo el código nuevo vive en archivos/carpetas nuevas; solo se
  aplican dos parches mínimos a archivos de end-4, con backups y reversión en un comando.
- **Se adapta al ancho del sidebar**: la barra de pestañas se escala automáticamente si no cabe
  (al añadir pestañas o con traducciones largas) y la página de GitHub ajusta el calendario de
  contribuciones, textos y tarjetas al ancho disponible sin salirse de los márgenes del panel.

## Requisitos

- **end-4/dots-hyprland** instalado y en funcionamiento en `~/.config/quickshell/ii`
  (o indicar otra ruta con `--qs-dir`).
- Linux. La autoinstalación de paquetes del sistema solo se ofrece en Arch Linux / CachyOS
  (vía `pacman`).
- Comandos obligatorios: `bash`, `python3`, `patch`, `cmp` (`diffutils`), `sha256sum` (`coreutils`),
  `awk`, `sed`, `find`, `grep`, `sort`.
- Recomendados: `secret-tool` (`libsecret`) para guardar el token en el keyring, `jq` para la
  validación de JSON de `verify.sh` y `qs` de Quickshell (paquete AUR `quickshell-git`).
- Solo para instalar con `curl` sin git: `curl` o `wget` y `tar`.

## Instalación

### Desde GitHub con git

```bash
git clone https://github.com/pasaldo/ii-github-tab.git
cd ii-github-tab
./install.sh --dry-run   # simulación: no modifica nada
./install.sh             # instala overlay + parches y verifica
```

### Desde GitHub con curl (sin instalar git)

**Opción 1 — descargar el archivo comprimido y ejecutar el instalador local:**

```bash
curl -fsSL https://github.com/pasaldo/ii-github-tab/archive/HEAD.tar.gz -o ii-github-tab.tar.gz
mkdir -p ii-github-tab
tar -xzf ii-github-tab.tar.gz --strip-components=1 -C ii-github-tab
cd ii-github-tab
./install.sh --dry-run
./install.sh
```

**Opción 2 — instalador en una sola línea (sin descargar nada a mano):**

```bash
# Simulación previa (no modifica nada)
curl -fsSL https://raw.githubusercontent.com/pasaldo/ii-github-tab/master/install.sh | bash -s -- --dry-run

# Instalación real
curl -fsSL https://raw.githubusercontent.com/pasaldo/ii-github-tab/master/install.sh | bash
```

En este modo `install.sh` detecta que se ejecuta suelto, descarga el resto del proyecto a un
directorio temporal (con `curl` o `wget` + `tar`), ejecuta el instalador descargado con los mismos
argumentos y borra el temporal al terminar. Requiere `curl` o `wget` y `tar`.

- La URL `raw.githubusercontent.com/.../master/install.sh` debe apuntar a la rama donde esté el
  archivo (si publicas en `main`, cambia `master` por `main`).
- Para opciones, pásalas tras `--`: `... | bash -s -- --yes`, `... | bash -s -- --uninstall`, etc.
- La descarga del proyecto usa `https://github.com/pasaldo/ii-github-tab/archive/HEAD.tar.gz`;
  si usas un fork u otro nombre de repo, define `II_GITHUB_TAB_REPO=usuario/repo` antes de `bash`,
  por ejemplo:

  ```bash
  curl -fsSL https://raw.githubusercontent.com/pasaldo/ii-github-tab/master/install.sh \
    | II_GITHUB_TAB_REPO=usuario/ii-github-tab bash
  ```

`install.sh` es idempotente y se puede ejecutar repetidas veces (por ejemplo tras `git pull`):

1. Localiza la instalación de end-4 (por defecto `~/.config/quickshell/ii`).
2. Comprueba dependencias; si faltan en Arch/CachyOS, propone instalarlas con
   `sudo pacman -S --needed` (siempre pregunta, salvo `--yes`; se puede evitar con `--no-deps`).
3. Ejecuta `scripts/apply.sh`: valida el baseline de los archivos upstream, guarda copias de
   seguridad con fecha en `~/.local/state/ii-github-tab/backups/`, copia `overlay/` y aplica los
   dos parches mínimos.
4. Ejecuta `scripts/verify.sh` para comprobar el estado.

Al terminar, **reinicia el shell con `Ctrl+Super+R`** (o `killall qs && qs -c ii &`), abre el
sidebar izquierdo con `Super+A` y entra en la pestaña **GitHub**. El instalador no reinicia
Quickshell automáticamente.

### Actualizar desde una versión anterior

Si ya tenías instalada una versión anterior de ii-github-tab, actualiza con el mismo método que
usaste para instalar; **no hace falta desinstalar antes** y se conservan la configuración
(`~/.config/illogical-impulse/github/config.json`), la caché y el token guardado en el keyring.

**Si instalaste con git:**

```bash
cd ii-github-tab
git pull
./install.sh --dry-run   # opcional: muestra qué se actualizaría sin tocar nada
./install.sh             # sincroniza overlay y parches, y verifica
```

**Si instalaste con curl (tarball o one-liner):**

```bash
# Opción en una sola línea (nueva versión)
curl -fsSL https://raw.githubusercontent.com/pasaldo/ii-github-tab/master/install.sh | bash

# O bien: descarga de nuevo el tarball y ejecuta ./install.sh (ver «Desde GitHub con curl»)
```

`install.sh` es idempotente. Al actualizar desde una versión anterior detecta si un archivo
parcheado procede de la versión previa, guarda una copia de seguridad en
`~/.local/state/ii-github-tab/backups/`, restaura el original de end-4 y vuelve a aplicar el
parche actualizado (los archivos nuevos del overlay simplemente se sobrescriben si cambiaron).
Si el instalador avisa de que no encuentra el original de un parche antiguo, ejecuta
`./scripts/revert.sh` (conserva config, caché y token), restaura el archivo desde end-4 y vuelve
a lanzar `./install.sh`.

Al terminar, reinicia el shell con `Ctrl+Super+R` y comprueba el estado con `./install.sh --verify`
(o `./scripts/verify.sh`). No se toca `Config.qml` ni la configuración general de end-4.

### Opciones de `install.sh`

| Opción | Efecto |
|---|---|
| `--dry-run` | Muestra qué se haría sin modificar nada |
| `--no-deps` | No intenta instalar paquetes del sistema |
| `-y`, `--yes` | No pide confirmación para instalar paquetes |
| `--qs-dir DIR` | Usa otra ruta de configuración de Quickshell `ii` |
| `--force` | Aplica parches aunque upstream difiera del baseline (solo si aplican limpio) |
| `--verify` | Solo comprueba el estado de la instalación |
| `--uninstall` | Revierte la instalación (`--purge` borra también config y caché) |
| `-V`, `--version` | Muestra la versión |
| `-h`, `--help` | Muestra la ayuda |

### Instalación manual (equivale a lo anterior)

```bash
./scripts/apply.sh --dry-run   # simula
./scripts/apply.sh             # backup + overlay + parches (idempotente)
./scripts/verify.sh            # solo lectura
./scripts/revert.sh            # revierte y retira los archivos nuevos
```

### Estado en esta máquina

La versión 1.2.0 (Fase 1, contribuciones/actividad y panel responsive) está instalada en
`~/.config/quickshell/ii` (20/12/2026). Tras cambios en el repositorio basta con
`./scripts/apply.sh` (o `./install.sh`) y `Ctrl+Super+R`.

## Uso

1. Reinicia el shell: `Ctrl+Super+R`.
2. Abre el sidebar izquierdo: `Super+A` y entra en la pestaña **GitHub** (icono `code`).
3. Sin token funciona el **modo público**: abre el engranaje y escribe tu usuario de GitHub, o
   edita `~/.config/illogical-impulse/github/config.json` (`username`).
4. Para datos privados y actividad propia (incluidos eventos privados), guarda un **token PAT** en
   el engranaje. Recomendado: token de solo lectura (fine-grained o clásico con `read:user`).
   El token se guarda en el keyring del sistema (`secret-tool`, servicio `ii-github-tab`).

Configuración propia en `~/.config/illogical-impulse/github/config.json` (no se toca
`~/.config/illogical-impulse/config.json` ni `Config.qml`):

- `enabled` (`true` por defecto): si se pone `false`, la pestaña se oculta tras reiniciar el shell.
  No hay interruptor en la UI para no perder el acceso a los ajustes.
- `username`: usuario para el modo público.
- `refreshInterval`: minutos entre refrescos automáticos (por defecto 10).

Caché en `~/.local/state/quickshell/user/github/cache.json` (`schema: 2`; nunca contiene el token).
Si el archivo de caché es de una versión anterior, se refresca automáticamente al abrir la pestaña.

## Actualizar y desinstalar

```bash
# Actualizar desde GitHub (conserva config, caché y token)
git pull
./install.sh

# Actualizar sin git (misma versión, sin desinstalar)
curl -fsSL https://raw.githubusercontent.com/pasaldo/ii-github-tab/master/install.sh | bash

# Desinstalar conservando config, caché y token
./uninstall.sh                 # o: ./install.sh --uninstall

# Desinstalar borrando también config y caché de GitHub
./uninstall.sh --purge         # el token del keyring se borra aparte:
secret-tool clear service ii-github-tab
```

Backups, originales de upstream y lista de archivos instalados se guardan en
`~/.local/state/ii-github-tab/`. Para desinstalar desde otra ruta: `--qs-dir DIR`.

## Solución de problemas

- **«No se encontró una instalación de end-4»**: instala primero
  [end-4/dots-hyprland](https://github.com/end-4/dots-hyprland) o indica la ruta con
  `./install.sh --qs-dir /ruta/a/quickshell/ii`.
- **«… cambió respecto al baseline de end-4»**: tu end-4 se actualizó y los archivos que se
  parchean ya no son el commit `cbd6bd02`. No se ha modificado nada. Si el parche sigue aplicando
  limpio puedes usar `./install.sh --force`; si no, hay que regenerar los parches contra la nueva
  versión (ver `docs/04-estrategia-anti-rotura.md`).
- **La pestaña no aparece tras instalar**: reinicia el shell con `Ctrl+Super+R`; comprueba que
  `qs -c ii` está en ejecución y que `enabled` no es `false` en la config.
- **No se puede guardar el token**: falta `secret-tool` (paquete `libsecret` en Arch). Sin él
  puedes seguir usando el modo público o `gh auth token`.
- **Avisos de contribuciones o actividad**: son fallos parciales (red, API o cambio de HTML); el
  resto de la pestaña sigue funcionando y se reintenta en el siguiente refresco.
- **Verificar el estado**: `./install.sh --verify` (o `./scripts/verify.sh`).

## Estructura del repositorio

```
ii-github-tab/
├── README.md                          ← este archivo
├── install.sh                         ← instalador (comprueba entorno, aplica y verifica)
├── uninstall.sh                       ← atajo para revertir la instalación
├── docs/
│   ├── 01-arquitectura-hyprland.md    ← cómo está montado Hyprland en Lua y dónde sí se puede tocar
│   ├── 02-arquitectura-end4.md        ← barra, sidebar izquierdo, servicios, config y estado
│   ├── 03-puntos-de-integracion.md    ← opciones A/B/C y archivos exactos que se tocan
│   ├── 04-estrategia-anti-rotura.md   ← backups, parches idempotentes, rollback y updates
│   ├── 05-diseno-tab-github.md        ← API, autenticación, datos, UI y caché
│   └── 06-plan-de-trabajo.md          ← fases, pruebas y decisiones
├── overlay/                           ← archivos nuevos a copiar en ~/.config/quickshell/ii
│   └── quickshell/ii/
│       ├── services/GitHub.qml
│       ├── scripts/github/fetch.py
│       └── modules/ii/sidebarLeft/github/*.qml
├── patches/                           ← diffs unificados contra el commit base cbd6bd02 + baseline.sha256
└── scripts/                           ← lib.sh, apply.sh, revert.sh, verify.sh
```

End-4 no se modifica salvo dos parches mínimos: `modules/ii/sidebarLeft/SidebarLeftContent.qml`
(botón de pestaña, página y ajuste del placeholder/índice) y `modules/ii/bar/LeftSidebarButton.qml`
(una línea para que el botón de distro siga visible si GitHub es la única pestaña activa). Todo lo
demás son archivos nuevos.

