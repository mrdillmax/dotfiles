#!/usr/bin/env bash
# Cursor zoom in binds.lua: SUPER+SHIFT+Z toggles 1 <-> 1.5, the mouse wheel
# steps by 0.5, and every change stays inside MIN_ZOOM..MAX_ZOOM. The test
# loads the section file and calls it with a stub ctx, the way hyprland.lua's
# load_section does.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

if ! command -v lua >/dev/null 2>&1; then
    pass "lua is not installed; cursor zoom check skipped"
    printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
    exit 0
fi

out="$(lua - "$ROOT/modules/hypr/.config/hypr/binds.lua" <<'LUA'
local file = arg[1]

-- binds.lua registers every keybind, so the harness stubs the parts of the
-- Hyprland API the file touches; only the zoom binds carry the behavior
-- under test.
local binds = {}
local zoom_value = 1
hl = {
    get_config = function(name)
        if name ~= "cursor.zoom_factor" then
            error("unexpected option: " .. tostring(name))
        end
        return zoom_value
    end,
    config = function(t)
        zoom_value = t.cursor.zoom_factor
    end,
    bind = function(key, action)
        binds[#binds + 1] = { key = key, action = action }
    end,
    dsp = {
        exec_cmd = function(cmd) return cmd end,
        focus = function() end,
        layout = function() end,
        window = {
            close = function() end,
            float = function() end,
            fullscreen = function() end,
            resize = function() end,
            move = function() end,
            drag = function() end,
        },
        workspace = { toggle_special = function() end },
    },
}

-- The context table hyprland.lua passes: the modifier and the command
-- variables. The fixture home path is synthetic.
local ctx = {
    mainMod     = "SUPER",
    terminal    = "kitty",
    fileManager = "dolphin",
    dmenu       = "rofi -show drun",
    menu        = "rofi -show run",
    powermenu   = "/home/testuser/.local/bin/powermenu.sh",
    history     = "/home/testuser/.local/bin/dunst-history.sh",
    picker      = "hyprpicker -a",
    calc        = "qalculate-gtk",
    procsmng    = "kitty btop",
}

local section = assert(dofile(file))
local ok, err = pcall(section, ctx)
if not ok then
    io.stderr:write(tostring(err) .. "\n")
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

-- The zoom binds are three of the file's many binds; count them among all
-- registered so a duplicate or a missing key fails.
local zoom_keys = {
    ["SUPER + SHIFT + Z"] = true,
    ["SUPER + SHIFT + mouse_up"] = true,
    ["SUPER + SHIFT + mouse_down"] = true,
}
local zoom_count = 0
local keys = {}
for i, b in ipairs(binds) do
    keys[b.key] = i
    if zoom_keys[b.key] then
        zoom_count = zoom_count + 1
    end
end
check(zoom_count == 3, "three zoom binds registered")
check(keys["SUPER + SHIFT + Z"] ~= nil, "toggle is on SUPER + SHIFT + Z")
check(keys["SUPER + SHIFT + mouse_up"] ~= nil, "zoom in is on SUPER + SHIFT + scroll up")
check(keys["SUPER + SHIFT + mouse_down"] ~= nil, "zoom out is on SUPER + SHIFT + scroll down")

local toggle = binds[keys["SUPER + SHIFT + Z"]].action
local zoom_in = binds[keys["SUPER + SHIFT + mouse_up"]].action
local zoom_out = binds[keys["SUPER + SHIFT + mouse_down"]].action

local function near(a, b) return math.abs(a - b) < 0.001 end

check(near(zoom_value, 1), "starts at MIN_ZOOM")
toggle()
check(near(zoom_value, 1.5), "toggle turns zoom on at 1.5")
toggle()
check(near(zoom_value, 1), "toggle turns zoom off at 1")

zoom_in()
check(near(zoom_value, 1.5), "step in adds 0.5")
zoom_in()
check(near(zoom_value, 2), "step in accumulates")
zoom_out()
check(near(zoom_value, 1.5), "step out subtracts 0.5")
zoom_out()
zoom_out()
check(near(zoom_value, 1), "step out stops at MIN_ZOOM")

for _ = 1, 6 do zoom_in() end
check(near(zoom_value, 3), "step in stops at MAX_ZOOM")

-- Z from a stepped state is "zoom off", not a jump to the on-level.
toggle()
check(near(zoom_value, 1), "toggle from a stepped state returns to MIN_ZOOM")

os.exit(failures == 0 and 0 or 1)
LUA
)"
rc=$?

while IFS= read -r line; do
    case "$line" in
        PASS*) pass "${line#PASS }" ;;
        FAIL*) fail "${line#FAIL }" ;;
    esac
done <<<"$out"

# A non-zero exit without a single check line means the harness broke.
if ((rc != 0)) && ((PASS == 0)); then
    fail "zoom harness error: $out"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
