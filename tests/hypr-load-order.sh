#!/usr/bin/env bash
# Section load order in hyprland.lua: the input defaults from
# input-config.lua apply before the per-host input.lua override (the mouse
# tuner writes it, so it must win), and the autostart section registers the
# hyprland.start hook. Runs the repo config under the `lua` interpreter with
# a stubbed hl and a synthetic host override; no live session involved.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HYPR_DIR="$ROOT/modules/hypr/.config/hypr"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

if ! command -v lua >/dev/null 2>&1; then
    pass "lua is not installed; section load order check skipped"
    printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
    exit 0
fi

work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT

# Stage the repo section files into a private HOME. The optional module
# dofiles (control-center, osd, ...) are pcall-guarded in hyprland.lua, so
# their absence is the designed fallback path.
mkdir -p "$work/home/.config/hypr"
cp "$HYPR_DIR"/*.lua "$work/home/.config/hypr/"

# Synthetic per-host override in the shape mouse-tune.sh writes: an input
# block whose sensitivity value no default carries. The gesture parts of a
# real host file are covered by tests/lua-binds.sh.
cat >"$work/home/.config/hypr/input.lua" <<'EOF'
hl.config({
    input = {
        sensitivity = 0.0,
    },
})
EOF

rc=0
out="$(HOME="$work/home" XDG_CONFIG_HOME="$work/home/.config" \
    lua - <<'LUA' 2>&1
local lines = {}
hl = {
    on = function(event, fn)
        lines[#lines + 1] = "ON\t" .. tostring(event)
        -- Fire the hook the way Hyprland does at session start.
        if type(fn) == "function" then fn() end
    end,
    exec_cmd = function(cmd)
        lines[#lines + 1] = "EXEC\t" .. tostring(cmd)
    end,
    monitor = function() end,
    config = function(t)
        -- Only the input blocks carry the load-order contract.
        if t.input then
            lines[#lines + 1] = string.format(
                "INPUT\tkb_layout=%s\tfollow_mouse=%s\tsensitivity=%s",
                tostring(t.input.kb_layout),
                tostring(t.input.follow_mouse),
                tostring(t.input.sensitivity))
        end
    end,
    curve = function() end,
    animation = function() end,
    bind = function() end,
    get_config = function() return 1 end,
    window_rule = function() return {} end,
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
local ok, err = pcall(dofile, os.getenv("HOME") .. "/.config/hypr/hyprland.lua")
if not ok then
    io.stderr:write(tostring(err) .. "\n")
    os.exit(2)
end
for _, line in ipairs(lines) do
    print(line)
end
LUA
)" || rc=$?

if ((rc != 0)); then
    fail "hyprland.lua does not execute under the lua harness: $out"
else
    # --- the autostart section registers and fires its hook ------------------
    starts="$(grep -cxF $'ON\thyprland.start' <<<"$out")"
    if [[ $starts == 1 ]]; then
        pass "autostart.lua registers the hyprland.start hook once"
    else
        fail "hyprland.start hook registered $starts times: $(tr '\n' '|' <<<"$out")"
    fi
    if grep -qxF $'EXEC\tcommand -v autostart.sh >/dev/null && autostart.sh run' <<<"$out"; then
        pass "the hook runs autostart.sh at session start"
    else
        fail "the hook did not run autostart.sh: $(tr '\n' '|' <<<"$out")"
    fi

    # --- input defaults apply before the host override ------------------------
    inputs=()
    while IFS= read -r line; do
        inputs+=("$line")
    done < <(grep '^INPUT' <<<"$out")
    want_defaults=$'INPUT\tkb_layout=us,ua\tfollow_mouse=1\tsensitivity=-0.3'
    want_host=$'INPUT\tkb_layout=nil\tfollow_mouse=nil\tsensitivity=0.0'
    if ((${#inputs[@]} == 2)) &&
        [[ ${inputs[0]} == "$want_defaults" && ${inputs[1]} == "$want_host" ]]; then
        pass "input defaults apply before the host override"
    else
        fail "input load order broken (${#inputs[@]} blocks): ${inputs[*]:-none}"
    fi
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
