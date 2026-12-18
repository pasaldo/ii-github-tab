#!/usr/bin/env bash
# Read-only verification of the ii-github-tab integration state.

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

problems=0
note_problem() { problems=$((problems + 1)); warn "$*"; }

log "== ii-github-tab: estado de la integración =="
log "Proyecto: $PROJECT_DIR"
log "Destino:  $QS_DIR"
log ""

# ── Patches ─────────────────────────────────────────────────────────────────
for i in "${!PATCH_NAMES[@]}"; do
  rel="${PATCH_RELS[$i]}"
  target="$QS_DIR/$rel"
  if [ ! -f "$target" ]; then
    log "[upstream] FALTA $rel"
    note_problem "Archivo upstream ausente: $target"
    continue
  fi
  if patch_is_applied "$i"; then
    log "[patch] aplicado: ${PATCH_NAMES[$i]}"
  else
    expected="$(baseline_hash "$rel")"
    actual="$(current_hash "$target")"
    if [ -n "$expected" ] && [ "$actual" = "$expected" ]; then
      log "[patch] NO aplicado (archivo en baseline): ${PATCH_NAMES[$i]}"
    else
      log "[patch] no aplicado y archivo modificado respecto al baseline: ${PATCH_NAMES[$i]}"
      note_problem "El parche ${PATCH_NAMES[$i]} no está aplicado y $rel difiere del baseline."
    fi
  fi
done
log ""

# ── Overlay files ───────────────────────────────────────────────────────────
missing=0
different=0
for rel in $(cd "$OVERLAY_DIR" && find . -type f -print | sed 's|^\./||' | sort); do
  dst="$QS_DIR/$rel"
  if [ ! -f "$dst" ]; then
    log "[overlay] falta:     $rel"
    missing=$((missing + 1))
  elif ! cmp -s "$OVERLAY_DIR/$rel" "$dst"; then
    log "[overlay] DIFIERE:   $rel"
    different=$((different + 1))
  else
    log "[overlay] ok:        $rel"
  fi
done
[ "$missing" -eq 0 ] || note_problem "Faltan $missing archivo(s) del overlay por instalar."
[ "$different" -eq 0 ] || note_problem "Hay $different archivo(s) del overlay distintos a la copia instalada."
log ""

# ── Bash syntax of project scripts ──────────────────────────────────────────
if [ -x "$PROJECT_DIR/install.sh" ]; then
  log "[instalador] ./install.sh presente y ejecutable"
else
  note_problem "Falta ./install.sh o no tiene permiso de ejecución en $PROJECT_DIR"
fi
for script in "$PROJECT_DIR/install.sh" "$PROJECT_DIR/uninstall.sh" \
              "$PROJECT_DIR/scripts/lib.sh" "$PROJECT_DIR/scripts/apply.sh" \
              "$PROJECT_DIR/scripts/revert.sh" "$PROJECT_DIR/scripts/verify.sh"; do
  if [ -f "$script" ]; then
    if bash -n "$script"; then
      log "[bash] sintaxis ok: $script"
    else
      note_problem "Error de sintaxis bash en $script"
    fi
  fi
done
log ""

# ── Patch files sanity ──────────────────────────────────────────────────────
for i in "${!PATCH_NAMES[@]}"; do
  pfile="$(patch_file "${PATCH_NAMES[$i]}")"
  if [ ! -f "$pfile" ]; then
    note_problem "Falta el parche: $pfile"
  elif [ ! -s "$pfile" ]; then
    note_problem "Parche vacío: $pfile"
  else
    log "[parche] archivo ok: ${PATCH_NAMES[$i]}.patch"
  fi
done
log ""

# ── Python syntax ───────────────────────────────────────────────────────────
if command -v python3 >/dev/null 2>&1; then
  for py in "$OVERLAY_DIR/scripts/github/fetch.py" "$QS_DIR/scripts/github/fetch.py"; do
    if [ -f "$py" ]; then
      if python3 -B -c 'import sys; compile(open(sys.argv[1], encoding="utf-8").read(), sys.argv[1], "exec")' "$py" 2>/tmp/ii-gh-pyerr; then
        log "[python] sintaxis ok: $py"
      else
        log "[python] ERROR de sintaxis: $py"
        sed 's/^/    /' /tmp/ii-gh-pyerr >&2
        note_problem "Error de sintaxis Python en $py"
      fi
    fi
  done
  rm -f /tmp/ii-gh-pyerr
else
  warn "python3 no está instalado: no se puede consultar la API de GitHub."
fi
log ""

# ── JSON files ──────────────────────────────────────────────────────────────
check_json() {
  local file="$1"
  [ -f "$file" ] || return 0
  if ! command -v jq >/dev/null 2>&1; then
    warn "jq no está instalado: no se puede validar $file"
    return 0
  fi
  if jq empty "$file" >/dev/null 2>&1; then
    log "[json] válido: $file"
  else
    log "[json] INVÁLIDO: $file"
    note_problem "JSON inválido: $file"
  fi
}
check_json "${XDG_CONFIG_HOME:-$HOME/.config}/illogical-impulse/config.json"
check_json "$SHELL_CONFIG_DIR/github/config.json"
check_json "${XDG_STATE_HOME:-$HOME/.local/state}/quickshell/user/github/cache.json"
log ""

# ── Shell process ───────────────────────────────────────────────────────────
if pgrep -x qs >/dev/null 2>&1; then
  log "[proceso] quickshell en ejecución:"
  pgrep -a -x qs | sed 's/^/    /'
else
  log "[proceso] quickshell (qs) no está en ejecución ahora mismo."
fi

# ── Keyring (sin mostrar el token) ──────────────────────────────────────────
if command -v secret-tool >/dev/null 2>&1; then
  if secret-tool lookup service ii-github-tab >/dev/null 2>&1; then
    log "[keyring] token de ii-github-tab presente."
  else
    log "[keyring] sin token guardado (se puede configurar desde la pestaña)."
  fi
else
  log "[keyring] secret-tool no instalado."
fi
log ""

if [ "$problems" -gt 0 ]; then
  log "Resultado: $problems problema(s) detectado(s)."
  exit 1
fi
log "Resultado: todo correcto según esta verificación (no valida el render QML en vivo)."
