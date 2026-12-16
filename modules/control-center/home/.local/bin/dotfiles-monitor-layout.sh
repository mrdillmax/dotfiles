#!/usr/bin/env bash
# Monitor layout entry for the rofi control center (task 121): runs the
# installer's configure_monitors flow in a terminal and wraps it in an
# apply-first safety net. The new layout is applied right away; the previous
# hosts/<host>/monitors.conf.sh is kept first, and a detached watchdog
# restores it when no "keep" answer arrives within the window — confirming
# before applying does not protect against a black screen, the timer is the
# guarantee and the ask is best-effort.
#
# Usage: dotfiles-monitor-layout.sh [layout|watchdog <saved> <keep-file> <seconds>]
#   layout    the interactive flow; needs a terminal (configure_monitors
#             drives the installer TUI), which is how the control center
#             launches it (run_terminal)
#   watchdog  restore the saved preset when <keep-file> never appears; the
#             layout mode runs this detached with setsid so it survives
#             the control center and the launching terminal dying
set -uo pipefail

REAL_HOME="${HOME:?HOME is not set}"
CONFIG_HOME="${XDG_CONFIG_HOME:-$REAL_HOME/.config}"
STATE_DIR="${XDG_STATE_HOME:-$REAL_HOME/.local/state}/dotfiles"
LAYOUT_KEEP_SECONDS=15

# Resolve the repository through the installed symlink, like the control
# center does: the helper drives the installer libs from the repo.
SELF="$(readlink -f -- "${BASH_SOURCE[0]}")"
ROOT="$(cd -- "$(dirname -- "$SELF")/../../../../.." 2>/dev/null && pwd || true)"
if [[ -z $ROOT || ! -x $ROOT/install.sh ]]; then
    printf 'monitor-layout: no dotfiles repository found next to %s\n' "$SELF" >&2
    exit 1
fi

notify() {
    local message="$1"
    if command -v dunstify >/dev/null 2>&1; then
        dunstify -a "Monitor layout" "$message" >/dev/null 2>&1 || true
    elif command -v notify-send >/dev/null 2>&1; then
        notify-send "Monitor layout" "$message" >/dev/null 2>&1 || true
    else
        printf '%s\n' "$message"
    fi
}

# Source the installer libs the way the control center's Workspaces editor
# does: common.sh redefines die, so the helper stays a standalone program,
# and the setup globals below stand in for what install.sh's init_setup
# provides. The watchdog re-sources them in its own process.
backup_ts="$(date +%Y-%m-%d_%H%M%S)"
export DOTFILES_DIR="$ROOT" REAL_HOME \
    DRY_RUN=0 ASSUME_YES=0 VERBOSE=0 \
    STATE_FILE="$STATE_DIR/managed.tsv" \
    BACKUP_DIR="$REAL_HOME/.dotfiles-backup/$backup_ts"
# shellcheck source=/dev/null
source "$ROOT/lib/common.sh"
# shellcheck source=/dev/null
source "$ROOT/lib/tui.sh"
# shellcheck source=/dev/null
source "$ROOT/lib/monitors.sh"
# install.sh's pattern: an explicit HOST_NAME (the Profile choice, or a test
# fixture) wins over detection.
HOST_NAME="${HOST_NAME:-$(detect_host_type)}"
export HOST_NAME

# Put the saved preset back and re-render. This is the watchdog's last
# resort, so it never prompts and never assumes a visible screen: the saved
# file goes straight back to the repository and render_monitors rebuilds
# the live configs from it. With no saved preset the layout is new, so
# "previous" means no preset at all — remove it and fall back to detection.
restore_previous() {
    local saved="$1" target
    target="$(repo_host_conf)"
    if [[ -n $saved && -r $saved ]]; then
        install -m 0644 -- "$saved" "$target" || return 1
    else
        rm -f -- "$target" || return 1
    fi
    render_monitors || return 1
    if command -v hyprctl >/dev/null 2>&1; then
        hyprctl reload >/dev/null 2>&1 || true
    fi
    ok "restored hosts/$HOST_NAME/monitors.conf.sh"
}

