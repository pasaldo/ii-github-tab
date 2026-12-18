# 06 · Plan de trabajo y decisiones pendientes

## Fases

### Fase 0 — Análisis y diseño (COMPLETADA)
- [x] Inspeccionar Hyprland (Lua) y end-4 (`ii`) en Quickshell.
- [x] Detectar mecanismo de actualización (`rsync -a` del repo en `~/.cache/dots-hyprland`).
- [x] Documentar arquitectura, puntos de integración y estrategia anti-rotura.
- [x] Definir diseño funcional de la pestaña GitHub.
- [x] Crear esta carpeta de proyecto (sin tocar `~/.config`).

### Fase 1 — Implementación local (instalada el 18/12/2026)
- [x] Crear archivos en `overlay/`:
  - `overlay/quickshell/ii/services/GitHub.qml`
  - `overlay/quickshell/ii/modules/ii/sidebarLeft/github/*.qml`
  - `overlay/quickshell/ii/scripts/github/fetch.py`
  - (no se crea SVG: se reutiliza `assets/icons/github-symbolic.svg` existente)
- [x] Script auxiliar de consulta (Python stdlib): token vía `secret-tool`/`gh` sin pasar por argv,
      modo público con `--username`, salida JSON única y errores tipificados.
- [x] Crear `patches/sidebar-left-content.patch` y `patches/left-sidebar-button.patch` contra el commit
      base `cbd6bd02`, con `patches/baseline.sha256`.
- [x] Escribir `scripts/lib.sh`, `scripts/apply.sh`, `scripts/revert.sh`, `scripts/verify.sh`.
- [x] Probar `fetch.py`: modo sin token, usuario público (`octocat`), usuario inexistente y token inválido
      con `secret-tool` simulado por stub.
- [x] Probar `apply.sh`/`revert.sh`/`verify.sh` sobre una copia temporal (aplicar, reaplicar, verificar,
      revertir y comparar hashes originales).
- [x] Instalar con `apply.sh` y comprobar con `verify.sh` (aplicado en `~/.config/quickshell/ii`).
- [ ] Probar el QML en una copia aislada de Quickshell (con `qs` principal detenido) y revisar logs.
- [ ] Validar checklist de `docs/04-estrategia-anti-rotura.md` en la sesión real (tras reiniciar).

### Ampliación — Panel de contribuciones y actividad (implementada, pendiente de aplicar)
- [x] Extender `fetch.py`: eventos normalizados a español (`events`) y parseo del calendario público de
      contribuciones (`contributions`: total, rango y grid 7×53 con nivel y conteo por día).
- [x] Extender `GitHub.qml`: propiedades `events`/`contributions`, caché `schema: 2`, avisos parciales y
      helpers `formatNumber`/`formatDay`.
- [x] Nuevos componentes `GithubContributions.qml`, `GithubActivityList.qml` y `GithubActivityItem.qml`,
      integrados en `GithubPage.qml` (entre las métricas y los repositorios).
- [x] Probar `fetch.py`: modo autenticado (token del keyring), modo público con stubs de `secret-tool`/`gh`
      (`octocat`, `end-4`), usuario inexistente, normalizador con eventos sintéticos (push, PR, issue,
      release, fork, review, wiki, create, watch) y contribuciones con 0 y miles de aportes.
- [x] `qmllint` sobre todo el overlay sin errores de sintaxis (solo avisos de tipos `qs.*`/`Appearance`).
- [ ] Sincronizar con `./scripts/apply.sh`, verificar con `./scripts/verify.sh` y reiniciar con
      `Ctrl+Super+R`; validar visualmente el heatmap, el hover por día y la lista de actividad.

### Fase 2 — Ampliaciones (opcional)
- [ ] Notificaciones (solo lectura).
- [ ] Atajo dedicado en `~/.config/hypr/custom/keybinds.lua` (p. ej. abrir sidebar + seleccionar GitHub).
      Requeriría un pequeño IPC handler o `GlobalShortcut` en el QML nuevo.
- [ ] Integrar opciones en app de ajustes (`Config.qml` + `modules/settings/ServicesConfig.qml`), si se
      prefiere sobre la config propia.
- [ ] Tests de actualización de end-4: `verify.sh` → `apply.sh`.

## Decisiones acordadas para Fase 1

1. **Autenticación**: token PAT en keyring (`secret-tool`), con fallback a `gh auth token` si existe y a
   modo público (`username`) si no hay token. Ajustes incluye campo de usuario público.
2. **Alcance del MVP**: perfil + estadísticas (repos/seguidores/siguiendo) + 12 repos recientes + ajustes
   (token, usuario, intervalo). Ampliado el 18/12/2026 con panel de contribuciones y actividad reciente;
   las notificaciones quedan para Fase 2.
3. **Dónde configurar**: ajustes dentro de la pestaña sobre config propia; `Config.qml` intacto.
4. **Nombre/icono de la pestaña**: "GitHub" con Material Symbol `code`; logo de marca en el header con el
   `github-symbolic.svg` ya presente.
5. **Visibilidad**: visible por defecto (`enabled: true`); se puede ocultar editando `enabled: false` en
   `~/.config/illogical-impulse/github/config.json` y reiniciando. No hay interruptor en la UI para no
   perder el acceso a los ajustes al ocultar la única vía de configuración.

## Mapa rápido de archivos del proyecto

```
ii-github-tab/
├── docs/        (esta documentación)
├── overlay/     (espejo de ~/.config; se sincroniza con apply.sh)
├── patches/     (diffs mínimos contra el commit base + baseline.sha256)
└── scripts/     (lib/apply/revert/verify)
```
