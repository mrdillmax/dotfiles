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

check "emoji.lua" "$ROOT/modules/emoji/.config/hypr/emoji.lua" $'BIND\tSUPER + period'
check "emoji.lua command" "$ROOT/modules/emoji/.config/hypr/emoji.lua" $'CMD\trofimoji --action type'
check "recorder.lua" "$ROOT/modules/recorder/.config/hypr/recorder.lua" $'BIND\tSUPER + ALT + R'
check "hypr-float.lua" "$ROOT/modules/hypr-float/.config/hypr/hypr-float.lua" $'RULE\thypr-float-all'
check "osd.lua" "$ROOT/modules/osd/.config/hypr/osd.lua" $'BIND\tXF86AudioRaiseVolume'
check "osd.lua mute" "$ROOT/modules/osd/.config/hypr/osd.lua" $'BIND\tXF86AudioMute'
check "osd.lua brightness" "$ROOT/modules/osd/.config/hypr/osd.lua" $'BIND\tXF86MonBrightnessUp'
# The lid module owns its switch binds; they must execute like every other
# optional snippet (hyprland.lua dofile's lid.lua, laptop hosts only).
check "lid.lua closed" "$ROOT/modules/lid/.config/hypr/lid.lua" $'BIND\tswitch:on:Lid Switch'
check "lid.lua open" "$ROOT/modules/lid/.config/hypr/lid.lua" $'BIND\tswitch:off:Lid Switch'
check "lid.lua closed command" "$ROOT/modules/lid/.config/hypr/lid.lua" $'CMD\tlid-handler.sh closed'
check "lid.lua open command" "$ROOT/modules/lid/.config/hypr/lid.lua" $'CMD\tlid-handler.sh open'
# Starting hyprsunset here raced nightlight.sh restore and could leave two
# daemons on the same IPC socket; the helper owns the daemon lifecycle.
reject "nightlight.lua daemon" "$ROOT/modules/nightlight/.config/hypr/nightlight.lua" $'CMD\thyprsunset'
check "nightlight.lua restore" "$ROOT/modules/nightlight/.config/hypr/nightlight.lua" $'CMD\tnightlight.sh restore'
check "nightlight.lua watch" "$ROOT/modules/nightlight/.config/hypr/nightlight.lua" $'CMD\tnightlight.sh watch'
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

guard_case "osd.lua" osd "$ROOT/modules/osd/.config/hypr/osd.lua" $'BIND\tXF86AudioRaiseVolume'
guard_case "emoji.lua" emoji "$ROOT/modules/emoji/.config/hypr/emoji.lua" $'BIND\tSUPER + period'
guard_case "recorder.lua" recorder "$ROOT/modules/recorder/.config/hypr/recorder.lua" $'BIND\tSUPER + ALT + R'
guard_case "lid.lua" lid-feature "$ROOT/modules/lid/.config/hypr/lid.lua" $'BIND\tswitch:on:Lid Switch'

# The greeter guard has no bind to show: it writes the startup marker when
# enabled and removes a stale one when disabled (autostart.sh waits for it).
mkdir -p "$XDG_STATE_HOME/dotfiles"
printf 'ENABLED=0\n' >"$XDG_STATE_HOME/dotfiles/greeter.conf"
: >"$XDG_RUNTIME_DIR/dotfiles-greeter.lock"
if harness "$ROOT/modules/greeter/.config/hypr/greeter.lua" >/dev/null 2>&1 &&
    [[ ! -e $XDG_RUNTIME_DIR/dotfiles-greeter.lock ]]; then
    pass "greeter.lua disabled removes the stale marker"
else
    fail "greeter.lua disabled left the stale marker"
fi
rm -f "$XDG_STATE_HOME/dotfiles/greeter.conf" \
    "$XDG_RUNTIME_DIR/dotfiles-greeter.lock"
if harness "$ROOT/modules/greeter/.config/hypr/greeter.lua" >/dev/null 2>&1 &&
    [[ -e $XDG_RUNTIME_DIR/dotfiles-greeter.lock ]]; then
    pass "greeter.lua enabled writes the marker"
