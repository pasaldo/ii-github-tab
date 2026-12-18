# scripts/ — herramientas de instalación/rollback (aún vacías)

En Fase 1 se crearán:

- `apply.sh` — backup + copia de `overlay/` + aplicación de `patches/*.patch` (idempotente, comprueba hashes).
- `revert.sh` — restaura archivos upstream y retira los archivos nuevos.
- `verify.sh` — valida hashes, integración y estado de la instancia `qs -c ii`.

No se ha escrito ni ejecutado nada todavía. Nada de esto se aplicará al sistema hasta confirmar las
decisiones de `docs/06-plan-de-trabajo.md`.
