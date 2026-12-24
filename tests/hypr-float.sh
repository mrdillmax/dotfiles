#!/usr/bin/env bash
# Float mode keeps a state file, toggles the named rule, and converts
# existing windows through hyprctl eval/repl. Verified with stubs only.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HELPER="$ROOT/modules/hypr-float/.local/bin/hypr-float.sh"
LUAF="$ROOT/modules/hypr-float/.config/hypr/hypr-float.lua"
HYPRCONF="$ROOT/modules/hypr/.config/hypr/hyprland.lua"
HYPR_RULES="$ROOT/modules/hypr/.config/hypr/window-rules.lua"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/state" "$work/home"

# hyprctl stub: records every call; answers getoption in the real two-line
# format ("int: N" plus "set: ...") with the repo's default gaps/border, and
# repl with fake window addresses. The rule file tracks set_enabled calls
# like the real compositor (a reload re-registers the rule disabled), so
# the is_enabled repl answer and the desync scenarios drive it directly.
cat >"$work/bin/hyprctl" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >>"$HYPRCTL_LOG"
# Like the real hyprctl, every command needs a live instance.
[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] || exit 1
case "$1" in
    getoption)
        case "$2" in
            general:gaps_in) printf 'int: 5\nset: true\n' ;;
            general:gaps_out) printf 'int: 7\nset: true\n' ;;
            general:border_size) printf 'int: 2\nset: true\n' ;;
            *) printf 'no such option\n' ;;
        esac
        ;;
    eval)
        case "$2" in
            *set_enabled\(true\)*) printf 'true\n' >"$HYPRCTL_RULE" ;;
            *set_enabled\(false\)*) printf 'false\n' >"$HYPRCTL_RULE" ;;
        esac
        ;;
    repl)
        case "$2" in
            *is_enabled*) cat "$HYPRCTL_RULE" 2>/dev/null || printf 'false\n' ;;
            *retiled*) printf '2\n' ;;
            *) printf '0x1,0x2\n' ;;
        esac
        ;;
esac
exit 0
EOF
chmod +x "$work/bin/hyprctl"

export PATH="$work/bin:$PATH"
export STATE_DIR="$work/state"
export HYPRCTL_LOG="$work/calls"
export HYPRCTL_RULE="$work/rule"
export HYPRLAND_INSTANCE_SIGNATURE="test-instance"
export HOME="$work/home"

run() { "$HELPER" "$@"; }
: >"$HYPRCTL_LOG"

# --- OPTIONS and FLOAT_LUA stay in sync ------------------------------------
options_raw="$(sed -n '/^OPTIONS=(/,/^)/p' "$HELPER")"
options=()
while IFS= read -r line; do
    line="${line#"${line%%[![:space:]]*}"}"
    [[ -z $line || $line == \)* || $line == OPTIONS=* ]] && continue
    options+=("$line")
done <<<"$options_raw"

lua_raw="$(sed -n '/^FLOAT_LUA=(/,/^)/p' "$HELPER")"
lua=()
while IFS= read -r line; do
    line="${line#"${line%%[![:space:]]*}"}"
    [[ -z $line || $line == \)* || $line == FLOAT_LUA=* ]] && continue
    lua+=("$line")
done <<<"$lua_raw"

