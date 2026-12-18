# ii-github-tab

Pestaña de GitHub para el sidebar izquierdo del shell **end-4 (`ii`)** sobre Hyprland (CachyOS).

> **Estado actual: Fase 0 — análisis y diseño.**
> Todavía **no se ha modificado nada** en `~/.config`. Este repositorio solo contiene la
> documentación de arquitectura, los puntos de integración detectados y la estrategia para
> integrar la pestaña sin romper funcionalidades existentes ni las actualizaciones de end-4.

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
3. **Un único punto de parche upstream** en fase 1: añadir la pestaña en `SidebarLeftContent.qml`
   (lista de botones + `contentChildren` del `SwipeView`). Opcionalmente un segundo parche mínimo en
   `LeftSidebarButton.qml` solo si todas las demás pestañas están desactivadas.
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
├── overlay/                           ← (vacío) espejo de los archivos que se instalarán en Fase 1
└── scripts/                           ← (vacío) apply / revert / verify que se escribirán en Fase 1
```

## Regla de oro de este proyecto

```
~/.config/hypr/hyprland.lua, hyprland/*.lua   → NUNCA editar (upstream)
~/.config/hypr/custom/*.lua                   → archivos oficiales para personalizar (no se sobrescriben)
~/.config/quickshell/ii/modules/**            → solo archivos nuevos + 1 parche mínimo documentado
~/.config/quickshell/ii/services/GitHub.qml   → archivo nuevo (no hay que registrar nada)
~/.config/illogical-impulse/config.json       → no editar a mano; no meter claves que Config.qml no declare
```

## Próximo paso

Revisar `docs/03-puntos-de-integracion.md` y `docs/06-plan-de-trabajo.md`, confirmar las decisiones
pendientes (método de autenticación, secciones a mostrar y si se quiere o no tocar `Config.qml`) y pasar
a la Fase 1: crear el esqueleto en `overlay/` y los scripts, aún sin instalarlo.
