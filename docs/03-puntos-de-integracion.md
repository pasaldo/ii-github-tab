# 03 · Puntos de integración

Objetivo: una pestaña que muestre la cuenta de GitHub dentro de la barra/shell original de end-4.

## Opciones evaluadas

### Opción A — Nueva pestaña en el sidebar izquierdo (RECOMENDADA)

El sidebar izquierdo ya es un contenedor de pestañas (`AI`, `Translator`, `Anime`) con `ToolbarTabBar` +
`SwipeView`, scroll, atajos, foco, desacople y pin. Añadir GitHub ahí reutiliza todo y encaja con la UX.

**Archivos nuevos (no tocan nada existente):**

| Archivo destino | Contenido |
|---|---|
| `~/.config/quickshell/ii/services/GitHub.qml` | Singleton: auth, llamadas API, caché, estado, rate limit |
| `~/.config/quickshell/ii/modules/ii/sidebarLeft/github/GithubPage.qml` | Página raíz de la pestaña |
| `.../github/GithubProfileHeader.qml` | Avatar, nombre, login, bio y botones (refrescar/abrir/ajustes) |
| `.../github/GithubStatCard.qml` | Tarjetas de métricas (repositorios, seguidores, siguiendo) |
| `.../github/GithubContributions.qml` | Panel de contribuciones: calendario de 53 semanas, total del último año y detalle por día al pasar el cursor |
| `.../github/GithubActivityList.qml` / `GithubActivityItem.qml` | Actividad reciente normalizada (push, PRs, issues, estrellas…) con "ver más" |
| `.../github/GithubRepoList.qml` / `GithubRepoItem.qml` | Lista de repositorios recientes |
| `.../github/GithubSettings.qml` | Token, usuario público e intervalo desde la propia pestaña |
| `~/.config/illogical-impulse/github/config.json` | Config propia (se crea al guardar) |
| `~/.local/state/quickshell/user/github/cache.json` | Caché de perfil, repositorios, eventos y contribuciones (se crea solo) |
| `~/.config/quickshell/ii/scripts/github/fetch.py` | Script auxiliar (Python stdlib) que consulta la API y devuelve un JSON |
| `assets/icons/github-symbolic.svg` | **Ya existe upstream**: se reutiliza en el header; no se crea archivo nuevo |

**Punto de parche upstream (1 archivo):**

`~/.config/quickshell/ii/modules/ii/sidebarLeft/SidebarLeftContent.qml`

Cambios conceptuales mínimos:

1. Una propiedad para activar la pestaña (leída de la config propia del servicio `GitHub`, no de
   `Config.options`, para no tocar `Config.qml`):
   ```qml
   property bool githubEnabled: GitHub.enabled   // por defecto true
   ```
2. Añadir la entrada al final de `tabButtonList`:
   ```qml
   ...(root.githubEnabled ? [{"icon": "code", "name": "GitHub"}] : [])
   ```
   (el icono exacto se decide en diseño: Material Symbol `code` / `data_object`, SVG propio o glifo Nerd Font).
3. Añadir la página al final de `contentChildren` del `SwipeView`, en el **mismo orden** que
   `tabButtonList` y con la misma condición:
   ```qml
   ...(root.githubEnabled ? [github.createObject()] : []),
   ```
   con su `Component { id: github; GithubPage {} }` junto a los componentes existentes.

Notas importantes de este archivo:
- `tabButtonList` y `contentChildren` se construyen con arrays condicionales paralelos; el orden debe
  coincidir siempre (si no, el índice de pestaña apunta a la página equivocada).
- El `placeholder` existente solo aparece cuando no hay ninguna pestaña; el parche corrige además el orden
  de `contentChildren` (`anime` solo si `animeEnabled && !animeCloset`, luego `github`, y `placeholder`
  solo si `tabButtonList.length === 0`).
- `onGithubEnabledChanged` recoloca `swipeView.currentIndex`/`tabBar.currentIndex` con `Qt.callLater` si
  la pestaña activa era GitHub al desactivarse, para no dejar índices fuera de rango.
