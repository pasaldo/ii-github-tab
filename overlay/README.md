# overlay/ — archivos nuevos que instala `scripts/apply.sh`

Esta carpeta replica la estructura de `~/.config/quickshell/ii/`:

```
overlay/quickshell/ii/
├── services/GitHub.qml                         # singleton (autodescubierto por import qs.services)
├── scripts/github/fetch.py                     # API + calendario de contribuciones -> un JSON por stdout
└── modules/ii/sidebarLeft/github/
    ├── GithubPage.qml                          # página raíz (estados, refresco, overlay de ajustes)
    ├── GithubProfileHeader.qml                 # avatar, nombre, login, bio y acciones
    ├── GithubStatCard.qml                      # tarjeta de métrica
    ├── GithubContributions.qml                 # panel de contribuciones (heatmap 53 semanas + hover)
    ├── GithubActivityList.qml                  # tarjeta de actividad reciente (6 visibles + ver más)
    ├── GithubActivityItem.qml                  # fila de evento clicable (icono, resumen, tiempo)
    ├── GithubRepoList.qml                      # cabecera + lista de repos
    ├── GithubRepoItem.qml                      # fila de repositorio clicable
    └── GithubSettings.qml                      # ajustes: token, usuario público e intervalo
```

`fetch.py` consulta perfil, repositorios y actividad con la API REST (autenticada con el token del
keyring o en modo público con `--username`), y además parsea el calendario público de contribuciones
(`https://github.com/users/{login}/contributions`) sin consumir cuota de la API. Devuelve un único JSON
que `GitHub.qml` guarda en caché (`schema: 2`) junto con eventos y contribuciones.

No se añade SVG de marca: se reutiliza `assets/icons/github-symbolic.svg` que ya existe en end-4, y la
pestaña usa el Material Symbol `code`. Los parches a archivos existentes están en `../patches/`.
Se instala y sincroniza con `../install.sh` o con `../scripts/apply.sh`.
