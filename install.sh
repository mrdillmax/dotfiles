#!/usr/bin/env bash
# Interactive dotfiles installer.
#
# Safety model:
#   * every replaced file is backed up under ~/.dotfiles-backup/<timestamp>/
#   * --dry-run prints actions without touching anything
#   * /etc files are applied without per-file confirmation; each one is
#     validated after install and the previous file is restored on failure
#   * the kernel command line keeps its safe defaults; adding mitigations=off
#     is an explicit choice, never defaulted
#   * services are enabled or restarted only after an explicit confirmation
#   * GRUB and the initramfs are regenerated when their files were installed
set -euo pipefail
# Without this, a failing command that is not tested by an if/while quietly
# ends the installer: the user sees the banner and the prompt, no reason.
set -E
trap 'rc=$?; printf "\n%s: line %s failed (exit %s): %s\n" "${BASH_SOURCE[0]:-${0##*/}}" "$LINENO" "$rc" "$BASH_COMMAND" >&2' ERR

SOURCE="${BASH_SOURCE[0]}"
while [[ -L $SOURCE ]]; do
    dir="$(cd -P "$(dirname "$SOURCE")" && pwd)"
    SOURCE="$(readlink "$SOURCE")"
    [[ $SOURCE != /* ]] && SOURCE="$dir/$SOURCE"
done
DOTFILES_DIR="$(cd -P "$(dirname "$SOURCE")" && pwd)"
export DOTFILES_DIR

DRY_RUN=0
ASSUME_YES=0
VERBOSE=0
# Internal state read by the lib functions; the CLI sets none of these.
# DO_SYSTEM and FORCE have no production setter; tests/uninstall.sh pins them.
DO_SYSTEM=0
FORCE=0
REMOVE_PACKAGES=0
MODULES_ARG=""
# Argument overrides the lib functions accept; the menu leaves them empty.
# IFACE_ARG and AUTOLOGIN_USER_ARG are the seams for applying /etc files
# through the lib functions directly; KERNEL_LEVEL_ARG falls back to the CPU
# level and is pinned by tests/kernel.sh.
IFACE_ARG=""
AUTOLOGIN_USER_ARG=""
KERNEL_LEVEL_ARG=""

# Load helpers before parsing so die() is available for bad options.
# shellcheck source=lib/common.sh
source "$DOTFILES_DIR/lib/common.sh"
# shellcheck source=lib/firefox.sh
source "$DOTFILES_DIR/lib/firefox.sh"
# shellcheck source=lib/tui.sh
source "$DOTFILES_DIR/lib/tui.sh"
# shellcheck source=lib/monitors.sh
source "$DOTFILES_DIR/lib/monitors.sh"
# shellcheck source=lib/modules.sh
source "$DOTFILES_DIR/lib/modules.sh"
# shellcheck source=lib/dock.sh
source "$DOTFILES_DIR/lib/dock.sh"
# shellcheck source=lib/packages.sh
source "$DOTFILES_DIR/lib/packages.sh"
# shellcheck source=lib/system.sh
source "$DOTFILES_DIR/lib/system.sh"
# shellcheck source=lib/services.sh
source "$DOTFILES_DIR/lib/services.sh"
# shellcheck source=lib/desktop.sh
source "$DOTFILES_DIR/lib/desktop.sh"
# shellcheck source=lib/cursor.sh
source "$DOTFILES_DIR/lib/cursor.sh"
# shellcheck source=lib/kernel.sh
source "$DOTFILES_DIR/lib/kernel.sh"
# shellcheck source=lib/wallpaper.sh
source "$DOTFILES_DIR/lib/wallpaper.sh"
# shellcheck source=lib/restore.sh
source "$DOTFILES_DIR/lib/restore.sh"
# shellcheck source=lib/uninstall.sh
source "$DOTFILES_DIR/lib/uninstall.sh"
# shellcheck source=lib/theme.sh
source "$DOTFILES_DIR/lib/theme.sh"
# shellcheck source=lib/menu.sh
source "$DOTFILES_DIR/lib/menu.sh"
# shellcheck source=lib/migrate.sh
source "$DOTFILES_DIR/lib/migrate.sh"
# shellcheck source=lib/install.sh
source "$DOTFILES_DIR/lib/install.sh"

usage() {
    cat <<'EOF'
Usage: ./install.sh [--dry-run] [-h|--help]

Without arguments the interactive main menu opens. The menu is the interface:
it installs packages and configuration files, and runs the maintenance actions.
The system stage applies /etc files without per-file confirmation (every
replacement is backed up); the one explicit kernel choice is mitigations=off.

  --dry-run   show what would happen and change nothing
  -h, --help  this help
EOF
}

load_host_settings() {
    CONTROL_CENTER_BIND="SUPER + Space"
    if [[ -r $DOTFILES_DIR/hosts/$HOST_NAME/control-center.conf ]]; then
        # shellcheck source=/dev/null
        source "$DOTFILES_DIR/hosts/$HOST_NAME/control-center.conf"
    fi

    UI_FONT="Inter"
    UI_SIZE=11
    MONO_FONT="JetBrainsMono Nerd Font"
    MONO_SIZE=11
    ICON_THEME="breeze-dark"
    GTK_THEME_DARK="adw-gtk3-dark"
    GTK_THEME_LIGHT="adw-gtk3"
    if [[ -r $DOTFILES_DIR/hosts/$HOST_NAME/appearance.conf ]]; then
        # shellcheck source=/dev/null
        source "$DOTFILES_DIR/hosts/$HOST_NAME/appearance.conf"
    fi

    THEME_MODE=dark
    if [[ -r $STATE_DIR/theme.conf ]]; then
        while IFS='=' read -r key value; do
            [[ $key == mode ]] && THEME_MODE="$value"
        done <"$STATE_DIR/theme.conf"
    fi
    GTK_THEME="$GTK_THEME_DARK"
    [[ $THEME_MODE == light ]] && GTK_THEME="$GTK_THEME_LIGHT"

    QT_UI_FONT5="$UI_FONT,$UI_SIZE,-1,5,50,0,0,0,0,0"
    QT_MONO_FONT5="$MONO_FONT,$MONO_SIZE,-1,5,50,0,0,0,0,0"
    QT_UI_FONT6="$UI_FONT,$UI_SIZE,-1,5,400,0,0,0,0,0,0,0,0,0,0,1,,0,0"
    QT_MONO_FONT6="$MONO_FONT,$MONO_SIZE,-1,5,400,0,0,0,0,0,0,0,0,0,0,1,,0,0"
}

# The setup globals shared by the lib functions. Also run by the root stage
# helper after it sources this file.
init_setup() {
    REAL_HOME="$(real_home)"
    [[ -n $REAL_HOME ]] || die "cannot determine home directory"

    TIMESTAMP="$(date +%Y-%m-%d_%H%M%S)"
    BACKUP_DIR="$REAL_HOME/.dotfiles-backup/$TIMESTAMP"
    STATE_DIR="${XDG_STATE_HOME:-$REAL_HOME/.local/state}/dotfiles"
    STATE_FILE="$STATE_DIR/managed.tsv"

    if (( DRY_RUN )); then
        LOG_FILE="$(mktemp)"
    else
        mkdir -p "$STATE_DIR"
        if (( EUID == 0 )) && [[ -n ${SUDO_UID:-} && -n ${SUDO_GID:-} ]]; then
            chown "$SUDO_UID:$SUDO_GID" "$STATE_DIR" 2>/dev/null || true
        fi
        LOG_FILE="$STATE_DIR/install-$TIMESTAMP.log"
        # Clean up empty backup directories left by runs that changed nothing.
        prune_empty_backups
    fi

    HOST_NAME="${HOST_NAME:-$(detect_host_type)}"
    GPU_PROFILE="${GPU_PROFILE:-$(detect_gpu_profile)}"
    load_host_settings
}

load_module_conf() {
    # shellcheck disable=SC2034 # read after sourcing module.conf
    DESCRIPTION=""
    PACKAGES=()
    SERVICES=()
    REQUIRES=()
    SYMLINKS=()
    # shellcheck source=/dev/null
    source "$1"
}

main() {
    while (($#)); do
        case "$1" in
            --dry-run) DRY_RUN=1 ;;
            -h|--help) usage; return 0 ;;
            *)         die "unknown option: $1 (see --help)" ;;
        esac
        shift
    done

    # The menu is the only interface. Without a terminal nothing can be asked,
    # so only the read-only dry run makes sense there.
    if (( !DRY_RUN )) && [[ ! -t 0 ]]; then
        die "an interactive terminal is required; use --dry-run for a headless dry run"
    fi

    init_setup
    info "host: $HOST_NAME   gpu: $GPU_PROFILE   repo: $DOTFILES_DIR"
    menu_prerequisite_hint

    if [[ ! -d $DOTFILES_DIR/hosts/$HOST_NAME ]]; then
        die "unknown host profile: $HOST_NAME (expected hosts/desktop or hosts/laptop)"
    fi
    if [[ ! -d $DOTFILES_DIR/profiles/gpu/$GPU_PROFILE ]]; then
        die "unknown GPU profile: $GPU_PROFILE"
    fi

    load_cursor_conf

    if [[ -t 0 ]]; then
        menu_main
        return 0
    fi

    install_config_files
    install_packages_stage
    finish_install

    printf '\n'
    info "Done."
    info "dry-run log: $LOG_FILE"
}

# Sourcing this file (lib/install.sh does it for the root stage helper) must
# not start the installer.
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    main "$@"
fi