if ((${#options[@]} == ${#lua[@]})); then
    pass "OPTIONS and FLOAT_LUA have the same number of entries"
else
    fail "OPTIONS (${#options[@]}) and FLOAT_LUA (${#lua[@]}) differ"
fi

# --- on ----------------------------------------------------------------------
run on
if [[ -r $STATE_DIR/hypr-float.conf ]] &&
    grep -qF 'general:gaps_in	int:5' "$STATE_DIR/hypr-float.conf" &&
    grep -qF 'general:gaps_out	int:7' "$STATE_DIR/hypr-float.conf" &&
    grep -qF 'general:border_size	int:2' "$STATE_DIR/hypr-float.conf"; then
    pass "on captures gaps and border into the state file"
else
    fail "on did not capture the originals: $(cat "$STATE_DIR/hypr-float.conf" 2>/dev/null)"
fi

if grep -qF 'eval hl.config({ general = { gaps_in = 0 } })' "$HYPRCTL_LOG" &&
    grep -qF 'eval hl.config({ general = { gaps_out = 0 } })' "$HYPRCTL_LOG" &&
    grep -qF 'eval hl.config({ general = { border_size = 0 } })' "$HYPRCTL_LOG"; then
    pass "on zeroes gaps and border"
else
    fail "on did not zero gaps and border: $(cat "$HYPRCTL_LOG")"
fi

if grep -qF 'eval if HYPR_FLOAT_RULE then HYPR_FLOAT_RULE:set_enabled(true) end' "$HYPRCTL_LOG" &&
    grep -q '^repl local floated = {}' "$HYPRCTL_LOG"; then
    pass "on enables the rule and converts existing windows"
else
    fail "on did not toggle the rule or convert windows"
fi

if grep -qF 'floated	0x1' "$STATE_DIR/hypr-float.conf" &&
    grep -qF 'floated	0x2' "$STATE_DIR/hypr-float.conf"; then
    pass "on records the floated window addresses"
else
    fail "on did not record floated addresses: $(cat "$STATE_DIR/hypr-float.conf")"
fi

# The conversion must float before resizing and moving, or the final
# geometry drifts; it must also skip pinned/fullscreen/mpv/imv windows.
convert_block="$(sed -n '/^CONVERT_LUA=/,/^return table.concat/p' "$HELPER")"
if grep -q 'not w.floating' <<<"$convert_block" &&
    grep -q 'not w.pinned' <<<"$convert_block" &&
    grep -q 'w.fullscreen ~= 2' <<<"$convert_block" &&
    grep -q 'w.class ~= "mpv"' <<<"$convert_block" &&
    grep -q 'w.class ~= "imv"' <<<"$convert_block"; then
    pass "conversion skips floating, pinned, true-fullscreen, and mpv/imv windows"
else
    fail "conversion is missing a window guard"
fi
if awk '/action = "enable"/ { f = NR }
        /hl.dsp.window.resize/ { r = NR }
        /hl.dsp.window.move/ { m = NR }
        END { exit !(f && r && m && f < r && r < m) }' <<<"$convert_block"; then
    pass "conversion floats, then resizes, then moves"
else
    fail "conversion does not float -> resize -> move in order"
fi

# --- status ------------------------------------------------------------------
status="$(run status)"
if [[ $status == *'float mode: enabled'* ]] &&
    [[ $status == *'general:gaps_in'*'int:5'* ]] &&
    [[ $status == *'2 windows'* ]]; then
    pass "status shows enabled, captured values, and the window count"
else
    fail "status output wrong: $status"
fi

# --- on twice keeps the captured originals -----------------------------------
run on
if grep -qF 'general:gaps_in	int:5' "$STATE_DIR/hypr-float.conf"; then
    pass "re-enabling preserves the captured originals"
else
    fail "re-enabling overwrote the captured originals"
fi

# --- off ---------------------------------------------------------------------
: >"$HYPRCTL_LOG"
run off
if grep -qF 'eval if HYPR_FLOAT_RULE then HYPR_FLOAT_RULE:set_enabled(false) end' "$HYPRCTL_LOG" &&
    grep -qF 'repl local addrs = { "0x1","0x2" }' "$HYPRCTL_LOG"; then
    pass "off disables the rule and re-tiles the registered windows"
else
    fail "off did not disable the rule or re-tile: $(cat "$HYPRCTL_LOG")"
fi
if grep -qF 'eval hl.config({ general = { gaps_in = 5 } })' "$HYPRCTL_LOG" &&
    grep -qF 'eval hl.config({ general = { gaps_out = 7 } })' "$HYPRCTL_LOG" &&
    grep -qF 'eval hl.config({ general = { border_size = 2 } })' "$HYPRCTL_LOG"; then
    pass "off restores the captured gaps and border"
else
    fail "off did not restore the originals: $(cat "$HYPRCTL_LOG")"
fi
if [[ ! -e $STATE_DIR/hypr-float.conf ]]; then
    pass "off removes the state file"
else
    fail "off left the state file behind"
fi

# Retiling must also skip pinned windows (unfloating pinned crashes).
retile_block="$(sed -n '/local addrs = /,/return tostring(retiled)/p' "$HELPER")"
if grep -q 'not w.pinned' <<<"$retile_block" &&
    grep -q 'action = "disable"' <<<"$retile_block"; then
    pass "re-tile skips pinned windows"
else
    fail "re-tile is missing its pinned guard"
fi

# --- off when not enabled ----------------------------------------------------
: >"$HYPRCTL_LOG"
if run off && ! grep -q 'eval' "$HYPRCTL_LOG"; then
    pass "off without state is a no-op"
else
    fail "off without state did something"
fi

# --- toggle ------------------------------------------------------------------
run toggle
if [[ -r $STATE_DIR/hypr-float.conf ]]; then
    pass "toggle turns float mode on"
else
    fail "toggle did not turn the mode on"
fi
run toggle
if [[ ! -e $STATE_DIR/hypr-float.conf ]]; then
    pass "toggle turns float mode off"
else
    fail "toggle did not turn the mode off"
fi

# --- desync and truly-on toggle (task 184) -----------------------------------
# `hyprctl reload` re-registers the rule disabled while the state file
# survives: one toggle must enable float mode — a file-only check takes the
# disable path first (restores values already in effect, no visible change)
# and needs a second press. The stub's rule file tracks set_enabled, so
# writing "false" simulates the post-reload state.
printf 'general:gaps_in\tint:5\n' >"$STATE_DIR/hypr-float.conf"
printf 'false\n' >"$HYPRCTL_RULE"
: >"$HYPRCTL_LOG"
if run toggle >"$work/toggle.out" 2>&1; then
    if grep -qF 'eval if HYPR_FLOAT_RULE then HYPR_FLOAT_RULE:set_enabled(true) end' "$HYPRCTL_LOG" &&
        grep -q 'float mode enabled' "$work/toggle.out" &&
        [[ $(cat "$HYPRCTL_RULE") == true ]]; then
        pass "one toggle from a desynced state enables float mode"
    else
        fail "desync toggle: out=$(cat "$work/toggle.out") rule=$(cat "$HYPRCTL_RULE" 2>/dev/null) log=$(cat "$HYPRCTL_LOG")"
    fi
else
    fail "desync toggle exited non-zero: $(cat "$work/toggle.out")"
fi

# truly on (state file plus the live rule enabled): one more toggle disables
# and restores the captured value — the live check must not break the off path.
: >"$HYPRCTL_LOG"
if run toggle >"$work/toggle.out" 2>&1; then
    if grep -qF 'eval if HYPR_FLOAT_RULE then HYPR_FLOAT_RULE:set_enabled(false) end' "$HYPRCTL_LOG" &&
        grep -qF 'eval hl.config({ general = { gaps_in = 5 } })' "$HYPRCTL_LOG" &&
        [[ ! -e $STATE_DIR/hypr-float.conf ]]; then
        pass "one toggle from a truly-on state disables and restores"
    else
        fail "truly-on toggle: out=$(cat "$work/toggle.out") log=$(cat "$HYPRCTL_LOG")"
    fi
else
    fail "truly-on toggle exited non-zero: $(cat "$work/toggle.out")"
fi

# is-on: exit status for the control center — state file plus the live rule.
printf 'general:gaps_in\tint:5\n' >"$STATE_DIR/hypr-float.conf"
printf 'true\n' >"$HYPRCTL_RULE"
if run is-on >/dev/null 2>&1; then
    pass "is-on exits 0 while the rule is enabled"
else
    fail "is-on failed while the rule is enabled"
fi
printf 'false\n' >"$HYPRCTL_RULE"
if run is-on >/dev/null 2>&1; then
    fail "is-on exited 0 after the rule was reset"
else
    pass "is-on exits 1 after a reload reset the rule"
fi
rm -f "$STATE_DIR/hypr-float.conf"
if run is-on >/dev/null 2>&1; then
    fail "is-on exited 0 without a state file"
else
    pass "is-on exits 1 without a state file"
fi

# status of a stale state file (rule reset, file survived): disabled plus
# the stale note — never "enabled" from the file alone.
printf 'general:gaps_in\tint:5\n' >"$STATE_DIR/hypr-float.conf"
printf 'false\n' >"$HYPRCTL_RULE"
stale="$(run status)"
if [[ $stale == *'float mode: disabled'* && $stale == *'stale'* ]]; then
    pass "status reports disabled while the state file is stale"
else
    fail "stale status: $stale"
fi
rm -f "$STATE_DIR/hypr-float.conf"

# --- dry-run -----------------------------------------------------------------
: >"$HYPRCTL_LOG"
dry="$(run on --dry-run)"
# Capturing the originals reads options; only eval/repl change anything.
if [[ ! -e $STATE_DIR/hypr-float.conf ]] && ! grep -Eq '^(eval|repl) ' "$HYPRCTL_LOG" &&
    [[ $dry == *'[dry-run]'* ]]; then
    pass "dry-run on changes nothing and prints the plan"
else
    fail "dry-run on leaked changes: $(cat "$HYPRCTL_LOG")"
fi

run on
: >"$HYPRCTL_LOG"
dry="$(run off --dry-run)"
if [[ -r $STATE_DIR/hypr-float.conf ]] && [[ ! -s $HYPRCTL_LOG ]] &&
    [[ $dry == *'[dry-run]'* ]]; then
    pass "dry-run off changes nothing and prints the plan"
else
    fail "dry-run off leaked changes"
fi
rm -f "$STATE_DIR/hypr-float.conf"

# --- session guard -----------------------------------------------------------
if env -u HYPRLAND_INSTANCE_SIGNATURE "$HELPER" on 2>"$work/err"; then
    fail "on succeeded without a Hyprland session"
else
    if grep -q 'not inside a Hyprland session' "$work/err"; then
        pass "on refuses outside a Hyprland session"
    else
        fail "on failed with the wrong message: $(cat "$work/err")"
    fi
fi

# missing-hyprctl guard: require_session checks the binary before anything else
# (a PATH with only bash, so the shebang resolves but hyprctl does not)
mkdir -p "$work/minbin"
ln -sf "$(command -v bash)" "$work/minbin/bash"
if env -i PATH="$work/minbin" HOME="$work/home" "$HELPER" on 2>"$work/err2"; then
    fail "on succeeded without hyprctl installed"
else
    if grep -q 'hyprctl is not installed' "$work/err2"; then
        pass "on refuses when hyprctl is missing"
    else
        fail "on failed with the wrong message: $(cat "$work/err2")"
    fi
fi

# status never claims a mode the live rule does not carry: without a
# session the live query fails (the stub refuses without an instance
# signature, like the real hyprctl), so a surviving state file reports
# disabled + stale instead of enabled.
run on
nostate="$(env -u HYPRLAND_INSTANCE_SIGNATURE "$HELPER" status)"
if [[ $nostate == *'float mode: disabled'* && $nostate == *'stale'* ]]; then
    pass "status without a session reports the stale state file"
else
    fail "no-session status: $nostate"
fi
run off

# --- rule file ----------------------------------------------------------------
if grep -qF 'negative:^(mpv|imv|)' "$LUAF" &&
    grep -q 'size        = "600 400"' "$LUAF" &&
    grep -q 'center      = true' "$LUAF" &&
    grep -q 'border_size = 0' "$LUAF" &&
    grep -q 'enabled = false' "$LUAF"; then
    pass "the rule excludes mpv/imv and empty classes, with float defaults"
else
    fail "the rule is missing its match or float defaults"
fi

# The rule must be registered before the main window rules, so later
# anonymous rules can override it per effect. The main rules live in
# window-rules.lua, so the check spans two files: the hypr-float.lua hook in
# hyprland.lua must come before the window-rules section load, and that
# section must actually carry rules.
hook="$(grep -n 'hypr-float.lua' "$HYPRCONF" | head -1 | cut -d: -f1)"
rules_load="$(grep -n 'load_section("window-rules"' "$HYPRCONF" | head -1 | cut -d: -f1)"
first_rule="$(grep -n 'hl.window_rule(' "$HYPR_RULES" | head -1 | cut -d: -f1)"
if [[ -n $hook && -n $rules_load && -n $first_rule ]] && ((hook < rules_load)); then
    pass "hyprland.lua loads hypr-float.lua before window-rules.lua"
else
    fail "hypr-float.lua hook missing, or it does not precede the window-rules load"
fi

# --- css gap data: Hyprland 0.57 stores gaps as CCssGapData ------------------
# getoption prints "css gap data: <top> <right> <bottom> <left>" even when the
# config set a single value; capture must store it and off must restore it as
# the named Lua table (a positional table is silently zeroed: #14510, #16182).
mkdir -p "$work/bin2" "$work/state2"
cat >"$work/bin2/hyprctl" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >>"$HYPRCTL_LOG"
case "$1" in
    getoption)
        case "$2" in
            general:gaps_in) printf 'css gap data: 5 5 5 5\n' ;;
            general:gaps_out) printf 'css gap data: 7 7 7 7\n' ;;
            general:border_size) printf 'int: 2\nset: true\n' ;;
            *) printf 'no such option\n' ;;
        esac
        ;;
    repl)
        case "$2" in
            *retiled*) printf '2\n' ;;
            *) printf '0x9,0x8\n' ;;
        esac
        ;;
