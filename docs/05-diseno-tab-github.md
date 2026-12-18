# 05 · Diseño de la pestaña GitHub

## Objetivo

Ver el estado de la cuenta de GitHub dentro del sidebar izquierdo: perfil, métricas, repositorios y
actividad/notificaciones, con estética end-4 (Material 3, paleta dinámica, claro/oscuro).

## Autenticación

| Método | Pros | Contras | Recomendación |
|---|---|---|---|
| Token PAT en keyring | Funciona ya (`secret-tool` presente); control de scopes | Hay que crear el token en GitHub | **Fase 1** |
| `gh` CLI (`gh auth token`) | Cómodo si se instala `gh` | No está instalado ahora | Soportarlo si existe |
| Anónimo (sin token) | Cero configuración | 60 req/h, solo datos públicos, sin notificaciones/privados/contribuciones precisas | Fallback |

- PAT recomendado: **fine-grained** de solo lectura (perfil público, repos públicos) o clásico con
  `read:user`, `repo` (si se quieren privados), `notifications` (si se quieren notificaciones).
  No solicitar `write` en Fase 1; no se harán acciones de escritura (ni marcar notificaciones como leídas).
- Flujo UX: estado vacío → instrucciones + enlace `https://github.com/settings/tokens` + campo para pegar
  el token (se guarda en keyring y se limpia del campo) → o botón "usar `gh` si está disponible" →
  o "continuar en modo público" (introduce usuario).
- Guardado: `secret-tool store --label="ii-github-tab" service ii-github-tab username <login>`;
  recuperación con `secret-tool lookup service ii-github-tab`.
- Login: si hay token, `GET /user` da el login; si es anónimo, se pide usuario en la config.

## Endpoints (REST v3 + GraphQL puntual)

Base: `https://api.github.com` con cabeceras `Accept: application/vnd.github+json`,
`X-GitHub-Api-Version: 2022-11-28`, `User-Agent: ii-github-tab`.

| Dato | Endpoint | Notas |
|---|---|---|
| Perfil | `GET /user` (autenticado) o `GET /users/{login}` | avatar_url, name, login, bio, public_repos, followers, following, html_url |
| Repos | `GET /user/repos?sort=updated&per_page=10` o `GET /users/{login}/repos?...` | name, description, language, stargazers_count, forks_count, private, updated_at, html_url |
| Notificaciones | `GET /notifications` (requiere token + scope) | Solo mostrar contador/lista; no modificar |
| Eventos/actividad | `GET /users/{login}/events/public?per_page=10` | Push/PR/issues recientes |
| Rate limit | Cabeceras `x-ratelimit-remaining`, `x-ratelimit-reset`, `x-ratelimit-limit` de cada respuesta | Mostrar aviso si queda poco; backoff |
| Contribuciones | GraphQL `contributionsCollection` (`from`, `to`) | Requiere token; opcional Fase 2 |

- Paginación: en Fase 1 limitar a `per_page=10..20`; "ver más en GitHub" enlaza al perfil.
- Peticiones en un solo proceso (script `curl` + `jq` o un pequeño script Python) que devuelva un JSON
  agregado, para no lanzar 5 procesos por refresco; alternativa: un `Process` por endpoint. Decidir en Fase 1;
  preferible un script auxiliar `scripts/github-fetch.sh`/`.py` o `curl` con `-K -` para el token.
- Apertura de enlaces: `Qt.openUrlExternally(url)` (o `Quickshell.execDetached(["xdg-open", url])`).

## Servicio `GitHub.qml` (singleton)

Responsabilidades y API propuesta (se implementa en Fase 1):

```qml
pragma Singleton
// properties
property bool enabled: true
property bool ready: false
property bool loading: false
property string error: ""            // "", "no-token", "rate-limit", "network", "auth"
property var profile: ({})
property var repos: []
property var notifications: []
property int rateRemaining: -1
property string lastUpdated: ""
property string configPath: ...      // ~/.config/illogical-impulse/github/config.json
property string cachePath: ...       // ~/.local/state/quickshell/user/github/cache.json

function refresh(force: bool)        // carga caché primero, luego red
function saveToken(token: string)    // secret-tool store (enmascarado)
function clearToken()
function setUsername(login: string)
function openSettings() / popup controlado por la página
```

