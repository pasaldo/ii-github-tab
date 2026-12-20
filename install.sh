#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# Instalador de ii-github-tab
#
# Añade la pestaña GitHub al sidebar izquierdo del shell end-4 (Quickshell
# "ii") sobre Hyprland. Idempotente: se puede ejecutar varias veces (p. ej.
# tras un `git pull`) para sincronizar la versión instalada.
#
# No reinicia Quickshell automáticamente: al terminar, pulsa Ctrl+Super+R.
# ---------------------------------------------------------------------------
set -euo pipefail

VERSION="1.2.0"
SELF_SOURCE="${BASH_SOURCE[0]:-}"
ROOT_DIR=""
if [ -n "$SELF_SOURCE" ] && [ -f "$SELF_SOURCE" ]; then
  SCRIPT_PATH="$(readlink -f "$SELF_SOURCE")"
  ROOT_DIR="$(cd "$(dirname "$SCRIPT_PATH")" && pwd)"
fi

# Solo se usan si install.sh se ejecuta suelto (p. ej. con curl | bash):
# se descarga el archivo del repositorio a un directorio temporal.
REPO_SLUG="${II_GITHUB_TAB_REPO:-pasaldo/ii-github-tab}"
ARCHIVE_URL="${II_GITHUB_TAB_ARCHIVE_URL:-https://github.com/${REPO_SLUG}/archive/HEAD.tar.gz}"
BOOTSTRAP_TMP_DIR=""

DRY_RUN=0
ASSUME_YES=0
NO_DEPS=0
FORCE=0
MODE="install"
PURGE=0
QS_DIR_ARG=""

