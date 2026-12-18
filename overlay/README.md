# overlay/ — espejo del destino (aún vacío)

En Fase 1 esta carpeta contendrá los archivos nuevos que `scripts/apply.sh` copiará a `~/.config`.
La estructura replica el destino para que la correspondencia sea evidente:

```
overlay/
└── quickshell/ii/
    ├── services/GitHub.qml
    ├── modules/ii/sidebarLeft/github/
    │   ├── GithubPage.qml
    │   ├── GithubProfileHeader.qml
    │   ├── GithubStatCard.qml
    │   ├── GithubRepoList.qml
    │   └── GithubSettingsPopover.qml
    ├── assets/icons/github-symbolic.svg   (opcional)
    └── scripts/github/fetch.sh            (o .py; script auxiliar de API)
```

Los parches a archivos existentes NO van aquí; irán en `../patches/` como diffs unificados y los aplicará
`apply.sh` tras verificar hashes. Ahora mismo no hay ningún archivo funcional ni se ha instalado nada.