esac
exit 0
EOF
chmod +x "$work/bin2/hyprctl"
export PATH="$work/bin2:$PATH"
export STATE_DIR="$work/state2"
export HYPRCTL_LOG="$work/calls2"
: >"$HYPRCTL_LOG"
run on
if grep -qF 'general:gaps_in	css gap data:5 5 5 5' "$STATE_DIR/hypr-float.conf" &&
    grep -qF 'general:gaps_out	css gap data:7 7 7 7' "$STATE_DIR/hypr-float.conf"; then
    pass "on captures the css gap data values"
else
    fail "on did not capture the css gap data: $(cat "$STATE_DIR/hypr-float.conf" 2>/dev/null)"
fi
: >"$HYPRCTL_LOG"
if run off 2>"$work/err3"; then
    if grep -qF 'eval hl.config({ general = { gaps_in = { top = 5, right = 5, bottom = 5, left = 5 } } })' "$HYPRCTL_LOG" &&
        grep -qF 'eval hl.config({ general = { gaps_out = { top = 7, right = 7, bottom = 7, left = 7 } } })' "$HYPRCTL_LOG" &&
        grep -qF 'eval hl.config({ general = { border_size = 2 } })' "$HYPRCTL_LOG"; then
        pass "off restores css gap data as a named Lua table"
    else
        fail "off did not restore the css gap data: $(cat "$HYPRCTL_LOG")"
    fi
