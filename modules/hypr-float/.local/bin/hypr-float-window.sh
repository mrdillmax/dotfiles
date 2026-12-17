#!/usr/bin/env bash
# Per-window actions for the float taskbar (083).
#
# The float waybar's hyprland/workspaces module calls this on every click on
# a taskbar window button (workspace-taskbar on-click-window):
#
#   hypr-float-window.sh <address> <button>
#
# <address> is the clicked window's Hyprland address (0x...), <button> the
# pressed button number (1 left, 3 right). Left click focuses the window;
# right click offers minimize / maximize-restore / close through a rofi menu.
# Every action addresses the clicked window explicitly (address:0x...), never
# the focused window, so a click cannot act on a window the focus moved to in
# the meantime.
#
# Minimize reuses the 081 global: HYPR_FLOAT_MINIMIZE() minimizes the FOCUSED
# window, so the action focuses the window first and evals the global second.
# The two hyprctl calls are sequential, so the eval always sees the focus it
# just set. Hyprland 0.57 with a Lua config parses `hyprctl dispatch` as Lua,
# so every action is a Lua dispatcher form (003: the classic syntax is a
# silent no-op there).
#
# Usage: hypr-float-window.sh <address> <button>
set -uo pipefail

REAL_HOME="${HOME:?HOME is not set}"
ROFI_THEME="$REAL_HOME/.config/rofi/launcher.rasi"

die() { printf 'hypr-float-window: %s\n' "$*" >&2; exit 1; }
warn() { printf 'warning: %s\n' "$*" >&2; }

addr="${1:-}"
button="${2:-}"

# The address comes from the bar's click handler, but the value ends up inside
# a Lua string, so only the documented hex form is accepted.
[[ $addr =~ ^0x[0-9a-fA-F]+$ ]] \
    || die "usage: hypr-float-window.sh <address> <button> (got: ${addr:-none} ${button:-none})"

FOCUS_LUA="hl.dsp.focus({ window = \"address:$addr\" })"

dispatch() {
    hyprctl dispatch "$1" >/dev/null || die "dispatch failed: $1"
}

if [[ $button == 1 ]]; then
    dispatch "$FOCUS_LUA"
    exit 0
fi

# Middle click and any other button: no action.
[[ $button == 3 ]] || exit 0

command -v rofi >/dev/null 2>&1 || {
    warn "rofi is not installed; the window menu needs it"
    exit 0
}

choice="$(printf '%s\n' "Minimize" "Maximize / Restore" "Close" \
    | rofi -theme "$ROFI_THEME" -dmenu -i -p "" -no-fixed-num-lines)" \
    || exit 0
[[ -n $choice ]] || exit 0

case "$choice" in
    Minimize)
        dispatch "$FOCUS_LUA"
        hyprctl eval 'if HYPR_FLOAT_MINIMIZE then HYPR_FLOAT_MINIMIZE() end' >/dev/null \
            || die "minimize failed"
        ;;
    "Maximize / Restore")
        dispatch "hl.dsp.window.fullscreen({ window = \"address:$addr\", mode = \"maximized\", action = \"toggle\" })"
        ;;
    Close)
        dispatch "hl.dsp.window.close({ window = \"address:$addr\" })"
        ;;
    *)
        die "unknown menu item: $choice"
        ;;
esac
