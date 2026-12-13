#!/usr/bin/env bash
# Workspace binds in hyprland.lua: the 12 keys must map to absolute
# workspaces 1-12 in key order, in both variants (native dispatcher and
# split-monitor-workspaces plugin), including the fallback for a missing or
# malformed monitors.lua.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

if ! command -v lua >/dev/null 2>&1; then
    pass "lua is not installed; workspace bind check skipped"
    printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
    exit 0
fi

TWO_MON='{{name="HDMI-A-2",ws_first=1,ws_count=6},{name="DP-1",ws_first=7,ws_count=6}}'
MALFORMED='{{name="DP-1",ws_first="x",ws_count=6}}'

run_case() {
    local name="$1" mon_src="$2" plugin="$3" setup_mode="$4"
    local out rc before_pass before_fail line
    out="$(lua - "$name" "$mon_src" "$plugin" "$setup_mode" \
        "$ROOT/modules/hypr/home/.config/hypr/hyprland.lua" <<'LUA'
local name, mon_src, use_plugin, setup_mode, file =
    arg[1], arg[2], arg[3] == "1", arg[4], arg[5]

local f = assert(io.open(file, "r"))
local src = f:read("a")
f:close()

-- The section between the markers is the code under test; the rest of
-- hyprland.lua needs the full Hyprland API.
local start = src:find("-- --- SWITCH WORKSPACES", 1, true)
local stop = src:find("-- --- WINDOWS AND WORKSPACES", 1, true)
if not start or not stop or stop <= start then
    io.stderr:write(name .. ": markers not found\n")
    os.exit(2)
end

local binds, setups = {}, {}
hl = {
    bind = function(key, action, opts)
        binds[#binds + 1] = { key = key, action = action, opts = opts }
    end,
    dsp = {
        focus = function(args) return { kind = "focus", args = args } end,
        window = { move = function(args) return { kind = "move", args = args } end },
    },
}
mainMod = "SUPER"
monitors = assert(load("return " .. mon_src))() or {}

-- Detection is require-based, so the variant is driven by whether the plugin
-- module resolves. Do not stub os.execute here: the LuaJIT-era stub ("the
-- exit status") masked task 070 — Hyprland embeds Lua 5.5, where os.execute
-- returns no bare 0 and fails inside the compositor entirely. Pin the search
-- path so the native cases fail on require regardless of the CWD (the
-- default ./?.lua could otherwise find a stray plugins/ tree).
package.path = ""
if use_plugin then
    package.preload["plugins.split-monitor-workspaces"] = function()
        return { setup = function(t) setups[#setups + 1] = t end }
    end
end

local chunk = assert(load(src:sub(start, stop - 1), "ws-section"))
local ok, err = pcall(chunk)
if not ok then
    io.stderr:write(name .. ": " .. tostring(err) .. "\n")
    os.exit(2)
end

local failures = 0
local function check(cond, msg)
    if cond then
        print("PASS " .. msg)
    else
        print("FAIL " .. msg)
        failures = failures + 1
    end
end

local want_keys = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "minus", "equal" }

local function bind_ok(b, want_key, kind, ws, want_dont_inhibit)
    if not b or b.key ~= want_key then return false end
    if type(b.action) ~= "table" or b.action.kind ~= kind then return false end
    if type(b.action.args) ~= "table" or b.action.args.workspace ~= ws then return false end
    if want_dont_inhibit then
        return type(b.opts) == "table" and b.opts.dont_inhibit == true
    end
    return b.opts == nil
end

local bad = {}
if #binds ~= 24 then
    bad[#bad + 1] = "count=" .. #binds
end
for i = 1, 12 do
    if not bind_ok(binds[2 * i - 1], "SUPER + " .. want_keys[i], "focus", i, true) then
        bad[#bad + 1] = "focus" .. i
    end
    if not bind_ok(binds[2 * i], "SUPER + SHIFT + " .. want_keys[i], "move", i, false) then
        bad[#bad + 1] = "move" .. i
    end
end
check(#bad == 0, name .. ": 24 binds, absolute ws 1-12 in key order"
    .. (#bad == 0 and "" or (" (broken: " .. table.concat(bad, " ") .. ")")))

if setup_mode == "valid" then
    check(#setups == 1, name .. ": smw.setup called once")
    local s = setups[1] or {}
    local priority_ok = type(s.monitor_priority) == "table"
        and #s.monitor_priority == 2
        and s.monitor_priority[1] == "HDMI-A-2"
        and s.monitor_priority[2] == "DP-1"
    local max_ok = type(s.max_workspaces) == "table"
        and s.max_workspaces["HDMI-A-2"] == 6
        and s.max_workspaces["DP-1"] == 6
    check(priority_ok and max_ok,
        name .. ": setup gets monitor_priority {HDMI-A-2, DP-1}, max_workspaces {6, 6}")
elseif setup_mode == "empty" then
    check(#setups == 1, name .. ": smw.setup called once")
    local s = setups[1] or {}
    check(s.monitor_priority == nil and s.max_workspaces == nil,
        name .. ": setup stays empty without monitor ranges")
else
    check(#setups == 0, name .. ": no plugin setup without the plugin")
end

os.exit(failures == 0 and 0 or 1)
LUA
)"
    rc=$?
    before_pass=$PASS
    before_fail=$FAIL
    while IFS= read -r line; do
        case "$line" in
            PASS*) PASS=$((PASS + 1)); printf '%s\n' "$line" ;;
            FAIL*) FAIL=$((FAIL + 1)); printf '%s\n' "$line" ;;
        esac
    done <<<"$out"
    # A non-zero exit without a single check line means the harness broke.
    if ((rc != 0)) && ((PASS == before_pass)) && ((FAIL == before_fail)); then
        fail "$name: harness error: $out"
    fi
}

run_case "two monitors, native" "$TWO_MON" 0 none
run_case "empty monitors, native" "" 0 none
run_case "malformed monitors, native" "$MALFORMED" 0 none
run_case "two monitors, plugin" "$TWO_MON" 1 valid
# "empty" here is the setup table (malformed ranges), not the monitor list.
run_case "malformed monitors, plugin" "$MALFORMED" 1 empty

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
