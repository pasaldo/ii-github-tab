# 01 · Arquitectura de Hyprland (config en Lua)

Ruta base: `~/.config/hypr/`

## Árbol actual

```
~/.config/hypr/
├── hyprland.lua                     ← punto de entrada (lo carga Hyprland)
├── hyprland/
│   ├── lib/init.lua                 ← helpers globales (HOME, is_file_exists, create_if_not_exists, workspace_in_group)
│   ├── services/init.lua            ← require("hyprland/services/create_custom_config")
│   ├── services/create_custom_config.lua  ← crea custom/*.lua si faltan al arrancar
│   ├── shellOverrides/main.lua      ← gestionado por el shell; NO editar
│   ├── variables.lua                ← variables por defecto (qsConfig = "ii", terminal, browser, ...)
│   ├── env.lua                      ← variables de entorno
│   ├── execs.lua                    ← hl.on("hyprland.start", ...) → lanza `qs -c $qsConfig`, hypridle, etc.
│   ├── general.lua                  ← ajustes generales
│   ├── rules.lua                    ← windowrules
│   ├── colors.lua                   ← colores generados
│   └── keybinds.lua                 ← atajos (Super+A/O/B sidebar izq., Super+N sidebar der., Ctrl+Super+R reinicia qs)
├── custom/                          ← zona de usuario, nunca la sobrescriben las actualizaciones
│   ├── env.lua
│   ├── execs.lua                    ← añade `waywallen-layer-shell` y restauración de wallpaper
│   ├── general.lua
│   ├── keybinds.lua                 ← atajo de ejemplo: Ctrl+Super+Alt+Slash
│   ├── rules.lua
│   ├── variables.lua
│   └── scripts/                     ← scripts propios del usuario
├── monitors.lua                     ← (opcional, cargado al final por hyprland.lua)
├── workspaces.lua                   ← (opcional, cargado al final por hyprland.lua)
├── monitors.conf / workspaces.conf  ← legado/otros usos
└── hypridle.conf                    ← idle/lock/suspend
```

> No existe `hyprland.conf`: esta instalación de end-4 usa la configuración Lua. Crear un
> `hyprland.conf` o editar `hyprland.lua` no es el camino y puede entrar en conflicto con el instalador.

## Orden de carga (`hyprland.lua`)

1. `hyprland.lib` (helpers) y `hyprland.services` (crea los `custom/*.lua` que falten).
2. `hyprland.env`.
3. `custom.env` (si existe).
4. Defaults: `hyprland.execs`, `hyprland.general`, `hyprland.rules`, `hyprland.colors`, `hyprland.keybinds`.
5. Overrides de usuario (si existen): `custom.execs`, `custom.general`, `custom.rules`, `custom.keybinds`.
6. `workspaces.lua` y `monitors.lua` (si existen).
7. `hyprland.shellOverrides.main` — gestionado internamente por el shell. **No tocar.**

Detalle: `custom.variables` no se requiere en `hyprland.lua`; se carga desde `hyprland/keybinds.lua`
(`require("hyprland.variables")` + `require("custom.variables")`). Por eso las variables de usuario
destinadas a atajos deben ir en `custom/variables.lua`.

Las variables Lua son globales (`terminal`, `browser`, `settingsApp`, `qsConfig`, ...). `qsConfig`
vale `"ii"` y se usa en `execs.lua` para `qs -c $qsConfig` y en `keybinds.lua` para IPC (`qs -c $qsConfig ipc call ...`).

## Cómo se lanza el shell

En `hyprland/execs.lua`, dentro de `hl.on("hyprland.start", ...)`:

```lua
hl.exec_cmd("qs -c $qsConfig")          -- arranca Quickshell con la config "ii"
hl.exec_cmd("hypridle")
...
```

Y en `hyprland/keybinds.lua`:

```lua
hl.bind("CTRL + SUPER + R", hl.dsp.exec_cmd("killall ydotool qs quickshell; qs -c $qsConfig &"),
    { description = "Shell: Restart widgets" })
hl.bind("SUPER + A", hl.dsp.global("quickshell:sidebarLeftToggle"), ...)
hl.bind("SUPER + ALT + A", hl.dsp.global("quickshell:sidebarLeftToggleDetach"))
hl.bind("SUPER + N", hl.dsp.global("quickshell:sidebarRightToggle"), ...)
hl.bind("SUPER + I", hl.dsp.exec_cmd(settingsApp), ...)
```

## Dónde SÍ se puede tocar sin romper actualizaciones

Solo en `~/.config/hypr/custom/`:

- `custom/keybinds.lua` → atajos nuevos (p. ej. abrir directamente la pestaña GitHub con un `qs -c ii ipc call`).
- `custom/execs.lua` → procesos al iniciar.
- `custom/env.lua` → variables de entorno (p. ej. si se decidiera una variable no sensible).
- `custom/general.lua`, `custom/rules.lua`, `custom/variables.lua`.

Los `custom/*.lua` no los sobrescribe el instalador (solo los crea si no existen). Ver
`docs/04-estrategia-anti-rotura.md`.

## Relevante para este proyecto

- La pestaña GitHub vivirá en Quickshell, no en Hyprland: **no hace falta tocar nada de Hyprland**
  para la Fase 1. El sidebar izquierdo ya se abre con `Super+A`.
- Si más adelante se quiere un atajo dedicado (p. ej. abrir el sidebar y seleccionar la pestaña GitHub),
  se añade **solo** en `~/.config/hypr/custom/keybinds.lua` usando los IPC handlers existentes
  (`qs -c ii ipc call sidebarLeft open`) más, si hiciera falta, un IPC handler nuevo en el QML.
- Para recargar Hyprland tras editar `custom/keybinds.lua`: `hyprctl reload`.
- Para reiniciar el shell tras cambios QML: `Ctrl+Super+R` (o el propio hot-reload de Quickshell).
