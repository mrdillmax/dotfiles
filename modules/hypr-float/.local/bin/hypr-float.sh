#!/usr/bin/env bash
# Toggle a Windows-like float mode for Hyprland.
#
# While the mode is on, gaps and the window border go to 0, the
# hypr-float-all rule (registered by hypr-float.lua) floats newly mapped
# windows at 600x400 centered, and existing tiled windows are converted to
# float keeping their position and size. The values that were active before
# the first enable are captured with `hyprctl getoption` and kept in
# ~/.local/state/dotfiles/hypr-float.conf, together with the addresses of
# the windows the script floated. Enabling again never overwrites the
# captured values, so `off` always restores the real pre-float state and
# re-tiles exactly the windows the script floated.
#
# Windows that were already floating (mpv, dialogs) are never touched.
# Pinned and true-fullscreen windows are skipped: unfloating a pinned
# window can crash the compositor (upstream discussion #16291), and a
# fullscreen window must stay fullscreen. Maximized windows (internal
# fullscreen state 1) are tiled windows and get converted like the rest;
# only state 2 (fullscreen) is skipped.
#
# The titlebar companion (082, hypr-float-titlebar.py) follows the mode:
# `on` starts it (pidfile in the state dir, idempotent), `off` stops it.
# It is optional — a missing binary only warns, float mode still works.
#
# The taskbar companion (083) follows the mode the same way: `on` starts a
# second waybar instance with the float taskbar config (a bottom bar with the
# start menu and the window list), `off` stops it. Like the titlebar it is
# optional — a missing binary or config file only warns.
#
# The toggle decides against the live rule, not just the state file (see
# live_float_on), and `is-on` exposes that verdict for the control center.
#
# Usage:
#   hypr-float.sh on|off|toggle|status|is-on [--dry-run]
set -uo pipefail

REAL_HOME="${HOME:?HOME is not set}"
STATE_DIR="${STATE_DIR:-${XDG_STATE_HOME:-$REAL_HOME/.local/state}/dotfiles}"
STATE_FILE="$STATE_DIR/hypr-float.conf"

# Titlebar companion: looked up on PATH like the other module scripts
# (~/.local/bin is on the session PATH via uwsm/fish); state next to the
# captured-values file so tests can redirect it.
TITLEBAR_BIN="hypr-float-titlebar.py"
TITLEBAR_PIDFILE="$STATE_DIR/hypr-float-titlebar.pid"
TITLEBAR_LOG="$STATE_DIR/hypr-float-titlebar.log"

# Taskbar companion (083): a second waybar instance with its own config
# fragment (stowed by this module into ~/.config/waybar/). The config and
# style paths are overridable for the tests, like STATE_DIR.
TASKBAR_BIN="waybar"
TASKBAR_CONFIG="${TASKBAR_CONFIG:-$REAL_HOME/.config/waybar/float.jsonc}"
TASKBAR_STYLE="${TASKBAR_STYLE:-$REAL_HOME/.config/waybar/style.css}"
TASKBAR_PIDFILE="$STATE_DIR/hypr-float-taskbar.pid"
TASKBAR_LOG="$STATE_DIR/hypr-float-taskbar.log"

# Options captured once on the first enable (same keys as gamemode.sh).
# 0.57 reports gaps_in/gaps_out as CCssGapData; raw_to_lua handles the type.
OPTIONS=(
    general:gaps_in
    general:gaps_out
    general:border_size
)

# Lua literals applied while float mode is on.
FLOAT_LUA=(
    general:gaps_in=0
    general:gaps_out=0
    general:border_size=0
)