say()  { printf '%s\n' "$*"; }
warn() { printf 'AVISO: %s\n' "$*" >&2; }
die()  { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

cleanup_bootstrap() {
  if [ -n "${BOOTSTRAP_TMP_DIR:-}" ] && [ -d "$BOOTSTRAP_TMP_DIR" ]; then
    rm -rf "$BOOTSTRAP_TMP_DIR"
  fi
}

# ¿Están a mano los archivos del proyecto (overlay, parches y scripts)?
repo_is_ready() {
  [ -n "$ROOT_DIR" ] \
    && [ -f "$ROOT_DIR/scripts/apply.sh" ] \
    && [ -f "$ROOT_DIR/scripts/verify.sh" ] \
    && [ -f "$ROOT_DIR/scripts/revert.sh" ] \
    && [ -f "$ROOT_DIR/patches/baseline.sha256" ] \
    && [ -d "$ROOT_DIR/overlay/quickshell/ii" ]
}

download_file() {
  local url="$1" out="$2"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL --retry 2 "$url" -o "$out"
  elif command -v wget >/dev/null 2>&1; then
    wget -qO "$out" "$url"
  else
    return 127
  fi
}

# Descarga el repositorio (tarball del branch por defecto), ejecuta su
# install.sh con los mismos argumentos y limpia el directorio temporal.
bootstrap_remote() {
  command -v tar >/dev/null 2>&1 || die "Falta 'tar' para descargar y extraer el proyecto."
  if ! command -v curl >/dev/null 2>&1 && ! command -v wget >/dev/null 2>&1; then
    die "Para instalar con curl/wget hacen falta 'curl' o 'wget' y 'tar'."
  fi

  BOOTSTRAP_TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/ii-github-tab.XXXXXX")"
  trap cleanup_bootstrap EXIT
  trap 'exit 130' INT TERM
  local archive="$BOOTSTRAP_TMP_DIR/repo.tar.gz"
  local extracted="$BOOTSTRAP_TMP_DIR/src"

  say "Descargando ii-github-tab desde: $ARCHIVE_URL"
  if ! download_file "$ARCHIVE_URL" "$archive"; then
    die "No se pudo descargar el proyecto desde $ARCHIVE_URL. Revisa tu conexión o define II_GITHUB_TAB_REPO=usuario/repo (o II_GITHUB_TAB_ARCHIVE_URL)."
  fi

  mkdir -p "$extracted"
  if ! tar -xzf "$archive" --strip-components=1 -C "$extracted"; then
    die "No se pudo extraer el archivo descargado."
  fi
  [ -f "$extracted/install.sh" ] \
    || die "El archivo descargado no contiene install.sh; ¿es el repositorio correcto?"

  say "Ejecutando el instalador descargado..."
  local rc=0
  if [ ! -t 0 ] && ( : </dev/tty ) 2>/dev/null; then
    bash "$extracted/install.sh" "$@" </dev/tty || rc=$?
  else
    bash "$extracted/install.sh" "$@" || rc=$?
  fi
  cleanup_bootstrap
  trap - EXIT INT TERM
  return "$rc"
}

usage() {
  cat <<'EOF'
Instalador de ii-github-tab para end-4 (Quickshell "ii") sobre Hyprland.

Uso: ./install.sh [opciones]

Opciones:
  -y, --yes           No pedir confirmación al instalar paquetes del sistema
      --dry-run       Muestra qué se haría sin modificar nada
      --no-deps       No intentar instalar paquetes del sistema que falten
      --force         Aplicar parches aunque upstream difiera del baseline
                      (solo si el parche aún aplica limpio)
      --qs-dir DIR    Ruta de la configuración de Quickshell ii
                      (por defecto: ~/.config/quickshell/ii)
      --verify        Solo comprobar el estado de la instalación
      --uninstall     Revertir la instalación (conserva config, caché y token)
      --purge         Con --uninstall: borrar también config y caché de GitHub
  -V, --version       Mostrar versión
  -h, --help          Mostrar esta ayuda

Requisitos:
  - end-4/dots-hyprland ya instalado y funcionando en Quickshell (ii)
  - Linux (autoinstalación de paquetes solo en Arch Linux / CachyOS)
  - python3, patch, cmp, sha256sum, awk, sed, find (se comprueban antes)

Instalación rápida sin git:
  curl -fsSL https://raw.githubusercontent.com/pasaldo/ii-github-tab/master/install.sh | bash
  curl -fsSL https://raw.githubusercontent.com/pasaldo/ii-github-tab/master/install.sh | bash -s -- --dry-run

Si install.sh se ejecuta suelto, descarga el resto del proyecto a un directorio
temporal. Para un fork u otro repo:  II_GITHUB_TAB_REPO=usuario/repo bash
(o II_GITHUB_TAB_ARCHIVE_URL=<url-del-tarball>); la URL raw debe apuntar a la
rama correcta (master/main).

Tras instalar:
  1. Reinicia el shell:  Ctrl+Super+R
  2. Abre el sidebar izquierdo (Super+A) y entra en la pestaña GitHub.
  3. Opcional: engranaje -> guarda un token PAT en el keyring para datos
     privados; sin token funciona el modo público (usuario en el engranaje).

Actualizar:      git pull && ./install.sh   (también desde versiones anteriores;
                 conserva config, caché y token del keyring)
Desinstalar:     ./uninstall.sh   (o ./install.sh --uninstall)
Verificar:       ./install.sh --verify
EOF
}

# ── Argumentos ──────────────────────────────────────────────────────────────
ORIGINAL_ARGS=("$@")
while [ "$#" -gt 0 ]; do
  case "$1" in
    -y|--yes)      ASSUME_YES=1 ;;
    --dry-run)     DRY_RUN=1 ;;
    --no-deps)     NO_DEPS=1 ;;
    --force)       FORCE=1 ;;
    --verify)      MODE="verify" ;;
    --uninstall)   MODE="uninstall" ;;
    --purge)       PURGE=1 ;;
    --qs-dir)
      [ "$#" -ge 2 ] || die "--qs-dir requiere una ruta."
      QS_DIR_ARG="$2"
      shift
      ;;
    --qs-dir=*)    QS_DIR_ARG="${1#*=}" ;;
    -V|--version)  say "ii-github-tab $VERSION"; exit 0 ;;
    -h|--help)     usage; exit 0 ;;
    *)             die "Opción desconocida: $1 (usa --help para ver la ayuda)." ;;
  esac
  shift
done

if [ "$PURGE" = 1 ] && [ "$MODE" != "uninstall" ]; then
  die "--purge solo se puede usar junto con --uninstall."
fi

# ── Modo suelto (curl | bash): descargar el repositorio y relanzar ──────────
if ! repo_is_ready; then
  rc=0
  bootstrap_remote "${ORIGINAL_ARGS[@]}" || rc=$?
  exit "$rc"
fi

# ── Localizar la instalación de Quickshell ii ───────────────────────────────
resolve_qs_dir() {
  local explicit=""
  if [ -n "$QS_DIR_ARG" ]; then
    explicit="$QS_DIR_ARG"
  elif [ -n "${QS_DIR:-}" ]; then
    explicit="$QS_DIR"
  fi
  if [ -n "$explicit" ]; then
    if [ -d "$explicit" ]; then
      (cd "$explicit" && pwd -P)
    else
      printf '%s\n' "$explicit"
    fi
    return 0
  fi

  local base="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell"
  local candidate
  for candidate in "$base/ii" "$base/illogical-impulse"; do
    if [ -f "$candidate/modules/ii/sidebarLeft/SidebarLeftContent.qml" ] \
       && [ -f "$candidate/modules/ii/bar/LeftSidebarButton.qml" ]; then
      printf '%s\n' "$candidate"
      return 0
    fi
  done
  # Ruta por defecto (aunque no exista todavía; los scripts darán el error)
  printf '%s\n' "$base/ii"
}

QS_DIR="$(resolve_qs_dir)"
export QS_DIR