- `Ctrl+PageUp/PageDown` y el indicador activo se calculan solos a partir de `tabButtonList`.

**Punto de parche 2 (incluido, una línea):**

`~/.config/quickshell/ii/modules/ii/bar/LeftSidebarButton.qml` → `visible: aiChatEnabled || translatorEnabled || animeEnabled || GitHub.enabled`.

Sin esto el icono de distro desaparecería si el usuario desactiva AI, traductor y anime pero deja GitHub
activo. Es un one-liner y el `verify.sh`/`apply.sh` lo tratan como los demás parches.

**Ventajas:** reutiliza barra + sidebar + atajos + tema; no ocupa espacio extra en la barra; 2-3 puntos de
parche triviales; fácil de revertir.

### Opción B — Botón en la barra + popup propio

- Añadir un botón en `UtilButtons.qml` (o `BarContent.qml` lado derecho) que abra un `Popup`/`FloatingWindow`.
- Requiere: nuevo componente, integración en `BarContent.qml`, manejo de foco/popup, estilos de barra.
- Más parches en archivos upstream más "calientes" (`BarContent.qml`, `UtilButtons.qml`) y más riesgo con
  actualizaciones; además la barra ya está llena de iconos.
- **No recomendada** salvo que se quiera un acceso de un clic sin abrir el sidebar.

### Opción C — Panel Quickshell independiente lanzado desde Hyprland

- Un `quickshell -p ~/ruta/GithubPanel.qml` propio lanzado desde `~/.config/hypr/custom/execs.lua` o un atajo.
- Cero cambios en `~/.config/quickshell/ii/` → inmune a updates de end-4.
- Contra: proceso Quickshell extra, no está integrado en la barra/sidebar, habría que duplicar tema/estilos
  (o importar `qs.modules.common`, que depende del root de config), y compite en foco/layer-shell.
- **Plan de respaldo** si en el futuro un update rompiera el parche de la Opción A.

## Resumen de archivos que se tocarían (Opción A)

| Archivo | Tipo | Riesgo | Sobrevive a updates de end-4 |
|---|---|---|---|
| `services/GitHub.qml` | Nuevo | Nulo | Sí (carpeta nueva, rsync sin `--delete`) |
| `modules/ii/sidebarLeft/github/*` | Nuevos | Nulo | Sí |
| `.../sidebarLeft/SidebarLeftContent.qml` | Parche mínimo | Bajo | **No** → reaplicar tras update |
| `.../bar/LeftSidebarButton.qml` | Parche 1 línea | Bajo | **No** → reaplicar tras update |
| `~/.config/illogical-impulse/github/config.json` | Nuevo (datos) | Nulo | Sí |
| `~/.config/hypr/custom/keybinds.lua` (opcional, atajo) | Zona de usuario | Nulo | Sí (nunca se sobrescribe) |

## Archivos que NO se deben tocar

- `~/.config/quickshell/ii/shell.qml`, `panelFamilies/*`, `modules/ii/bar/Bar.qml`, `GlobalStates.qml`,
  `modules/common/Config.qml`, `modules/settings/*`, `modules/common/Appearance.qml`.
- `~/.config/illogical-impulse/config.json` a mano.
- `~/.config/hypr/hyprland.lua` y `~/.config/hypr/hyprland/*.lua`.
- Tema, colores generados, `Persistent.qml` (`states.json`).

## Criterios de aceptación

- Con la pestaña añadida, AI / Translator / Anime siguen funcionando y conservan su orden.
- Si la config propia no existe o no hay token, la pestaña muestra estado vacío/guía y **no** rompe el
  arranque del shell ni el resto de pestañas.
- Desactivar GitHub en su config propia (`"enabled": false` en `github/config.json`, requiere reiniciar)
  elimina la pestaña y deja el sidebar exactamente como antes.
- `revert` devuelve los archivos upstream a su hash original.
