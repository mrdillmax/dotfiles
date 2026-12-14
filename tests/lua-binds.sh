#!/usr/bin/env bash
# Optional Lua files run in the global environment: their binds must work
# without hyprland.lua's chunk locals.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

if ! command -v lua >/dev/null 2>&1; then
    pass "lua is not installed; optional bind execution skipped"
    printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
    exit 0
fi

# The task 105 state guards read $XDG_STATE_HOME/dotfiles/<feature>.conf;
# pin both XDG roots so the host's real state can never decide whether a
# bind registers. An absent feature file means enabled.
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export XDG_STATE_HOME="$work/state"
export XDG_RUNTIME_DIR="$work/runtime"
mkdir -p "$XDG_STATE_HOME" "$XDG_RUNTIME_DIR"

# Hyprland embeds Lua 5.5; the `lua` on PATH can be a different version, and
# builtins differ (os.execute: exit status on LuaJIT/5.1, true, "exit",
# status on 5.2+). Keep the harness stubs version-independent.
harness() {
    lua - "$1" <<'LUA'
local file = arg[1]
local binds, cmds = {}, {}
hl = {
    bind = function(key) binds[#binds + 1] = key end,
    exec_cmd = function(cmd) cmds[#cmds + 1] = cmd end,
    on = function() end,
    dsp = { exec_cmd = function(cmd) cmds[#cmds + 1] = cmd return cmd end },
    window_rule = function(t)
        print("RULE\t" .. tostring(t.name))
        return {}
    end,
    config = function(t)
        if t.gestures then
            for k, v in pairs(t.gestures) do print("CONFIG\t" .. k .. "\t" .. tostring(v)) end
        end
    end,
    gesture = function(t)
        local action = t.action
        if type(action) == "table" then action = "table" end
        print("GESTURE\t" .. tostring(t.fingers) .. "\t" .. tostring(t.direction) .. "\t" .. tostring(action))
        -- Function actions run when the gesture fires; call them here so the
        -- command they exec_cmd shows up in the output (a nil command never
        -- reaches the CMD line and fails the matching check).
        if type(t.action) == "function" then
            local ok, err = pcall(t.action)
            if not ok then print("GESTURE_ERR\t" .. tostring(err)) end
        end
    end,
}
local ok, err = pcall(dofile, file)
if not ok then
    io.stderr:write(tostring(err) .. "\n")
    os.exit(2)
end
for _, key in ipairs(binds) do print("BIND\t" .. key) end
for _, cmd in ipairs(cmds) do print("CMD\t" .. cmd) end
LUA
}

check() {
    local name="$1" file="$2" want="$3"
    local out
    if ! out="$(harness "$file" 2>&1)"; then
        fail "$name does not execute: $out"
        return
    fi
    if [[ $out == *"$want"* ]]; then
        pass "$name registers: $want"
    else
        fail "$name is missing: $want (got: $out)"
    fi
}

reject() {
    local name="$1" file="$2" unwanted="$3"
    local out
    if ! out="$(harness "$file" 2>&1)"; then
        fail "$name does not execute: $out"
        return
    fi
    if [[ $out == *"$unwanted"* ]]; then
        fail "$name still registers: $unwanted"
    else
        pass "$name does not register: $unwanted"
    fi
}

check "emoji.lua" "$ROOT/modules/emoji/home/.config/hypr/emoji.lua" $'BIND\tSUPER + period'
check "emoji.lua command" "$ROOT/modules/emoji/home/.config/hypr/emoji.lua" $'CMD\trofimoji --action type'
check "recorder.lua" "$ROOT/modules/recorder/home/.config/hypr/recorder.lua" $'BIND\tSUPER + ALT + R'
check "hypr-float.lua" "$ROOT/modules/hypr-float/home/.config/hypr/hypr-float.lua" $'RULE\thypr-float-all'
check "osd.lua" "$ROOT/modules/osd/home/.config/hypr/osd.lua" $'BIND\tXF86AudioRaiseVolume'
check "osd.lua mute" "$ROOT/modules/osd/home/.config/hypr/osd.lua" $'BIND\tXF86AudioMute'
check "osd.lua brightness" "$ROOT/modules/osd/home/.config/hypr/osd.lua" $'BIND\tXF86MonBrightnessUp'
# The lid module owns its switch binds; they must execute like every other
# optional snippet (hyprland.lua dofile's lid.lua, laptop hosts only).
check "lid.lua closed" "$ROOT/modules/lid/home/.config/hypr/lid.lua" $'BIND\tswitch:on:Lid Switch'
check "lid.lua open" "$ROOT/modules/lid/home/.config/hypr/lid.lua" $'BIND\tswitch:off:Lid Switch'
check "lid.lua closed command" "$ROOT/modules/lid/home/.config/hypr/lid.lua" $'CMD\tlid-handler.sh closed'
check "lid.lua open command" "$ROOT/modules/lid/home/.config/hypr/lid.lua" $'CMD\tlid-handler.sh open'
# Starting hyprsunset here raced nightlight.sh restore and could leave two
# daemons on the same IPC socket; the helper owns the daemon lifecycle.
reject "nightlight.lua daemon" "$ROOT/modules/nightlight/home/.config/hypr/nightlight.lua" $'CMD\thyprsunset'
check "nightlight.lua restore" "$ROOT/modules/nightlight/home/.config/hypr/nightlight.lua" $'CMD\tnightlight.sh restore'
check "nightlight.lua watch" "$ROOT/modules/nightlight/home/.config/hypr/nightlight.lua" $'CMD\tnightlight.sh watch'
check "input.lua" "$ROOT/hosts/laptop/input.lua" $'GESTURE\t3\thorizontal\tworkspace'
check "input.lua window move" "$ROOT/hosts/laptop/input.lua" $'GESTURE\t4\thorizontal\ttable'
check "input.lua distance" "$ROOT/hosts/laptop/input.lua" $'CONFIG\tworkspace_swipe_distance\t300'
check "input.lua cancel ratio" "$ROOT/hosts/laptop/input.lua" $'CONFIG\tworkspace_swipe_cancel_ratio\t0.5'
check "input.lua terminal gesture" "$ROOT/hosts/laptop/input.lua" $'GESTURE\t4\tup\tfunction'
check "input.lua terminal command" "$ROOT/hosts/laptop/input.lua" $'CMD\tkitty'
# Hyprland gestures have no "tap" direction (TrackpadGestures.cpp
# dirForString); hl.gesture rejects it at config load.
reject "input.lua tap gesture" "$ROOT/hosts/laptop/input.lua" $'GESTURE\t4\ttap'

# --- task 105 state guards ----------------------------------------------------
# Each optional module's own lua reads its $STATE_DIR feature file and skips
# the binds on ENABLED=0; an absent file or ENABLED=1 keeps them.

guard_case() {
    local name="$1" feature="$2" file="$3" want="$4"
    mkdir -p "$XDG_STATE_HOME/dotfiles"
    printf 'ENABLED=0\n' >"$XDG_STATE_HOME/dotfiles/$feature.conf"
    reject "$name disabled" "$file" "$want"
    printf 'ENABLED=1\n' >"$XDG_STATE_HOME/dotfiles/$feature.conf"
    check "$name enabled" "$file" "$want"
    rm -f "$XDG_STATE_HOME/dotfiles/$feature.conf"
}

guard_case "osd.lua" osd "$ROOT/modules/osd/home/.config/hypr/osd.lua" $'BIND\tXF86AudioRaiseVolume'
guard_case "emoji.lua" emoji "$ROOT/modules/emoji/home/.config/hypr/emoji.lua" $'BIND\tSUPER + period'
guard_case "recorder.lua" recorder "$ROOT/modules/recorder/home/.config/hypr/recorder.lua" $'BIND\tSUPER + ALT + R'
guard_case "lid.lua" lid-feature "$ROOT/modules/lid/home/.config/hypr/lid.lua" $'BIND\tswitch:on:Lid Switch'

# The greeter guard has no bind to show: it writes the startup marker when
# enabled and removes a stale one when disabled (autostart.sh waits for it).
mkdir -p "$XDG_STATE_HOME/dotfiles"
printf 'ENABLED=0\n' >"$XDG_STATE_HOME/dotfiles/greeter.conf"
: >"$XDG_RUNTIME_DIR/dotfiles-greeter.lock"
if harness "$ROOT/modules/greeter/home/.config/hypr/greeter.lua" >/dev/null 2>&1 &&
    [[ ! -e $XDG_RUNTIME_DIR/dotfiles-greeter.lock ]]; then
    pass "greeter.lua disabled removes the stale marker"
else
    fail "greeter.lua disabled left the stale marker"
fi
rm -f "$XDG_STATE_HOME/dotfiles/greeter.conf" \
    "$XDG_RUNTIME_DIR/dotfiles-greeter.lock"
if harness "$ROOT/modules/greeter/home/.config/hypr/greeter.lua" >/dev/null 2>&1 &&
    [[ -e $XDG_RUNTIME_DIR/dotfiles-greeter.lock ]]; then
    pass "greeter.lua enabled writes the marker"
else
    fail "greeter.lua enabled did not write the marker"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
