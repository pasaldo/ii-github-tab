#!/usr/bin/env bash
# Atajo para revertir la instalación de ii-github-tab.
# Equivale a: ./install.sh --uninstall [--purge] [--qs-dir DIR]
set -euo pipefail

SCRIPT_PATH="$(readlink -f "${BASH_SOURCE[0]}")"
ROOT_DIR="$(cd "$(dirname "$SCRIPT_PATH")" && pwd)"

exec bash "$ROOT_DIR/install.sh" --uninstall "$@"
