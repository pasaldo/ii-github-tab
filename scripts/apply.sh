#!/usr/bin/env bash
# Apply the GitHub tab overlay + minimal upstream patches.
# Idempotent, validates the upstream baseline first and keeps originals for revert.

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

DRY_RUN=0
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    -h|--help)
      echo "Uso: $0 [--dry-run]"
      echo "Variables: QS_DIR=<ruta> FORCE=1 (aplicar aunque el upstream haya cambiado si el parche aún aplica)"
      exit 0
      ;;
    *) die "Opción desconocida: $arg" ;;
  esac
done

[ -d "$QS_DIR" ] || die "No existe el directorio de Quickshell: $QS_DIR"
[ -d "$OVERLAY_DIR" ] || die "No existe el overlay del proyecto: $OVERLAY_DIR"
[ -f "$PATCHES_DIR/baseline.sha256" ] || die "Falta $PATCHES_DIR/baseline.sha256"
command -v patch >/dev/null 2>&1 || die "Falta el comando 'patch'"
command -v python3 >/dev/null 2>&1 || die "Falta python3"
command -v cmp >/dev/null 2>&1 || die "Falta el comando 'cmp'"
command -v secret-tool >/dev/null 2>&1 || warn "secret-tool no está instalado: el token no se podrá guardar en el keyring (modo público y gh seguirían funcionando)."

# ── 1. Validate patches against baseline ────────────────────────────────────
declare -a NEED_APPLY=()
declare -a ALREADY_APPLIED=()
declare -a UPGRADE_NOW=()

for i in "${!PATCH_NAMES[@]}"; do
  name="${PATCH_NAMES[$i]}"
  rel="${PATCH_RELS[$i]}"
  target="$QS_DIR/$rel"
  pfile="$(patch_file "$name")"

  [ -f "$pfile" ] || die "Falta el parche: $pfile"
  [ -f "$target" ] || die "Falta archivo upstream: $target"

  if patch_is_applied "$i"; then
    log "[ok] parche ya aplicado: $rel"
    ALREADY_APPLIED+=("$i")
    continue
  fi

  expected="$(baseline_hash "$rel")"
  [ -n "$expected" ] || die "Sin hash baseline para $rel"
  actual="$(current_hash "$target")"

  if [ "$actual" = "$expected" ]; then
    patch_can_apply "$i" || die "El parche $name no aplica limpiamente sobre $rel (¿espacios/CRLF?)."
    NEED_APPLY+=("$i")
  elif prior_hash_matches "$rel" "$actual"; then
    orig_backup="$ORIG_UPSTREAM_DIR/$rel"
    if [ -f "$orig_backup" ] && [ "$(current_hash "$orig_backup")" = "$expected" ]; then
      log "[upgrade] $rel procede de una versión anterior de ii-github-tab; se restaurará el original y se aplicará el parche actualizado."
      UPGRADE_NOW+=("$i")
      NEED_APPLY+=("$i")
    else
      die "$rel procede de una versión anterior de ii-github-tab, pero no hay copia original válida en $ORIG_UPSTREAM_DIR. Restaura $rel desde end-4 (o ejecuta ./scripts/revert.sh) y vuelve a ejecutar ./install.sh."
    fi
  elif patch_can_apply "$i"; then
    if [ "${FORCE:-0}" = "1" ]; then
      warn "$rel cambió respecto al baseline, pero el parche aún aplica limpio; FORCE=1, continúo."
      NEED_APPLY+=("$i")
    else
      die "$rel cambió respecto al baseline de end-4 y el parche no está aplicado. Regenera/revisa el parche tras el update, o usa FORCE=1 si quieres aplicarlo igualmente (aplica limpio, pero haz backup mental)."
    fi
  else
    die "$rel no coincide con el baseline y el parche no aplica. No se ha modificado nada."
  fi
done

# Overlay files that would be created/updated
declare -a OVERLAY_FILES=()
while IFS= read -r rel; do
  [ -n "$rel" ] && OVERLAY_FILES+=("$rel")
done < <(cd "$OVERLAY_DIR" && find . -type f -print | sed 's|^\./||' | sort)

[ "${#OVERLAY_FILES[@]}" -gt 0 ] || die "El overlay está vacío: $OVERLAY_DIR"

if [ "${#NEED_APPLY[@]}" -eq 0 ] && [ "${#ALREADY_APPLIED[@]}" -eq 0 ]; then
  die "No hay parches que aplicar."
fi

if [ "$DRY_RUN" = "1" ]; then
  log "── Simulación (--dry-run), no se modifica nada ──"
  for i in "${!PATCH_NAMES[@]}"; do
    if printf '%s\n' "${NEED_APPLY[@]}" | grep -qx "$i"; then
      if printf '%s\n' "${UPGRADE_NOW[@]}" | grep -qx "$i"; then
        log "actualizaría parche (desde versión anterior): ${PATCH_NAMES[$i]} (${PATCH_RELS[$i]})"
      else
        log "aplicaría parche: ${PATCH_NAMES[$i]} (${PATCH_RELS[$i]})"
      fi
    else
      log "parche ya aplicado: ${PATCH_NAMES[$i]} (${PATCH_RELS[$i]})"
    fi
  done
  for rel in "${OVERLAY_FILES[@]}"; do
    dst="$QS_DIR/$rel"
    if [ ! -f "$dst" ]; then
      log "crearía archivo:  $rel"
    elif cmp -s "$OVERLAY_DIR/$rel" "$dst"; then
      log "sin cambios:      $rel"
    else
      log "actualizaría:     $rel"
    fi
  done
  exit 0
