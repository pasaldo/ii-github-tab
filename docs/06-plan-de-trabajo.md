# 06 · Plan de trabajo y decisiones pendientes

## Fases

### Fase 0 — Análisis y diseño (COMPLETADA)
- [x] Inspeccionar Hyprland (Lua) y end-4 (`ii`) en Quickshell.
- [x] Detectar mecanismo de actualización (`rsync -a` del repo en `~/.cache/dots-hyprland`).
- [x] Documentar arquitectura, puntos de integración y estrategia anti-rotura.
- [x] Definir diseño funcional de la pestaña GitHub.
- [x] Crear esta carpeta de proyecto (sin tocar `~/.config`).

### Fase 1 — Implementación local (pendiente de aprobación)
- [ ] Crear esqueleto en `overlay/`:
  - `overlay/quickshell/ii/services/GitHub.qml`
  - `overlay/quickshell/ii/modules/ii/sidebarLeft/github/*.qml`
  - `overlay/quickshell/ii/assets/icons/github-symbolic.svg` (si se usa SVG)
- [ ] Script auxiliar de consulta (curl/jq o Python) con token por stdin/keyring y salida JSON agregada.
- [ ] Crear `patches/sidebar-left-content.patch` (y opcional `left-sidebar-button.patch`) contra
      `SidebarLeftContent.qml` de `cbd6bd02`, con `patches/baseline.sha256`.
- [ ] Escribir `scripts/apply.sh`, `scripts/revert.sh`, `scripts/verify.sh`.
- [ ] Probar primero en copia aislada (`~/.config/quickshell/ii-gh-test`, con `qs` principal detenido)
      o aplicar con `revert` listo.
- [ ] Validar checklist de `docs/04-estrategia-anti-rotura.md`.
- [ ] Instalar (aplicar), reiniciar con `Ctrl+Super+R` y probar en la sesión real.

### Fase 2 — Ampliaciones (opcional)
- [ ] Notificaciones (solo lectura) y actividad reciente.
- [ ] Grafo de contribuciones (GraphQL).
- [ ] Atajo dedicado en `~/.config/hypr/custom/keybinds.lua` (p. ej. abrir sidebar + seleccionar GitHub).
      Requeriría un pequeño IPC handler o `GlobalShortcut` en el QML nuevo.
- [ ] Integrar opciones en app de ajustes (`Config.qml` + `modules/settings/ServicesConfig.qml`), si se
      prefiere sobre la config propia.
- [ ] Tests de actualización de end-4: `verify.sh` → `apply.sh`.

## Decisiones pendientes (para pasar a Fase 1)

1. **Autenticación**: ¿token PAT en keyring (recomendado), `gh` CLI (habría que instalarlo) o solo modo
   público? ¿Se quieren repos privados y notificaciones?
2. **Alcance del MVP**: ¿solo perfil + repos, o también notificaciones/actividad/contribuciones desde ya?
3. **Dónde configurar**: ¿ajustes dentro de la pestaña (recomendado, 0 cambios en `Config.qml`) o también
   en la app de ajustes de end-4?
4. **Nombre/icono de la pestaña**: "GitHub" con icono genérico (`code`) o SVG de marca propio.
5. **Visibilidad por defecto**: ¿pestaña siempre visible o activada manualmente en su config?

## Mapa rápido de archivos del proyecto

```
ii-github-tab/
├── docs/        (esta documentación)
├── overlay/     (espejo de ~/.config que se poblará en Fase 1)
└── scripts/     (apply/revert/verify de Fase 1)
```
