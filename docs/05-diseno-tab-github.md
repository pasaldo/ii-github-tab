# 05 · Diseño de la pestaña GitHub

## Objetivo

Ver el estado de la cuenta de GitHub dentro del sidebar izquierdo: perfil, métricas, panel de
contribuciones, actividad reciente y repositorios, con estética end-4 (Material 3, paleta dinámica,
claro/oscuro).

## Autenticación

| Método | Pros | Contras | Recomendación |
|---|---|---|---|
| Token PAT en keyring | Funciona ya (`secret-tool` presente); control de scopes | Hay que crear el token en GitHub | **Fase 1** |
| `gh` CLI (`gh auth token`) | Cómodo si se instala `gh` | No está instalado ahora | Soportarlo si existe |
| Anónimo (sin token) | Cero configuración | 60 req/h, solo datos públicos, sin eventos privados | Fallback |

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
| Repos | `GET /user/repos?sort=updated&per_page=12` o `GET /users/{login}/repos?...` | name, description, language, stargazers_count, forks_count, private, archived, updated_at, html_url |
| Notificaciones | `GET /notifications` (requiere token + scope) | Solo mostrar contador/lista; no modificar |
| Eventos/actividad | `GET /users/{login}/events?per_page=20` (con token, incluye eventos privados propios) o `GET /users/{login}/events/public?per_page=20` (público) | Se normalizan a `{icon, summary, detail, repo, url, timestamp}` en español; se muestran 6 y "Ver más actividad" despliega los 20 |
| Rate limit | Cabeceras `x-ratelimit-remaining`, `x-ratelimit-reset`, `x-ratelimit-limit` de cada respuesta | Mostrar aviso si queda poco; backoff |
| Contribuciones | `GET https://github.com/users/{login}/contributions` (HTML público) | Se parsean celdas `data-date`/`data-level` (grid 7 días × 53 semanas) y tooltips para el conteo exacto por día + total "N contributions in the last year"; no consume cuota de la API y no requiere token |

- Paginación: `per_page=12` en repositorios y `per_page=20` en eventos; "abrir perfil" enlaza a GitHub.
  El script implementado es `scripts/github/fetch.py` (Python stdlib), que devuelve un único objeto JSON
  por stdout. En modo público son 3 peticiones a la API (perfil, repos, eventos) + la página HTML de
  contribuciones; con token, 3 peticiones (eventos privados incluidos) + la página HTML.
- Peticiones en un solo proceso (script `curl` + `jq` o un pequeño script Python) que devuelva un JSON
  agregado, para no lanzar 5 procesos por refresco; alternativa: un `Process` por endpoint. Decidir en Fase 1;
  preferible un script auxiliar (`scripts/github/fetch.py`, ya implementado) o `curl` con `-K -` para el token.
- Apertura de enlaces: `Qt.openUrlExternally(url)` (o `Quickshell.execDetached(["xdg-open", url])`).

## Servicio `GitHub.qml` (singleton)

Responsabilidades y API propuesta (se implementa en Fase 1):

```qml
pragma Singleton
// propiedades principales
property bool enabled: true          // solo config.json (no switch en la UI)
property bool ready: false
property bool loading: false
property bool authenticated: false
property string error: ""            // "", "no-token", "auth", "rate-limit", "not-found", "network", "http", "unknown"
property string errorDetail: ""
property var profile: ({})
property var repos: []
property var events: []              // eventos normalizados (icon, summary, detail, url, timestamp)
property var contributions: null     // { total, from, to, weeks: [[7 celdas] × 53] } o null
property var rate: ({})              // limit, remaining, reset (epoch s)
property int cacheSchema: 2          // invalida cachés antiguas (Fase 1) y refresca al abrir
property double lastUpdated: 0       // epoch ms
property double lastAttempt: 0
property bool hasCache: false
property int refreshInterval: 10     // minutos (1–1440)

function refresh()                   // consulta en red (si no está ya cargando)
function ensureFresh()               // refresca si toca por intervalo/errores
function saveToken(value)            // secret-tool store por stdin
function clearToken()
function setUsername(value)          // guarda y refresca
function setRefreshInterval(minutes)
// setEnabled(bool) existe por si se integra en ajustes en Fase 2
```

