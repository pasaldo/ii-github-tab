#!/usr/bin/env bash
# Revert the GitHub tab integration: restore upstream files and remove overlay files.
# Keeps user config/cache/token unless --purge is passed.

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

PURGE=0
for arg in "$@"; do
  case "$arg" in
    --purge) PURGE=1 ;;
    -h|--help)
      echo "Uso: $0 [--purge]"
      echo "  --purge  además borra ~/.config/illogical-impulse/github y la caché (~/.local/state/quickshell/user/github)"
      exit 0
      ;;
    *) die "Opción desconocida: $arg" ;;
  esac
done

[ -d "$QS_DIR" ] || die "No existe el directorio de Quickshell: $QS_DIR"

changed=0

# ── 1. Restore upstream originals ───────────────────────────────────────────
if [ -d "$ORIG_UPSTREAM_DIR" ]; then
  while IFS= read -r orig; do
    rel="${orig#"$ORIG_UPSTREAM_DIR"/}"
    dst="$QS_DIR/$rel"
    mkdir -p "$(dirname "$dst")"
    cp -a "$orig" "$dst"
    log "[restore] $rel"
    changed=1
  done < <(find "$ORIG_UPSTREAM_DIR" -type f -print | sort)
else
  # Fallback: for any patch still applied, try to copy the pristine file from the dots repo clone.
  for i in "${!PATCH_NAMES[@]}"; do
    if patch_is_applied "$i"; then
      rel="${PATCH_RELS[$i]}"
      if [ -f "$DOTS_CACHE_DIR/$rel" ]; then
        cp -a "$DOTS_CACHE_DIR/$rel" "$QS_DIR/$rel"
        log "[restore desde repo cache] $rel"
        changed=1
      else
        warn "El parche $rel sigue aplicado y no hay original en $ORIG_UPSTREAM_DIR ni en $DOTS_CACHE_DIR"
      fi
    fi
  done
fi

# ── 2. Remove overlay files that we installed ────────────────────────────────
if [ -f "$OVERLAY_LIST" ]; then
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    dst="$QS_DIR/$rel"
    if [ -f "$dst" ]; then
      rm -f "$dst"
      log "[remove] $rel"
      changed=1
    fi
  done < "$OVERLAY_LIST"
fi

# ── 3. Restore pre-existing overlay targets that we had overwritten ─────────
if [ -d "$ORIG_OVERLAY_DIR" ]; then
  while IFS= read -r orig; do
    rel="${orig#"$ORIG_OVERLAY_DIR"/}"
    dst="$QS_DIR/$rel"
    mkdir -p "$(dirname "$dst")"
    cp -a "$orig" "$dst"
    log "[restore overlay previo] $rel"
    changed=1
  done < <(find "$ORIG_OVERLAY_DIR" -type f -print | sort)
fi

# Remove now-empty directories created by the overlay (only if empty)
for d in "modules/ii/sidebarLeft/github" "scripts/github" "scripts"; do
  rmdir "$QS_DIR/$d" 2>/dev/null || true
done

# ── 4. Clean state files ────────────────────────────────────────────────────
rm -rf "$ORIG_UPSTREAM_DIR" "$ORIG_OVERLAY_DIR" "$OVERLAY_LIST" 2>/dev/null || true
rmdir "$STATE_DIR" 2>/dev/null || true

# ── 5. Optional purge of user data ──────────────────────────────────────────
if [ "$PURGE" = "1" ]; then
  rm -rf "$SHELL_CONFIG_DIR/github"
  rm -rf "${XDG_STATE_HOME:-$HOME/.local/state}/quickshell/user/github"
  log "[purge] config de GitHub y caché eliminadas."
  log "El token en el keyring NO se borra automáticamente. Si quieres eliminarlo:"
  log "  secret-tool clear service ii-github-tab"
else
  if [ -d "$SHELL_CONFIG_DIR/github" ] || [ -d "${XDG_STATE_HOME:-$HOME/.local/state}/quickshell/user/github" ]; then
    log "Se conservan la config de GitHub (~/.config/illogical-impulse/github) y la caché."
    log "Usa --purge si también quieres eliminarlas."
  fi
fi

if [ "$changed" = "0" ]; then
  log "No había nada que revertir en $QS_DIR."
else
  log ""
  log "Reversión completada. Reinicia el shell:  Ctrl+Super+R   (o: killall qs; qs -c ii &)"
fi