- **Refresco**: al abrir la pestaña por primera vez (lazy), botón manual y `Timer` configurable (por defecto
  15 min) **solo si la pestaña está visible/activa**; nunca antes de `Config.ready`.
- **Caché**: `~/.local/state/quickshell/user/github/cache.json` (o `Directories.state + "/user/github/cache.json"`),
  `chmod 600` por si acaso; se muestra al instante y se revalida en segundo plano.
- **Errores**: no lanzar excepciones no capturadas; estados QML explícitos; si `curl` falla o devuelve 401/403,
  mantener últimos datos y mostrar banner discreto.
- **Sin dependencias nuevas obligatorias**: `curl` y `jq` ya están instalados; `python3` disponible para el
  script auxiliar. Evitar requerir `gh` o `secret-tool` para el modo público.

## UI propuesta (Fase 1)

```
┌──────────────────────────────────────────┐
│ [avatar]  Nombre              [⚙] [↻]   │  ← GithubProfileHeader
│           @login · bio breve             │
│  ┌────────┐ ┌────────┐ ┌────────┐        │
│  │ Repos  │ │Seguid. │ │Notif.  │        │  ← GithubStatCard (RippleButton)
│  └────────┘ └────────┘ └────────┘        │
│  [Resumen] [Repos] [Actividad]           │  ← filtro interno opcional (no Toolbar principal)
│  ┌────────────────────────────────────┐  │
│  │ repo-nombre   ● Lua   ★ 12  ⑂ 3    │  │  ← GithubRepoList (StyledFlickable)
│  │ descripción corta…                 │  │
│  └────────────────────────────────────┘  │
│  …                                        │
│  Actualizado hace 2 min · API 58/60      │  ← pie
└──────────────────────────────────────────┘
```

- Todo dentro de `StyledFlickable` (patrón de `Translator`/`Anime`) porque el sidebar es de 460 px
  (750 px extendido) y el contenido puede superar la altura.
- Usar `Appearance.colors.*`, `Appearance.font.*`, `Appearance.rounding.*`, `RippleButton`, `StyledText`,
  `MaterialSymbol`; nada de colores/medidas hardcodeadas.
- Icono de pestaña: Material Symbols no tiene logo de GitHub. Opciones por orden: SVG propio en
  `assets/icons/github-symbolic.svg` + `CustomIcon` (se ve en `LeftSidebarButton`), o glifo Nerd Font
  (`JetBrains Mono NF` ya está configurado como `iconNerd`). La pestaña usa `materialSymbol` en
  `ToolbarTabButton`, así que un SVG requiere extender el delegate o aceptar un icono genérico (`code`,
  `terminal`, `bug_report`) en el botón y el logo en el header.
- El componente `GithubSettingsPopover.qml` (token, usuario público, intervalo, activar/desactivar pestaña,
  limpiar caché) se abre desde el engranaje del header; no modifica la app de ajustes global.

## Estados a cubrir

1. **Cargando** sin caché → indicador (`MaterialLoadingIndicator` o spinner existente).
2. **Sin configurar** → guía de token / modo público / botón ajustes.
3. **Token inválido (401)** → mensaje + botón para reemplazar token.
4. **Rate limit (403 con `x-ratelimit-remaining: 0`)** → mostrar `reset` en hora local y datos cacheados.
5. **Sin red / timeout** → datos cacheados + aviso "sin conexión".
6. **Cuenta pública sin token** → perfil y repos públicos; notificaciones ocultas.
7. **Privacidad**: no mostrar datos privados si no hay token; no registrar el token en logs.

## Fases de UI

- **Fase 1 (MVP)**: perfil + stats + lista de repos + ajustes básicos (token/usuario/intervalo) + caché.
- **Fase 2**: notificaciones, actividad reciente, grafo de contribuciones (GraphQL), atajo de teclado
  opcional en `~/.config/hypr/custom/keybinds.lua` para abrir directo la pestaña, integración opcional con
  `Config.qml`/ajustes.
