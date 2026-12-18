# 02 · Arquitectura de end-4 (`ii`) en Quickshell

Ruta base: `~/.config/quickshell/ii/`

## Origen y actualizaciones

- El repo de dots está clonado en `~/.cache/dots-hyprland` (remote `end-4/dots-hyprland`, commit base `cbd6bd02`).
- El instalador copia `dots/.config/...` sobre `~/.config/...` con `rsync -a` (sin `--delete`), y registra
  lo instalado en `~/.config/illogical-impulse/installed_listfile`; el backup de clashing files va a
  `~/ii-original-dots-backup/`.
- Consecuencias:
  - **Archivos nuevos** bajo `~/.config/quickshell/ii/` (carpetas nuevas) **no se borran** en updates.
  - **Archivos upstream modificados** (p. ej. `SidebarLeftContent.qml`) **se sobrescriben** en el próximo update.
  - `~/.config/illogical-impulse/config.json` es de usuario y no lo toca el instalador.
  - Los archivos del repo en `~/.cache/dots-hyprland` no son los que usa Quickshell en ejecución;
    los activos son los de `~/.config/quickshell/ii/`.

## Punto de entrada: `shell.qml`

- Pragmas: `UseQApplication`, `QS_NO_RELOAD_POPUP=1`, `QT_QUICK_CONTROLS_STYLE=Basic`, etc.
- `ShellRoot` con:
  - `ReloadPopup {}` y cargas iniciales (`MaterialThemeLoader`, `Hyprsunset`, `FirstRunExperience`,
    `ConflictKiller`, `Cliphist`, `Wallpapers`, `Updates`).
  - `families: ["ii", "waffle"]` y `cyclePanelFamily()` (IPC `panelFamily.cycle`).
  - `PanelFamilyLoader` para `ii` → `IllogicalImpulseFamily` y `waffle` → `WaffleFamily`.
  - `IpcHandler target: "panelFamily"` y `GlobalShortcut panelFamilyCycle`.

## Familia `ii`: `panelFamilies/IllogicalImpulseFamily.qml`

`Scope` con `PanelLoader` para cada módulo de `modules/ii/`:
Bar, Background, Cheatsheet, Dock, Lock, MediaControls, NotificationPopup, OnScreenDisplay,
OnScreenKeyboard, Overlay, Overview, Polkit, RegionSelector, ScreenCorners, ScreenTranslator,
SessionScreen, **SidebarLeft**, SidebarRight, VerticalBar, WallpaperSelector.

`PanelLoader` (en `panelFamilies/PanelLoader.qml`) es un `LazyLoader` que solo se activa cuando
`Config.ready` y `Config.options.panelFamily === "ii"` (y su `extraCondition`).

## La barra

`modules/ii/bar/Bar.qml` → `Variants` por monitor → `LazyLoader` con `PanelWindow`
(`WlrLayershell.namespace: "quickshell:bar"`, anclada arriba o abajo, mask/región de hover).

`modules/ii/bar/BarContent.qml` se divide en:

- **Izquierda** (`barLeftSideMouseArea`): scroll = brillo; clic izq. = toggle `GlobalStates.sidebarLeftOpen`;
  contiene `LeftSidebarButton` (icono de distro; visible si AI, traductor o anime están activos) y `ActiveWindow`.
- **Centro**: `BarGroup` con `Resources` + `Media` | `Workspaces` (clic der. = overview) |
  `ClockWidget` + `UtilButtons` + `BatteryIndicator` (clic = toggle `sidebarRightOpen`).
- **Derecha** (`barRightSideMouseArea`): scroll = volumen; contiene el botón de sidebar derecho con
  indicadores (mute, mic, teclado, notificaciones, red, bluetooth), `SysTray` y `WeatherBar`.

`UtilButtons.qml` son botones circulares pequeños tipo `CircleUtilButton` (screenshot, record, color picker,
teclado, mic, dark mode, perfil de energía), activados por opciones `Config.options.bar.utilButtons.*`.

## Sidebar izquierdo (donde irá la pestaña)

- `modules/ii/sidebarLeft/SidebarLeft.qml`:
  - `PanelWindow` anclado a la izquierda (`quickshell:sidebarLeft`), visible según `GlobalStates.sidebarLeftOpen`,
    ancho `Appearance.sizes.sidebarWidth` (460) o `sidebarWidthExtended` (750, `Ctrl+O`), `Ctrl+D` desacopla a
    `FloatingWindow`, `Ctrl+P` fija (exclusiveZone).
  - IPC `target: "sidebarLeft"` con `toggle()`, `open()`, `close()`; `GlobalShortcut` `sidebarLeftToggle`,
    `sidebarLeftOpen`, `sidebarLeftClose`, `sidebarLeftToggleDetach`.
