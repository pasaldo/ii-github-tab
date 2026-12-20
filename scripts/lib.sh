#!/usr/bin/env bash
# Shared paths and helpers for ii-github-tab scripts. Sourced, not executed.

set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
QS_DIR="${QS_DIR:-$HOME/.config/quickshell/ii}"
OVERLAY_DIR="$PROJECT_DIR/overlay/quickshell/ii"
PATCHES_DIR="$PROJECT_DIR/patches"

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/ii-github-tab"
ORIG_UPSTREAM_DIR="$STATE_DIR/upstream-originals"
ORIG_OVERLAY_DIR="$STATE_DIR/overlay-originals"
OVERLAY_LIST="$STATE_DIR/overlay-installed.txt"

DOTS_CACHE_DIR="$HOME/.cache/dots-hyprland/dots/.config/quickshell/ii"
SHELL_CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/illogical-impulse"

PATCH_NAMES=(sidebar-left-content left-sidebar-button)
PATCH_RELS=(
  "modules/ii/sidebarLeft/SidebarLeftContent.qml"
  "modules/ii/bar/LeftSidebarButton.qml"
)

log() { printf '%s\n' "$*"; }
warn() { printf 'AVISO: %s\n' "$*" >&2; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

patch_file() { printf '%s/%s.patch' "$PATCHES_DIR" "$1"; }

baseline_hash() {
  local rel="$1"
  awk -v f="$rel" '$2 == f { print $1 }' "$PATCHES_DIR/baseline.sha256"
}

current_hash() {
  sha256sum "$1" | awk '{print $1}'
}

# True si $2 es el hash de una versión anterior ya parcheada de $1
# (registrada en patches/prior.sha256), para migrar instalaciones existentes.
prior_hash_matches() {
  local rel="$1" hash="$2"
  [ -f "$PATCHES_DIR/prior.sha256" ] || return 1
  awk -v f="$rel" -v h="$hash" '$1 == h && $2 == f { found=1 } END { exit !found }' "$PATCHES_DIR/prior.sha256"
}

# Succeeds if the patch is already applied to $QS_DIR (reverse dry-run).
patch_is_applied() {
  local i="$1"
  local pfile
  pfile="$(patch_file "${PATCH_NAMES[$i]}")"
  patch -p1 -R --dry-run -s -f -d "$QS_DIR" < "$pfile" >/dev/null 2>&1
}

# Succeeds if the patch can be applied cleanly right now to $QS_DIR.
patch_can_apply() {
  local i="$1"
  local pfile
  pfile="$(patch_file "${PATCH_NAMES[$i]}")"
  patch -p1 --dry-run -s -f -d "$QS_DIR" < "$pfile" >/dev/null 2>&1
}