fi

if [ "${#NEED_APPLY[@]}" -eq 0 ]; then
  log "[ok] Todos los parches upstream ya están aplicados."
fi

# ── 2. Backup originals and copy overlay files ──────────────────────────────
mkdir -p "$STATE_DIR" "$ORIG_UPSTREAM_DIR" "$ORIG_OVERLAY_DIR"
BACKUP_TS="$(date +%Y%m%d-%H%M%S)"

for i in "${!PATCH_NAMES[@]}"; do
  rel="${PATCH_RELS[$i]}"
  orig="$ORIG_UPSTREAM_DIR/$rel"
  target="$QS_DIR/$rel"

  if printf '%s\n' "${ALREADY_APPLIED[@]}" | grep -qx "$i"; then
    if [ ! -f "$orig" ]; then
      warn "El parche $rel ya estaba aplicado y no hay original guardado en $ORIG_UPSTREAM_DIR; revert.sh no podrá restaurarlo automáticamente (se intentará con $DOTS_CACHE_DIR)."
    fi
    continue
  fi

  if [ ! -f "$orig" ]; then
    mkdir -p "$(dirname "$orig")"
    cp -a "$target" "$orig"
    mkdir -p "$STATE_DIR/backups/$BACKUP_TS/$(dirname "$rel")"
    cp -a "$target" "$STATE_DIR/backups/$BACKUP_TS/$rel"
    log "[backup] original guardado: $rel"
  fi
done

for rel in "${OVERLAY_FILES[@]}"; do
  src="$OVERLAY_DIR/$rel"
  dst="$QS_DIR/$rel"
  mkdir -p "$(dirname "$dst")"

  if [ -f "$dst" ] && { [ ! -f "$OVERLAY_LIST" ] || ! grep -Fxq "$rel" "$OVERLAY_LIST"; }; then
    if cmp -s "$src" "$dst"; then
      # Same file already present but not tracked: adopt it as ours.
      mkdir -p "$(dirname "$OVERLAY_LIST")"
      printf '%s\n' "$rel" >> "$OVERLAY_LIST"
      log "[ok] archivo idéntico ya presente: $rel"
      continue
    fi
    # Pre-existing different file (not installed by us): back it up.
    orig_overlay="$ORIG_OVERLAY_DIR/$rel"
    if [ ! -f "$orig_overlay" ]; then
      mkdir -p "$(dirname "$orig_overlay")"
      cp -a "$dst" "$orig_overlay"
      log "[backup] archivo previo distinto guardado: $rel"
    fi
  fi

  if [ ! -f "$OVERLAY_LIST" ] || ! grep -Fxq "$rel" "$OVERLAY_LIST"; then
    mkdir -p "$(dirname "$OVERLAY_LIST")"
    printf '%s\n' "$rel" >> "$OVERLAY_LIST"
  fi

  if ! cmp -s "$src" "$dst"; then
    cp -a "$src" "$dst"
    log "[copy] $rel"
  fi
done

# Ensure script is executable
if [ -f "$QS_DIR/scripts/github/fetch.py" ]; then
  chmod +x "$QS_DIR/scripts/github/fetch.py"
fi

# ── 3. Apply patches ────────────────────────────────────────────────────────
declare -a PATCHED_NOW=()
for i in "${NEED_APPLY[@]}"; do
  name="${PATCH_NAMES[$i]}"
  rel="${PATCH_RELS[$i]}"
  target="$QS_DIR/$rel"
  pfile="$(patch_file "$name")"
  orig="$ORIG_UPSTREAM_DIR/$rel"

  if printf '%s\n' "${UPGRADE_NOW[@]}" | grep -qx "$i"; then
    mkdir -p "$STATE_DIR/backups/$BACKUP_TS/$(dirname "$rel")"
    cp -a "$target" "$STATE_DIR/backups/$BACKUP_TS/$rel"
    cp -a "$orig" "$target"
    log "[upgrade] original restaurado antes de reaplicar: $rel (copia previa en $STATE_DIR/backups/$BACKUP_TS/$rel)"
  fi

  if ! patch -p1 -s --no-backup-if-mismatch -r - -d "$QS_DIR" < "$pfile"; then
    warn "Falló la aplicación de $name; restaurando $rel"
    if [ -f "$orig" ]; then
      cp -a "$orig" "$target"
    fi
    for j in "${PATCHED_NOW[@]}"; do
      r2="${PATCH_RELS[$j]}"
      if [ -f "$ORIG_UPSTREAM_DIR/$r2" ]; then
        cp -a "$ORIG_UPSTREAM_DIR/$r2" "$QS_DIR/$r2"
        log "[rollback] restaurado $r2"
      fi
    done
    die "No se pudo aplicar el parche $name. Se restauraron los archivos upstream tocados."
  fi
  PATCHED_NOW+=("$i")
  log "[patch] aplicado: $rel"
done

# ── 4. Done ─────────────────────────────────────────────────────────────────
log ""
log "Listo. Archivos nuevos/actualizados en: $QS_DIR"
log "Reinicia el shell para cargar los cambios:  Ctrl+Super+R   (o: killall qs; qs -c ii &)"
log "Después abre el sidebar izquierdo (Super+A) y entra en la pestaña GitHub → engranaje para configurar el token."
log "Comprueba el estado con:  $PROJECT_DIR/scripts/verify.sh"
log "Para deshacer:            $PROJECT_DIR/scripts/revert.sh"