if [ "$MODE" = "verify" ]; then
  exec bash "$ROOT_DIR/scripts/verify.sh"
fi

if [ "$MODE" = "uninstall" ]; then
  if [ "$DRY_RUN" = 1 ]; then
    die "--dry-run no está soportado con --uninstall."
  fi
  revert_args=()
  [ "$PURGE" = 1 ] && revert_args+=(--purge)
  exec bash "$ROOT_DIR/scripts/revert.sh" "${revert_args[@]}"
fi

# ── Comprobaciones del entorno ──────────────────────────────────────────────
[ "$(uname -s)" = "Linux" ] || die "Este instalador solo funciona en Linux."

if [ "$(id -u)" -eq 0 ]; then
  die "No ejecutes el instalador como root: se instala en el HOME del usuario y solo pedirá sudo para instalar paquetes."
fi

is_arch_linux() {
  if [ -f /etc/arch-release ]; then
    return 0
  fi
  if [ -r /etc/os-release ] && grep -qiE '^(ID|ID_LIKE)=.*(arch|cachyos)' /etc/os-release; then
    return 0
  fi
  return 1
}

looks_like_end4() {
  local dir="$1"
  [ -f "$dir/shell.qml" ] \
    && [ -f "$dir/modules/ii/sidebarLeft/SidebarLeftContent.qml" ] \
    && [ -f "$dir/modules/ii/bar/LeftSidebarButton.qml" ]
}

if ! looks_like_end4 "$QS_DIR"; then
  cat >&2 <<EOF
ERROR: No se encontró una instalación de end-4 (Quickshell "ii") en:
       $QS_DIR

Este proyecto es un complemento para end-4/dots-hyprland
(https://github.com/end-4/dots-hyprland). Instala primero end-4 y vuelve a
ejecutar ./install.sh, o indica la ruta correcta con:  --qs-dir /ruta/a/quickshell/ii
EOF
  exit 1
fi

# ── Dependencias ────────────────────────────────────────────────────────────
REQUIRED_CMDS=(python3 patch cmp sha256sum awk sed find grep sort cp mkdir dirname)
OPTIONAL_CMDS=(jq secret-tool)

pkg_for() {
  case "$1" in
    python3)    echo python ;;
    patch)      echo patch ;;
    cmp)        echo diffutils ;;
    sha256sum)  echo coreutils ;;
    awk)        echo gawk ;;
    sed)        echo sed ;;
    find)       echo findutils ;;
    grep)       echo grep ;;
    sort)       echo coreutils ;;
    cp)         echo coreutils ;;
    mkdir)      echo coreutils ;;
    dirname)    echo coreutils ;;
    jq)         echo jq ;;
    secret-tool) echo libsecret ;;
    *)          echo "$1" ;;
  esac
}

unique_words() {
  local -a out=()
  local word existing found
  for word in "$@"; do
    found=0
    for existing in "${out[@]}"; do
      if [ "$existing" = "$word" ]; then
        found=1
        break
      fi
    done
    [ "$found" = 1 ] || out+=("$word")
  done
  [ "${#out[@]}" -eq 0 ] || printf '%s\n' "${out[@]}"
}

prompt_yes() {
  local question="$1"
  local ans=""
  if [ "$ASSUME_YES" = 1 ]; then
    return 0
  fi
  if [ ! -t 0 ]; then
    return 1
  fi
  read -r -p "$question [S/n] " ans || true
  case "$ans" in
    ""|s|S|si|Si|sí|Sí|y|Y|yes|YES) return 0 ;;
    *) return 1 ;;
  esac
}

run_pacman_install() {
  local -a pkgs=("$@")
  [ "${#pkgs[@]}" -gt 0 ] || return 0
  command -v pacman >/dev/null 2>&1 || die "No se encontró 'pacman'."
  command -v sudo >/dev/null 2>&1 || die "Falta 'sudo' para instalar: ${pkgs[*]}"
  say "Instalando paquetes del sistema: ${pkgs[*]}"
  sudo pacman -S --needed --noconfirm "${pkgs[@]}" || die "Falló la instalación de paquetes con pacman."
  hash -r
}

missing_required=()
for cmd in "${REQUIRED_CMDS[@]}"; do
  command -v "$cmd" >/dev/null 2>&1 || missing_required+=("$cmd")
done

missing_optional=()
for cmd in "${OPTIONAL_CMDS[@]}"; do
  command -v "$cmd" >/dev/null 2>&1 || missing_optional+=("$cmd")
done