- `modules/ii/sidebarLeft/SidebarLeftContent.qml`:
  - Propiedades de features: `aiChatEnabled`, `translatorEnabled`, `animeEnabled`, `animeCloset`.
  - `tabButtonList` (array de `{icon, name}`) → alimenta `Toolbar`/`ToolbarTabBar`.
  - `SwipeView` (id `swipeView`) con `contentChildren` en un array **condicional y en el mismo orden** que
    `tabButtonList`; `currentIndex` sincronizado con `tabBar.currentIndex`.
  - Pestañas actuales: `AiChat`, `Translator`, `Anime`, más un placeholder si no hay ninguna activa.
  - Soporte `Ctrl+PageUp/PageDown` para cambiar de pestaña.
- Módulos de pestaña: `modules/ii/sidebarLeft/aiChat/`, `translator/`, `anime/` (subcarpetas autocontenidas).

## Estado global, config y estado persistente

- `GlobalStates.qml` (singleton): `barOpen`, `sidebarLeftOpen`, `sidebarRightOpen`, `overviewOpen`,
  `screenLocked`, etc. **No hace falta añadir estados nuevos** para la pestaña: reutiliza `sidebarLeftOpen`.
- `modules/common/Config.qml` (singleton `Config`):
  - Lee/escribe `~/.config/illogical-impulse/config.json` mediante `FileView` + `JsonAdapter`
    (`configOptionsJsonAdapter`). Las opciones se declaran como `property JsonObject ...` anidadas
    (p. ej. `sidebar`, `bar`, `policies`, `ai`, `appearance`).
  - **Importante**: el `JsonAdapter` solo conoce las propiedades declaradas. Si se escribe una clave
    "desconocida" a mano en `config.json`, al reescribirse el archivo (cualquier cambio desde ajustes)
    se pierde. Por eso, en Fase 1 la config de GitHub irá en **su propio archivo**
    (`~/.config/illogical-impulse/github/config.json`) y solo si se decide integrarla en la app de ajustes
    se añadirían las propiedades a `Config.qml`.
  - El archivo se escribe con retardo (`readWriteDelay`) y `writeAdapter()`.
- `Persistent.qml`: estado no crítico en `~/.local/state/quickshell/user/...` (p. ej. `states.json`).
- `modules/common/Directories.qml`: rutas XDG útiles (`Directories.config`, `Directories.state`,
  `Directories.cache`, `Directories.shellConfig = ~/.config/illogical-impulse`, `Directories.shellConfigPath`).
  - `Directories.state` corresponde a `~/.local/state/quickshell` (p. ej. `.../user/todo.json`).
  - `Directories.shellConfig` = `~/.config/illogical-impulse`.
- `modules/common/Appearance.qml`: paleta Material 3 (`Appearance.colors.colLayer0/1/2`, `colPrimary`,
  `colOnLayer...`), tipografías (`Appearance.font.pixelSize.*`, `fontFamily.*`), radios
  (`Appearance.rounding.*`), tamaños (`Appearance.sizes.sidebarWidth`, etc.) y animaciones
  (`Appearance.animation.*`). Todo widget nuevo debe usar estas propiedades para respetar el tema claro/oscuro
  y la paleta dinámica del wallpaper.

## Servicios (`services/`)

- Se importan con `import qs.services` (import de directorio: cada `Foo.qml` con `pragma Singleton` es
  accesible como `Foo`). Un archivo nuevo `services/GitHub.qml` queda disponible automáticamente, sin
  registro adicional.
- Patrones usados por los servicios existentes:
  - `Process` + `StdioCollector` / `SplitParser` para comandos (`curl`, `jq`, scripts, ...).
  - `FileView` + `JsonAdapter` para persistir JSON (ver `Updates.qml`, `Weather.qml`, `Persistent.qml`).
  - `Timer` para refresco periódico condicionado a `Config.ready`.
  - `KeyringStorage.qml` (singleton) guarda secretos en el keyring vía `secret-tool`
    (`application: illogical-impulse`). Alternativa directa: `secret-tool lookup/store` desde un `Process`.
- Ejemplos: `Weather.qml` (curl + jq + refresco), `Updates.qml` (checkupdates), `GoogleCloud.qml`/`gCloud`
  (tokens), `MprisController.qml`, `LauncherApps.qml`.

## Widgets y estilo reutilizables (`modules/common/widgets/`)

`StyledFlickable`, `StyledText`, `MaterialSymbol`, `CustomIcon`, `RippleButton`, `ToolbarTabButton`,
`ToolbarTabBar`, `ContentPage`, `ContentSection`, `StyledProgressBar`, `Pill`, `Revealer`,
`StyledToolTip`, `ButtonGroup`, `NavigationRail*`, `Dialog*`, `WindowDialog*`, etc.

## Recarga y pruebas

- Quickshell recarga en caliente los QML modificados (`ReloadPopup.qml`).
- Reinicio completo del shell: `Ctrl+Super+R` (`killall ydotool qs quickshell; qs -c $qsConfig &`).
- Instancia activa ahora mismo: `qs -c ii` (PID visto al analizar).
- Para pruebas aisladas se puede usar otra config de Quickshell (p. ej. copia `ii-test` y `qs -c ii-test`),
  pero **no debe correr a la vez que `ii`** porque habría dos barras/layer-shell duplicados.