else
    fail "off died on the css gap data value: $(cat "$work/err3")"
fi

# Dispatchers only execute through hl.dispatch()/hl.bind() (0.57 Lua config);
# bare hl.dsp.* calls are no-ops, so conversion and re-tile must wrap them.
: >"$HYPRCTL_LOG"
run on
if grep -qF 'hl.dispatch(hl.dsp.window.float({ window = w, action = "enable" }))' "$HYPRCTL_LOG" &&
    grep -qF 'hl.dispatch(hl.dsp.window.resize({ window = w, x = sw, y = sh }))' "$HYPRCTL_LOG" &&
    grep -qF 'hl.dispatch(hl.dsp.window.move({ window = w, x = x, y = y }))' "$HYPRCTL_LOG"; then
    pass "conversion wraps every dispatcher in hl.dispatch"
else
    fail "conversion sends bare hl.dsp calls that never execute"
fi
run off
if grep -qF 'hl.dispatch(hl.dsp.window.float({ window = w, action = "disable" }))' "$HYPRCTL_LOG"; then
    pass "re-tile wraps the float dispatcher in hl.dispatch"
else
    fail "re-tile sends a bare hl.dsp call that never executes"
fi

# --- minimize/restore (hypr-float.lua, stubbed hl) ---------------------------
# SUPER+X builds tag/move/clear_tags dispatchers; a stub hl environment logs
# every dispatched call (the stub-hl skeleton follows tests/lua-binds.sh; the
# dispatch() log is new here because a bare hl.dsp.* never executes in 0.57,
# so only dispatch()-wrapped calls reach the log).
if command -v lua >/dev/null 2>&1; then
    # Prints the BIND/DISPATCH log of one scenario; SCENARIO picks the calls.
    lua_harness() {
        SCENARIO="$1" lua - "$LUAF" <<'LUA'
local file = arg[1]
local scenario = os.getenv("SCENARIO")
local float_on = scenario ~= "off"
local log, binds = {}, {}

local function rec(line) log[#log + 1] = line end
local function addr(w) return type(w) == "table" and w.address or tostring(w) end

-- Two fake windows on numbered workspaces; `active` is what
-- hl.get_active_window() reports for the current step of the scenario.
local W1 = { address = "0x1", workspace = { id = 3, special = false } }
local W2 = { address = "0x2", workspace = { id = 1, special = false } }
local active = W1

hl = {
    bind = function(keys, fn)
        rec("BIND " .. keys)
        binds[#binds + 1] = fn
    end,
    window_rule = function(spec)
        -- The file registers the rule disabled; every scenario except "off"
        -- simulates hypr-float.sh on having enabled it.
        local enabled = float_on
        return {
            is_enabled  = function() return enabled end,
            set_enabled = function(_, v) enabled = v end,
        }
    end,
    get_active_window = function() return active end,
    get_windows = function() return { W1, W2 } end,
    -- Only the selector form the titlebar bars send (082).
    get_window = function(sel) return ({ ["address:0x2"] = W2 })[sel] end,
    dispatch = function(d)
        if type(d) == "table" and d.__log then rec(d.__log) end
        return d
    end,
    dsp = {
        window = {
            tag = function(t)
                return { __log = ("tag window=%s tag=%s"):format(addr(t.window), tostring(t.tag)) }
            end,
            move = function(t)
                return { __log = ("move window=%s workspace=%s follow=%s"):format(
                    addr(t.window), tostring(t.workspace), tostring(t.follow)) }
            end,
            clear_tags = function(t)
                return { __log = ("clear_tags window=%s"):format(addr(t.window)) }
            end,
        },
    },
}

local ok, err = pcall(dofile, file)
if not ok then
    io.stderr:write(tostring(err) .. "\n")
    os.exit(2)
end

local toggle = binds[1]
local step_ok, step_err = pcall(function()
    if scenario == "minimize" then
        toggle()
    elseif scenario == "restore" then
        toggle()      -- minimize W1
        active = W2   -- focus moved on (follow = false)
        toggle()      -- restores the most recently minimized window: W1
    elseif scenario == "lifo" then
        HYPR_FLOAT_MINIMIZE()  -- stack W1 directly, like the taskbar would
        active = W2
        HYPR_FLOAT_MINIMIZE()  -- stack W2 on top
        toggle()               -- focused W2 is minimized: restore exactly it
        toggle()               -- empty focus match: restore W1
    elseif scenario == "minimize-address" then
        -- The per-window titlebar bars pass their own window's selector.
        HYPR_FLOAT_MINIMIZE("address:0x2")
    elseif scenario == "off" or scenario == "no-window" then
        if scenario == "no-window" then active = nil end
        toggle()
        HYPR_FLOAT_MINIMIZE()
        HYPR_FLOAT_RESTORE()
    else
        error("unknown scenario: " .. tostring(scenario))
    end
end)
if not step_ok then
    io.stderr:write(tostring(step_err) .. "\n")
    os.exit(3)
end

for _, line in ipairs(log) do print(line) end
LUA
    }

    check_log() { # check_log <name> <scenario> <expected log>
        local name="$1" scenario="$2" expected="$3" out
        if ! out="$(lua_harness "$scenario" 2>&1)"; then
            fail "$name: harness failed: $out"
            return
        fi
        if [[ $out == "$expected" ]]; then
            pass "$name"
        else
            fail "$name
  got:  $out
  want: $expected"
        fi
    }

    check_log "minimize tags then moves the focused window to special:minimized" \
        minimize $'BIND SUPER + X\ntag window=0x1 tag=minimized\nmove window=0x1 workspace=special:minimized follow=false'

    check_log "a selector minimizes exactly the named window, not the focused one" \
        minimize-address $'BIND SUPER + X\ntag window=0x2 tag=minimized\nmove window=0x2 workspace=special:minimized follow=false'

    check_log "the keybind restores the last minimized window to its workspace" \
        restore $'BIND SUPER + X\ntag window=0x1 tag=minimized\nmove window=0x1 workspace=special:minimized follow=false\nmove window=0x1 workspace=3 follow=nil\nclear_tags window=0x1'

    check_log "restore is LIFO and restores a focused minimized window exactly" \
        lifo $'BIND SUPER + X\ntag window=0x1 tag=minimized\nmove window=0x1 workspace=special:minimized follow=false\ntag window=0x2 tag=minimized\nmove window=0x2 workspace=special:minimized follow=false\nmove window=0x2 workspace=1 follow=nil\nclear_tags window=0x2\nmove window=0x1 workspace=3 follow=nil\nclear_tags window=0x1'

    check_log "float mode off leaves the keybind inert" \
        off $'BIND SUPER + X'

    check_log "no focused window minimizes nothing" \
        no-window $'BIND SUPER + X'
else
    pass "lua is not installed; minimize/restore execution skipped"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