# The interactive flow: keep the current preset, run configure_monitors,
# apply, then start the watchdog and ask (best-effort) whether to keep the
# new layout. Returns 1 when the user cancels before anything is written.
layout_mode() {
    mkdir -p -- "$STATE_DIR" 2>/dev/null || true
    local target before saved run_dir keep_file answer
    target="$(repo_host_conf)"

    # Keep the current preset before configure_monitors touches it: the
    # watchdog restores from this copy, and hand-written notes in the file
    # survive in it — write_repo_monitors regenerates the whole file and
    # would drop them from the repository copy.
    before=""
    saved=""
    if [[ -f $target ]]; then
        before="$(file_digest "$target")"
        backup_path "$target" || { err "could not back up $target"; return 1; }
        saved="$LAST_BACKUP"
        warn "hosts/$HOST_NAME/monitors.conf.sh is replaced by the generated layout; hand-written notes in it only survive in $saved"
    fi

    if ! configure_monitors; then
        return 1
    fi

    # Nothing changed: write_repo_monitors reported the layout unchanged
    # and configure_monitors still returned 0 (a rejected write confirm
    # exits earlier through its return 1), so there is nothing to guard.
    if [[ -n $before ]] && [[ -f $target ]] &&
        [[ "$(file_digest "$target")" == "$before" ]]; then
        notify "Monitor layout unchanged"
        return 0
    fi

    # Apply to the live session: the configs are rendered, Hyprland picks
    # the new layout up on reload.
    if command -v hyprctl >/dev/null 2>&1; then
        hyprctl reload >/dev/null 2>&1 ||
            warn "hyprctl reload failed; restart Hyprland to apply the layout"
    fi

    # Start the watchdog before asking: the timer is the guarantee, the
    # question is best-effort. setsid detaches it from the control center
    # and this terminal (the sound_page pattern); it cleans up its own run
    # directory, so the keep file must not be removed here — a missing
    # file at the watchdog's final check would mean "no answer".
    run_dir="$(mktemp -d)" || { err "could not create the watchdog directory"; return 1; }
    keep_file="$run_dir/keep"
    notify "Monitor layout applied — the previous layout returns in ${LAYOUT_KEEP_SECONDS} s unless you keep it"
    if command -v setsid >/dev/null 2>&1; then
        (setsid "$SELF" watchdog "$saved" "$keep_file" "$LAYOUT_KEEP_SECONDS" </dev/null >/dev/null 2>&1 &)
    else
        # Without setsid the watchdog would die with the terminal's process
        # group; say so instead of pretending the guarantee holds.
        notify "setsid is missing: the automatic restore cannot run detached, the new layout stays applied"
    fi

    answer="$(ask_keep)" || answer=""
    case "$answer" in
        keep)
            # The watchdog removes its run directory when it exits, so a
            # missing directory means the window closed before this answer
            # arrived: the previous layout is already back, and saying
            # "kept" would be a lie.
            if [[ ! -d $run_dir ]]; then
                notify "The keep answer arrived after the auto-restore window; the previous layout is back"
            else
                touch "$keep_file"
                notify "Monitor layout kept"
            fi
            ;;
        restore)
            # Cancel the watchdog first, then restore: a double restore is
            # idempotent, but the user asked for it now.
            touch "$keep_file"
            if restore_previous "$saved"; then
                notify "Previous monitor layout restored"
            fi
            ;;
    esac
    return 0
}

# Best-effort keep question: rofi with the control center theme when it is
# readable, no answer when rofi is missing or the window is dismissed — the
# watchdog then restores on its own timer.
ask_keep() {
    command -v rofi >/dev/null 2>&1 || return 1
    local -a args=(-dmenu -i -p "" -no-custom -no-fixed-num-lines)
    [[ -r $CONFIG_HOME/rofi/control-center.rasi ]] && args+=(-theme "$CONFIG_HOME/rofi/control-center.rasi")
    args+=(-theme-str "window { width: 440px; } prompt { enabled: false; } listview { lines: 2; }")
    local choice
    choice="$(printf '%s\n' "Keep this layout" "Restore the previous layout" |
        rofi "${args[@]}")" || return 1
    case "$choice" in
        "Keep this layout") printf 'keep\n' ;;
        "Restore the previous layout") printf 'restore\n' ;;
        *) return 1 ;;
    esac
}

# Wait for the keep file; restore the saved preset when it never appears.
watchdog_mode() {
    local saved="${1:-}" keep_file="${2:-}" seconds="${3:-$LAYOUT_KEEP_SECONDS}"
    if [[ -z $keep_file ]]; then
        err "watchdog needs <saved> <keep-file> [seconds]"
        return 2
    fi
    mkdir -p -- "$STATE_DIR" 2>/dev/null || true

    local deadline=$((SECONDS + seconds)) expired=1
    while ((SECONDS < deadline)); do
        [[ -e $keep_file ]] && { expired=0; break; }
        sleep 0.25
    done
    # Final check: the answer may have landed during the last sleep.
    [[ -e $keep_file ]] && expired=0

    if ((expired)); then
        if restore_previous "$saved"; then
            notify "Monitor layout restored — the new layout was not kept"
        else
            notify "Monitor layout could not be restored — check hosts/$HOST_NAME/monitors.conf.sh"
        fi
    fi
    rm -rf -- "${keep_file%/*}"
}

case "${1:-layout}" in
    layout)
        layout_mode
        ;;
    watchdog)
        watchdog_mode "${2:-}" "${3:-}" "${4:-}"
        ;;
    *)
        printf 'usage: %s [layout|watchdog <saved> <keep-file> <seconds>]\n' "${0##*/}" >&2
        exit 2
        ;;
esac