- **Refresco**: `ensureFresh()` al abrir la pestaña por primera vez (lazy), botón manual y `Timer`
  configurable (por defecto **10 min**) **solo si la pestaña está visible/activa**. El estado no depende
  de `Config.ready`.
- **Caché**: `~/.local/state/quickshell/user/github/cache.json` vía `Directories.state + "/user/github"`; se
  muestra al instante y se revalida en segundo plano. Contiene perfil, repositorios, eventos,
  contribuciones, avisos y rate limit (`schema: 2`): nunca el token. Una caché anterior sin `schema` se
  considera obsoleta y se refresca al abrir la pestaña.
- **Fallos parciales**: si fallan los eventos o el parseo de contribuciones se añade `"events"` o
  `"contributions"` a `warnings` y el resto de la pestaña sigue funcionando con su tarjeta de aviso.
- **Config**: `~/.config/illogical-impulse/github/config.json` con `FileView` + `JsonAdapter` propios
  (`enabled`, `username`, `refreshInterval`). `enabled: false` (requiere reiniciar el shell) oculta la
  pestaña; no se ofrece interruptor dentro de la propia pestaña porque al ocultarla se perdería el acceso
  a sus ajustes.
- **Errores**: no lanzar excepciones no capturadas; estados QML explícitos; si `curl` falla o devuelve 401/403,
  mantener últimos datos y mostrar banner discreto.
- **Sin dependencias nuevas obligatorias**: `curl` y `jq` ya están instalados; `python3` disponible para el
  script auxiliar. Evitar requerir `gh` o `secret-tool` para el modo público.

## UI propuesta (Fase 1)

```
┌──────────────────────────────────────────┐
│ [avatar]  Nombre           [↻][↗][⚙]    │  ← GithubProfileHeader
│           @login · bio breve             │
│  ┌────────┐ ┌────────┐ ┌────────┐        │
│  │ Repos  │ │Seguid. │ │Sigui.  │        │  ← GithubStatCard
│  └────────┘ └────────┘ └────────┘        │
│  ┌────────────────────────────────────┐  │
│  │ Contribuciones   138 en el año     │  │
│  │ ▪▪▪▪▪▪▪▪▪▪▪▪▪▪▪▪▪▪▪▪▪▪▪▪▪▪▪▪▪▪  │  │  ← GithubContributions (heatmap 7×53)
│  │ Menos ▪▪▪▪▪ Más   18 dic · 3 contr.│  │     hover por día (fecha + contribuciones)
│  └────────────────────────────────────┘  │
│  ┌────────────────────────────────────┐  │
│  │ Actividad reciente        20 eventos│ │
│  │ (commit) Envió cambios a main…     │  │  ← GithubActivityList / GithubActivityItem
│  │          hace 2 h                  │  │     filas clicables (abren GitHub)
│  │ (merge)  Fusionó el pull request…  │  │     6 visibles + "Ver más actividad (14)"
│  └────────────────────────────────────┘  │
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
- El componente `GithubSettings.qml` (token, usuario público, intervalo, enlaces a tokens de GitHub) se
  abre como overlay dentro de la página desde el engranaje del header; no modifica la app de ajustes global.
  Incluye estados de feedback para guardar/borrar token. Para ocultar la pestaña se edita `enabled` en
  `github/config.json` y se reinicia el shell.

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
- **Ampliación implementada (18/12/2026)**: panel de contribuciones (calendario HTML público) y actividad
  reciente normalizada (20 eventos, 6 visibles + "ver más").
- **Fase 2 pendiente**: notificaciones (solo lectura), atajo de teclado opcional en
  `~/.config/hypr/custom/keybinds.lua` para abrir directo la pestaña e integración opcional con
  `Config.qml`/ajustes.