else
    fail "greeter.lua enabled did not write the marker"
fi

# --- workspaces.lua variant selection -----------------------------------------
# The plugin derives each monitor's base index as the sum of the preceding
# counts, so it can only represent layouts contiguous from 1; a gapped layout
# (e.g. 1-3 + 7-12) must stay on the native variant with absolute bind
# targets, otherwise the plugin closes the gap and the ranges disagree.
ws_harness() {
    lua - "$ROOT/modules/hypr/.config/hypr/workspaces.lua" "$1" <<'LUA'
local file, spec = arg[1], arg[2]
local binds = {}
hl = {
    bind = function(key, action) binds[#binds + 1] = key .. " " .. tostring(action and action._ws) end,
    on = function() end,
    dsp = {
        focus = function(t) return { _ws = t.workspace } end,
        window = { move = function(t) return { _ws = t.workspace } end },
    },
}
local real_require = require
require = function(name)
    if name == "plugins.split-monitor-workspaces" then
        return { setup = function(cfg)
            local prio, maxws = {}, {}
            if cfg.monitor_priority then
                for _, n in ipairs(cfg.monitor_priority) do prio[#prio + 1] = n end
            end
            if cfg.max_workspaces then
                for n, c in pairs(cfg.max_workspaces) do maxws[#maxws + 1] = n .. "=" .. c end
            end
            table.sort(maxws)
            print("SMW_SETUP\t" .. table.concat(prio, ",") .. "\t" .. table.concat(maxws, ","))
        end }
    end
    return real_require(name)
end
local monitors = {}
for part in spec:gmatch("[^,]+") do
    local n, f, c = part:match("^(.-):(%d+):(%d+)$")
    monitors[#monitors + 1] = { name = n, ws_first = tonumber(f), ws_count = tonumber(c) }
end
assert(dofile(file))({ mainMod = "SUPER", monitors = monitors })
for _, b in ipairs(binds) do print("BIND\t" .. b) end
LUA
}

if ws_out="$(ws_harness "A:1:3,B:7:5" 2>&1)"; then
    if [[ $ws_out == *SMW_SETUP* ]]; then
        fail "gapped layout still configures the plugin"
    else
        pass "gapped layout leaves the plugin alone"
    fi
    if [[ $ws_out == *"BIND	SUPER + 7 7"* ]]; then
        pass "gapped layout binds digit keys to their own workspace"
    else
        fail "gapped layout focus binds: $ws_out"
    fi
    if [[ $ws_out == *"BIND	SUPER + 0 10"* ]]; then
        pass "key 0 binds workspace 10"
    else
        fail "key 0 bind missing: $ws_out"
    fi
    for k in 4 5 6 equal; do
        if [[ $ws_out == *"BIND	SUPER + $k "* || $ws_out == *"BIND	SUPER + SHIFT + $k "* ]]; then
            fail "gapped layout binds unmatched key $k"
        else
            pass "gapped layout leaves key $k unbound"
        fi
    done
else
    fail "workspaces.lua gapped harness: $ws_out"
fi

if ws_out="$(ws_harness "A:1:3,B:4:3" 2>&1)"; then
    if [[ $ws_out == *"SMW_SETUP"*"A,B"*"A=3,B=3"* ]]; then
        pass "contiguous layout configures the plugin with both ranges"
    else
        fail "contiguous layout plugin setup: $ws_out"
    fi
    if [[ $ws_out == *"BIND	SUPER + 4 4"* ]]; then
        pass "contiguous layout binds digits to their own workspace"
    else
        fail "contiguous layout bind targets: $ws_out"
    fi
    if [[ $ws_out == *"BIND	SUPER + 7 "* ]]; then
        fail "contiguous layout binds unmatched key 7"
    else
        pass "contiguous layout leaves key 7 unbound"
    fi
else
    fail "workspaces.lua contiguous harness: $ws_out"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