# Floats every tiled window and restores its captured box. Windows already
# floating, pinned, true fullscreen (state 2), or owned by mpv/imv are
# skipped. `hyprctl repl` returns the addresses it floated, comma-separated;
# the script keeps them in the state file so `off` re-tiles exactly those.
# hl.dsp.* only returns a dispatcher — it executes nothing until wrapped in
# hl.dispatch() (0.57 Lua config), hence the wrappers below.
CONVERT_LUA='local floated = {}
for _, w in ipairs(hl.get_windows()) do
    if not w.floating and not w.pinned and w.fullscreen ~= 2
        and w.class ~= "mpv" and w.class ~= "imv" then
        local x, y = w.at.x, w.at.y
        local sw, sh = w.size.x, w.size.y
        hl.dispatch(hl.dsp.window.float({ window = w, action = "enable" }))
        hl.dispatch(hl.dsp.window.resize({ window = w, x = sw, y = sh }))
        hl.dispatch(hl.dsp.window.move({ window = w, x = x, y = y }))
        floated[#floated + 1] = w.address
    end
end
return table.concat(floated, ",")'

DRY_RUN=0
COMMAND=""

usage() {
    cat <<'EOF'
Usage: hypr-float.sh <on|off|toggle|status|is-on> [--dry-run]

  on       capture the current values once, zero gaps and border, float
           existing tiled windows (keeping position and size), and let the
           hypr-float-all rule float new windows at 600x400 centered
  off      re-tile the windows this script floated, restore the captured
           values, and disable the rule (no-op when float mode is off)
  toggle   on when off, off when on (decided on the live rule)
  status   show whether float mode is enabled and the captured values
  is-on    exit 0 when the mode is live-on (state file + enabled rule);
           for the control center row label, prints nothing
  --dry-run  print the hyprctl commands, change nothing
EOF
}

die() { printf 'hypr-float: %s\n' "$*" >&2; exit 1; }
info() { printf ':: %s\n' "$*"; }
ok() { printf 'ok %s\n' "$*"; }
warn() { printf 'warning: %s\n' "$*" >&2; }

while (($#)); do
    case "$1" in
        on|off|toggle|status|is-on)
            [[ -z $COMMAND ]] || die "only one command is allowed"
            COMMAND="$1"
            ;;
        --dry-run) DRY_RUN=1 ;;
        -h|--help) usage; exit 0 ;;
        *) die "unknown option: $1 (see --help)" ;;
    esac
    shift
done

[[ -n $COMMAND ]] || { usage >&2; exit 2; }

trim() {
    local value="$1"
    value="${value#"${value%%[![:space:]]*}"}"
    value="${value%"${value##*[![:space:]]}"}"
    printf '%s' "$value"
}

require_session() {
    command -v hyprctl >/dev/null 2>&1 || die "hyprctl is not installed"
    [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]] \
        || die "not inside a Hyprland session (HYPRLAND_INSTANCE_SIGNATURE is unset)"
}

# "bool: true" -> "bool:true"; empty on failure.
read_option() {
    local key="$1" raw first

    raw="$(hyprctl getoption "$key" 2>/dev/null || true)"
    [[ -n $raw ]] || return 1
    grep -q '^no such option' <<<"$raw" && return 1

    first="$(sed -n '1p' <<<"$raw")"
    [[ -n $first ]] || return 1
    printf '%s:%s\n' "$(trim "${first%%:*}")" "$(trim "${first#*:}")"
}

# True when the hypr-float-all rule is enabled live. The named rule is the
# mode's dedicated runtime state: `hyprctl reload` re-registers it disabled
# (the config declares enabled = false) while the state file survives, so a
# file-only toggle would disable first with no visible change and need a
# second press. `hyprctl repl` prints the result via tostring() (eval
# discards return values); surrounding quotes are stripped like every other
# repl result the script parses. A nil handle (helper installed without the
# config) evaluates to false, so the check degrades to "off".
live_float_on() {
    local raw
    raw="$(hyprctl repl 'return HYPR_FLOAT_RULE ~= nil and HYPR_FLOAT_RULE:is_enabled()' 2>/dev/null)" || return 1
    [[ -n $raw ]] || return 1
    raw="${raw%\"}"
    raw="${raw#\"}"
    raw="$(trim "$raw")"
    [[ $raw == true ]]
}

# raw type:value -> Lua literal; fails on unknown or malformed values.
raw_to_lua() {
    local raw="$1" type value

    type="${raw%%:*}"
    value="$(trim "${raw#*:}")"

    case "$type" in
        bool)
            case "$value" in
                true|false) printf '%s' "$value" ;;
                *) return 1 ;;
            esac
            ;;
        int)
            [[ $value =~ ^-?[0-9]+$ ]] || return 1
            printf '%s' "$value"
            ;;
        float)
            [[ $value =~ ^-?[0-9]+(\.[0-9]+)?$ ]] || return 1
            printf '%s' "$value"
            ;;
        "css gap data")
            # 0.57 CCssGapData: "css gap data: <top> <right> <bottom> <left>"
            # (CSS order) even for a single configured value. hl.config takes
            # an integer or the named table; a positional table is silently
            # zeroed (upstream discussions #14510, #16182).
            local -a sides=()
            local side
            read -r -a sides <<<"$value"
            ((${#sides[@]} == 4)) || return 1
            for side in "${sides[@]}"; do
                [[ $side =~ ^-?[0-9]+$ ]] || return 1
            done
            printf '{ top = %s, right = %s, bottom = %s, left = %s }' \
                "${sides[@]}"
            ;;
        str)
            value="${value//\\/\\\\}"
            value="${value//\"/\\\"}"
            printf '"%s"' "$value"
            ;;
        *) return 1 ;;
    esac
}

