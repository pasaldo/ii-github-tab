# overlay/ — archivos nuevos que instala `scripts/apply.sh`

Esta carpeta replica la estructura de `~/.config/quickshell/ii/`:

```
overlay/quickshell/ii/
├── services/GitHub.qml                         # singleton (autodescubierto por import qs.services)
├── scripts/github/fetch.py                     # consulta API GitHub -> un JSON por stdout
└── modules/ii/sidebarLeft/github/
    ├── GithubPage.qml                          # página raíz (estados, refresco, overlay de ajustes)
    ├── GithubProfileHeader.qml                 # avatar, nombre, login, bio y acciones
    ├── GithubStatCard.qml                      # tarjeta de métrica
    ├── GithubRepoList.qml                      # cabecera + lista de repos
    ├── GithubRepoItem.qml                      # fila de repositorio clicable
    └── GithubSettings.qml                      # ajustes: token, usuario público e intervalo
```

No se añade SVG de marca: se reutiliza `assets/icons/github-symbolic.svg` que ya existe en end-4, y la
pestaña usa el Material Symbol `code`. Los parches a archivos existentes están en `../patches/`.
Nada de esto se ha copiado todavía a `~/.config`.
