# ii-github-tab

Pestaña de GitHub para el sidebar izquierdo del shell **end-4 (`ii`)** sobre Hyprland (CachyOS).

> **Estado actual: Fase 1 implementada en este repositorio, pendiente de instalar.**
> Todavía **no se ha modificado nada** en `~/.config`. El código de la pestaña, el script de consulta,
> los parches mínimos y los scripts `apply` / `revert` / `verify` están en `overlay/`, `patches/` y
> `scripts/`. Las pruebas de API y de aplicar/revertir sobre una copia temporal ya pasan; falta la
> validación visual en una sesión Quickshell aislada y la instalación real (con aprobación).

## Entorno detectado (18/12/2026)

| Componente | Valor |
|---|---|
| Distro | CachyOS / Arch Linux |
| Compositor | Hyprland, configuración basada en **Lua** (`~/.config/hypr/hyprland.lua`) |
| Shell | Quickshell `0.3.2` (paquete AUR `quickshell-git`), instancia `qs -c ii` |
| Dotfiles | end-4/dots-hyprland, commit base `cbd6bd02` (clon en `~/.cache/dots-hyprland`) |
| Config del shell | `~/.config/quickshell/ii/` (copia desplegada desde el repo de dots) |
| Config de usuario | `~/.config/illogical-impulse/config.json` (lo gestiona `Config.qml`) |
| Estado del shell | `~/.local/state/quickshell/user/` |
| Backups del instalador | `~/ii-original-dots-backup/` |
| Herramientas presentes | `curl`, `jq`, `secret-tool` (gnome-keyring), `python3` |
| `gh` (GitHub CLI) | **No instalado** (se contempla como opcional) |

## Resumen de la propuesta

1. **Una pestaña nueva en el sidebar izquierdo** (`SidebarLeftContent.qml` → `ToolbarTabBar` + `SwipeView`),
   no un botón nuevo en la barra. El sidebar ya es el lugar donde viven AI, Translator y Anime, ya se abre
   desde el icono izquierdo de la barra (`Super+A` / clic) y ya tiene toda la infraestructura de pestañas,
   scroll y foco.
2. **Código 100 % nuevo y aislado**:
   - `~/.config/quickshell/ii/modules/ii/sidebarLeft/github/` → UI de la pestaña.
   - `~/.config/quickshell/ii/services/GitHub.qml` → singleton de datos/API (autodetectado por `import qs.services`).
   - Configuración propia en `~/.config/illogical-impulse/github/config.json` (no tocar `config.json` ni `Config.qml`
     en la primera fase) y caché en `~/.local/state/quickshell/user/github/`.
3. **Dos parches upstream mínimos**: `SidebarLeftContent.qml` (botón + página + arreglo del placeholder e
   índice al desactivar) y `LeftSidebarButton.qml` (una línea, para que el botón de distro siga visible si
   GitHub es la única pestaña activa).
4. **Aplicación no destructiva**: scripts `apply` / `revert` / `verify` que hacen backup, comprueban la
   versión upstream (hash) antes de parchear y permiten volver atrás en segundos. Las actualizaciones de
   end-4 se hacen con `rsync -a` (sin `--delete`): los archivos nuevos sobreviven, pero los archivos
   upstream modificados se sobrescriben → por eso todo el código vive en carpetas nuevas y el parche es mínimo.
5. **Credenciales**: token de GitHub en el keyring (`secret-tool` / `KeyringStorage`), nunca en JSON ni en
   argumentos de proceso visibles con `ps`.

## Estructura de esta carpeta

```
ii-github-tab/
├── README.md                          ← este archivo
├── docs/
│   ├── 01-arquitectura-hyprland.md    ← cómo está montado Hyprland en Lua y dónde sí se puede tocar
│   ├── 02-arquitectura-end4.md        ← barra, sidebar izquierdo, servicios, config y estado
│   ├── 03-puntos-de-integracion.md    ← opciones A/B/C y archivos exactos a tocar
│   ├── 04-estrategia-anti-rotura.md   ← backups, parches idempotentes, rollback y updates
│   ├── 05-diseno-tab-github.md        ← API, autenticación, datos, UI y caché
│   └── 06-plan-de-trabajo.md          ← fases, pruebas aisladas y decisiones pendientes
├── overlay/                           ← archivos nuevos a copiar en ~/.config/quickshell/ii
│   └── quickshell/ii/
│       ├── services/GitHub.qml
│       ├── scripts/github/fetch.py
│       └── modules/ii/sidebarLeft/github/*.qml
├── patches/                           ← diffs unificados contra el commit base cbd6bd02 + baseline.sha256
└── scripts/                           ← lib.sh, apply.sh, revert.sh, verify.sh
```

## Regla de oro de este proyecto

```
~/.config/hypr/hyprland.lua, hyprland/*.lua   → NUNCA editar (upstream)
~/.config/hypr/custom/*.lua                   → archivos oficiales para personalizar (no se sobrescriben)
~/.config/quickshell/ii/modules/**            → solo archivos nuevos + 1 parche mínimo documentado
~/.config/quickshell/ii/services/GitHub.qml   → archivo nuevo (no hay que registrar nada)
~/.config/illogical-impulse/config.json       → no editar a mano; no meter claves que Config.qml no declare
```

## Uso (cuando se apruebe la instalación)

```bash
cd ~/Documentos/"Proyecto predeterminado"/ii-github-tab
./scripts/apply.sh --dry-run   # simula: no modifica nada
./scripts/apply.sh             # backup + copia overlay + parches (idempotente)
./scripts/verify.sh            # comprueba estado; no modifica nada
./scripts/revert.sh            # restaura upstream y retira los archivos nuevos
```

Tras aplicar, reiniciar el shell con `Ctrl+Super+R`. El token PAT se guarda en el keyring del sistema
(`secret-tool`, servicio `ii-github-tab`) desde el engranaje de la pestaña; nunca se escribe en JSON ni
se pasa por argumentos de proceso. La configuración propia vive en
`~/.config/illogical-impulse/github/config.json` (`enabled`, `username`, `refreshInterval`).

## Próximo paso

Probar el QML en una copia aislada de Quickshell (con el shell principal detenido) y, con el visto bueno
del usuario, ejecutar `./scripts/apply.sh` y reiniciar con `Ctrl+Super+R`.