apply_lua() {
    local lua="$1"

    if ((DRY_RUN)); then
        info "[dry-run] hyprctl eval \"$lua\""
        return 0
    fi

    hyprctl eval "$lua" >/dev/null 2>&1 || {
        warn "failed to apply: $lua"
        return 1
    }
}

# option:path -> hl.config({ path = { to = { key = value } } })
apply_option() {
    local key="$1" literal="$2" nested="" part
    local -a parts=()

    IFS=: read -r -a parts <<<"$key"
    ((${#parts[@]})) || return 1

    local i
    for ((i = ${#parts[@]} - 1; i >= 0; i--)); do
        part="${parts[$i]}"
        if [[ -z $nested ]]; then
            nested="$part = $literal"
        else
            nested="$part = { $nested }"
        fi
    done

    apply_lua "hl.config({ $nested })"
}

write_state() {
    local tmp

    if ((DRY_RUN)); then
        info "[dry-run] would write $STATE_FILE"
        return 0
    fi

    mkdir -p -- "$STATE_DIR"
    tmp="$(mktemp)"
    {
        printf '# Original Hyprland values captured before float mode.\n'
        printf '# Do not edit while float mode is enabled.\n'
        local i
        for i in "${!OPTIONS[@]}"; do
            printf '%s\t%s\n' "${OPTIONS[$i]}" "${CAPTURED[$i]}"
        done
    } >"$tmp"
    chmod 0600 "$tmp"
    mv -f -- "$tmp" "$STATE_FILE"
}

read_state() {
    local key value

    [[ -r $STATE_FILE ]] || return 1
    while IFS=$'\t' read -r key value; do
        [[ -z $key || $key == \#* ]] && continue
        printf '%s\t%s\n' "$key" "$value"
    done <"$STATE_FILE"
}

capture_originals() {
    local i raw

    CAPTURED=()
    for i in "${!OPTIONS[@]}"; do
        raw="$(read_option "${OPTIONS[$i]}")" \
            || die "cannot read Hyprland option ${OPTIONS[$i]}"
        CAPTURED+=("$raw")
    done
}

# Record one floated window address, unless it is already in the state.
# The caller validates the address format before calling.
record_floated() {
    local addr="$1"

    grep -qF "$(printf 'floated\t%s' "$addr")" "$STATE_FILE" 2>/dev/null && return 0

    printf 'floated\t%s\n' "$addr" >>"$STATE_FILE"
}

enable_float() {
    local i key literal applied=0

    require_session
    capture_originals

    if [[ -f $STATE_FILE ]]; then
        # True on both the re-enable path and the post-reload desync path
        # (the state file survived while the rule was reset), so the
        # wording must not claim the mode is actually running.
        warn "float originals are already captured; they are preserved"
    else
        write_state || die "cannot write $STATE_FILE"
    fi

    for i in "${!FLOAT_LUA[@]}"; do
        key="${FLOAT_LUA[$i]%%=*}"
        literal="${FLOAT_LUA[$i]#*=}"
        apply_option "$key" "$literal" || return 1
        applied=$((applied + 1))
    done

    # Float windows mapped from now on; the rule starts disabled in the
    # config, so this is what switches the mode for new windows.
    apply_lua 'if HYPR_FLOAT_RULE then HYPR_FLOAT_RULE:set_enabled(true) end' || return 1

    if ((DRY_RUN)); then
        info '[dry-run] hyprctl repl <convert existing tiled windows>'
        info '[dry-run] would record the floated window addresses'
        info '[dry-run] would start the titlebar'
        info '[dry-run] would start the float taskbar'
        ok "float mode would be enabled ($applied options changed)"
        return 0
    fi

    # Convert the windows that are tiled right now. `hyprctl repl` returns
    # the addresses it floated; an empty result comes back as "".
    local resp
    resp="$(hyprctl repl "$CONVERT_LUA" 2>/dev/null)" || {
        warn "failed to convert existing windows"
        return 1
    }
    resp="${resp%\"}"
    resp="${resp#\"}"

    local -a floated=()
    if [[ -n $resp ]]; then
        IFS=, read -r -a floated <<<"$resp"
    fi

    local addr converted=0
    for addr in "${floated[@]}"; do
        if [[ $addr =~ ^0x[0-9a-fA-F]+$ ]]; then
            record_floated "$addr"
            converted=$((converted + 1))
        else
            warn "ignoring malformed window address: $addr"
        fi
    done

    ok "float mode enabled ($applied options changed, $converted windows converted)"
    start_titlebar
    start_taskbar
}

disable_float() {
    local key value literal restored=0
    local -a keys=() literals=() floated=()

    require_session

    if [[ ! -r $STATE_FILE ]]; then
        warn "float mode is not enabled (no state file)"
        return 0
    fi

    while IFS=$'\t' read -r key value; do
        if [[ $key == floated ]]; then
            floated+=("$value")
            continue
        fi
        literal="$(raw_to_lua "$value")" \
            || die "invalid stored value for $key: $value"
        keys+=("$key")
        literals+=("$literal")
    done < <(read_state)

    if ((${#keys[@]} == 0)); then
        warn "no captured values in $STATE_FILE; leaving it untouched"
        return 1
    fi

    # Build the address list for the re-tile script; the state file is only
    # trusted for hex addresses, so the Lua stays injection-free.
    local -a quoted=()
    local addr
    for addr in "${floated[@]}"; do
        [[ $addr =~ ^0x[0-9a-fA-F]+$ ]] || {
            warn "ignoring malformed window address: $addr"
            continue
        }
        quoted+=("\"$addr\"")
    done

    local retile_lua=""
    if ((${#quoted[@]})); then
        local addr_list
        addr_list="$(IFS=,; printf '%s' "${quoted[*]}")"
        retile_lua="$(cat <<EOF
local addrs = { $addr_list }
local retiled = 0
for _, addr in ipairs(addrs) do
    for _, w in ipairs(hl.get_windows()) do
        if w.address == addr and w.floating and not w.pinned then
            hl.dispatch(hl.dsp.window.float({ window = w, action = "disable" }))
            retiled = retiled + 1
            break
        end
    end
end
return tostring(retiled)
EOF
)"
    fi

    if ((DRY_RUN)); then
        info '[dry-run] would stop the titlebar'
        info '[dry-run] would stop the float taskbar'
        info '[dry-run] hyprctl eval <disable hypr-float-all rule>'
        if [[ -n $retile_lua ]]; then
            info "[dry-run] hyprctl repl <re-tile ${#floated[@]} windows>"
        fi
        local i
        for i in "${!keys[@]}"; do
            apply_option "${keys[$i]}" "${literals[$i]}" || return 1
        done
        info "[dry-run] would remove $STATE_FILE"
        return 0
    fi

    # Stop the bars before the rule goes off, so they cannot track the
    # re-tiling in progress.
    stop_titlebar
    stop_taskbar

    # Turn the rule off before re-tiling so its effects cannot interfere.
    apply_lua 'if HYPR_FLOAT_RULE then HYPR_FLOAT_RULE:set_enabled(false) end' || return 1

    local resp retiled=0
    if [[ -n $retile_lua ]]; then
        resp="$(hyprctl repl "$retile_lua" 2>/dev/null)" || {
            warn "failed to re-tile the floated windows"
            return 1
        }
        [[ $resp =~ ^[0-9]+$ ]] && retiled="$resp"
    fi

    local i
    for i in "${!keys[@]}"; do
        apply_option "${keys[$i]}" "${literals[$i]}" || return 1
        restored=$((restored + 1))
    done

    rm -f -- "$STATE_FILE"
    ok "float mode disabled ($restored options restored, $retiled windows re-tiled)"
    return 0
}

show_status() {
    local key value count=0

    if [[ ! -r $STATE_FILE ]]; then
        printf 'float mode: disabled\n'
        printf 'state: %s (missing)\n' "$STATE_FILE"
        return 0
    fi

    # The state file only says the mode was enabled once; the live rule
    # says whether it still is after a reload or a restart.
    if ! live_float_on; then
        printf 'float mode: disabled\n'
        printf 'state: %s (stale; toggle resyncs)\n' "$STATE_FILE"
        return 0
    fi

    printf 'float mode: enabled\n'
    printf 'state: %s\n' "$STATE_FILE"
    while IFS=$'\t' read -r key value; do
        if [[ $key == floated ]]; then
            count=$((count + 1))
            continue
        fi
        printf '  %-24s %s\n' "$key" "$value"
    done < <(read_state)
    printf '  %-24s %d windows\n' floated "$count"
}

# --- companion bars: titlebar (082) and taskbar (083) ------------------------
# The pidfile doubles as the "already running" check, so re-enabling float
# mode (the resync path after a config reload) never stacks two bars.

# <pidfile> -> the pid it holds, when that process is still alive.
companion_pid() {
    local pid
    [[ -r $1 ]] || return 1
    pid="$(<"$1")"
    [[ $pid =~ ^[0-9]+$ ]] || return 1
    kill -0 "$pid" 2>/dev/null || return 1
    printf '%s' "$pid"
}

titlebar_pid() { companion_pid "$TITLEBAR_PIDFILE"; }

start_titlebar() {
    local bin
    bin="$(command -v "$TITLEBAR_BIN")" || {
        warn "$TITLEBAR_BIN not found; continuing without the titlebar"
        return 0
    }
    titlebar_pid >/dev/null && return 0
    rm -f -- "$TITLEBAR_PIDFILE"
    mkdir -p -- "$STATE_DIR"
    nohup "$bin" >>"$TITLEBAR_LOG" 2>&1 &
    printf '%s\n' "$!" >"$TITLEBAR_PIDFILE"
    info "titlebar started (pid $!)"
}

stop_titlebar() {
    local pid
    if pid="$(titlebar_pid)"; then
        kill "$pid" 2>/dev/null || true
        info "titlebar stopped (pid $pid)"
    fi
    rm -f -- "$TITLEBAR_PIDFILE"
}

taskbar_pid() { companion_pid "$TASKBAR_PIDFILE"; }

start_taskbar() {
    local bin
    bin="$(command -v "$TASKBAR_BIN")" || {
        warn "$TASKBAR_BIN not found; continuing without the float taskbar"
        return 0
    }
    if [[ ! -r $TASKBAR_CONFIG || ! -r $TASKBAR_STYLE ]]; then
        warn "float taskbar files missing ($TASKBAR_CONFIG, $TASKBAR_STYLE); continuing without it"
        return 0
    fi
    taskbar_pid >/dev/null && return 0
    rm -f -- "$TASKBAR_PIDFILE"
    mkdir -p -- "$STATE_DIR"
    # Launched directly, not through `uwsm app`: the pidfile must hold the
    # bar's own pid so `off` can kill it (uwsm app returns through a scope
    # wrapper). waybar is a Wayland client, so it dies with the session.
    nohup "$bin" -c "$TASKBAR_CONFIG" -s "$TASKBAR_STYLE" \
        >>"$TASKBAR_LOG" 2>&1 &
    printf '%s\n' "$!" >"$TASKBAR_PIDFILE"
    info "float taskbar started (pid $!)"
}

stop_taskbar() {
    local pid
    if pid="$(taskbar_pid)"; then
        kill "$pid" 2>/dev/null || true
        info "float taskbar stopped (pid $pid)"
    fi
    rm -f -- "$TASKBAR_PIDFILE"
}

case "$COMMAND" in
    on)     enable_float ;;
    off)    disable_float ;;
    toggle)
        # The state file says float mode was enabled once; the live rule
        # says whether it still is after a reload or a restart.
        if [[ -r $STATE_FILE ]] && live_float_on; then
            disable_float
        else
            enable_float
        fi
        ;;
    is-on)
        # Exit status only, for the control center row label: 0 when the
        # mode is live-on (state file present and the rule enabled), the
        # same condition the toggle disables against. Never dies outside
        # a session — the label must render even when Hyprland is gone.
        [[ -r $STATE_FILE ]] && live_float_on
        ;;
    status) show_status ;;
esac