if [ "${#missing_required[@]}" -gt 0 ]; then
  say "Faltan dependencias obligatorias: ${missing_required[*]}"
  raw_pkgs=()
  for cmd in "${missing_required[@]}" "${missing_optional[@]}"; do
    raw_pkgs+=("$(pkg_for "$cmd")")
  done
  mapfile -t suggested_pkgs < <(unique_words "${raw_pkgs[@]}")
  suggest_cmd="sudo pacman -S --needed ${suggested_pkgs[*]}"

  if [ "$NO_DEPS" = 1 ] || ! is_arch_linux; then
    die "Instálalas manualmente y vuelve a ejecutar ./install.sh. En Arch/CachyOS: $suggest_cmd"
  fi
  if [ "$DRY_RUN" = 1 ]; then
    die "En Arch/CachyOS se instalarían con: $suggest_cmd (vuelve a ejecutar sin --dry-run)."
  fi

  say "Paquetes sugeridos (Arch/CachyOS): ${suggested_pkgs[*]}"
  if ! prompt_yes "¿Instalarlos ahora con sudo pacman -S --needed?"; then
    die "Dependencias no instaladas. Ejecuta: $suggest_cmd"
  fi
  run_pacman_install "${suggested_pkgs[@]}"

  still_missing=()
  for cmd in "${REQUIRED_CMDS[@]}"; do
    command -v "$cmd" >/dev/null 2>&1 || still_missing+=("$cmd")
  done
  [ "${#still_missing[@]}" -eq 0 ] \
    || die "Siguen faltando dependencias tras la instalación: ${still_missing[*]}"
fi

if [ "${#missing_optional[@]}" -gt 0 ]; then
  say "Dependencias opcionales no encontradas: ${missing_optional[*]} (jq: verificación de JSON; secret-tool: guardar el token en el keyring)."
  raw_pkgs=()
  for cmd in "${missing_optional[@]}"; do
    raw_pkgs+=("$(pkg_for "$cmd")")
  done
  mapfile -t optional_pkgs < <(unique_words "${raw_pkgs[@]}")
  suggest_cmd="sudo pacman -S --needed ${optional_pkgs[*]}"

  if [ "$NO_DEPS" = 1 ] || [ "$DRY_RUN" = 1 ] || ! is_arch_linux; then
    warn "Se continúa sin ellas. En Arch/CachyOS puedes instalarlas luego: $suggest_cmd"
  elif prompt_yes "¿Instalar ${optional_pkgs[*]} con sudo pacman -S --needed?"; then
    run_pacman_install "${optional_pkgs[@]}" || true
  else
    warn "Se continúa sin ellas (modo público disponible; el token requerirá secret-tool)."
  fi
fi

if ! command -v qs >/dev/null 2>&1; then
  warn "No se encontró 'qs' (Quickshell). La pestaña no se verá hasta tener Quickshell/end-4 en marcha (p. ej. paquete AUR quickshell-git)."
fi

if ! command -v secret-tool >/dev/null 2>&1; then
  warn "Sin 'secret-tool' no se podrá guardar el token PAT en el keyring; el modo público seguirá funcionando."
fi

# ── Aplicar overlay + parches ───────────────────────────────────────────────
apply_args=()
[ "$DRY_RUN" = 1 ] && apply_args+=(--dry-run)
if [ "$FORCE" = 1 ]; then
  export FORCE=1
fi

say ""
say "== Instalando ii-github-tab en: $QS_DIR =="
if ! bash "$ROOT_DIR/scripts/apply.sh" "${apply_args[@]}"; then
  warn "No se pudo completar la instalación. No se ha forzado nada."
  warn "Si actualizaste end-4 y los parches ya no coinciden con el baseline, revisa docs/04-estrategia-anti-rotura.md."
  warn "Si el parche aún aplica limpio sobre la versión nueva, prueba: ./install.sh --force"
  exit 1
fi

if [ "$DRY_RUN" = 1 ]; then
  say ""
  say "Simulación completada: no se ha modificado nada. Ejecuta ./install.sh sin --dry-run para aplicar."
  exit 0
fi

# ── Verificación ────────────────────────────────────────────────────────────
say ""
say "== Verificando la instalación =="
if ! bash "$ROOT_DIR/scripts/verify.sh"; then
  warn "La instalación se aplicó, pero la verificación detectó problemas. Revisa los avisos anteriores."
  exit 1
fi

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/ii-github-tab"

cat <<EOF

Instalación completada: ii-github-tab $VERSION
  Destino:  $QS_DIR
  Backups:  $STATE_DIR/backups/

Próximos pasos:
  1. Reinicia el shell:  Ctrl+Super+R   (o: killall qs && qs -c ii &)
  2. Abre el sidebar izquierdo (Super+A) y entra en la pestaña GitHub.
  3. Opcional: pulsa el engranaje y guarda tu token PAT en el keyring para ver
     datos privados. Sin token, configura un usuario para el modo público.

Actualizar:     git pull && ./install.sh
Desinstalar:    ./install.sh --uninstall   (o ./uninstall.sh)
Verificar:      ./install.sh --verify
EOF
