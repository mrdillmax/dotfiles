#!/usr/bin/env bash
# The split-monitor-workspaces plugin variant must actually load: with the
# plugin symlinked into a temp HOME, the repo hyprland.lua run through the
# real Hyprland --verify-config must print the plugin's init line. Guards
# the require-based detection — the os.execute-based one was always false
# under Hyprland's Lua 5.5 (task 070). Skips where Hyprland is not installed.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

if ! command -v Hyprland >/dev/null 2>&1; then
    pass "Hyprland is not installed; plugin detection check skipped"
    printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
    exit 0
fi

work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT

mkdir -p "$work/home/.config/hypr/plugins"
# The install-time plugin symlink: the module's plugin directory under
# ~/.config/hypr/plugins/split-monitor-workspaces.
ln -s "$ROOT/modules/split-monitor-workspaces/plugin" \
    "$work/home/.config/hypr/plugins/split-monitor-workspaces"

# A two-monitor monitors.lua in the format lib/monitors.sh renders (the
# renderer itself is covered by tests/monitors.sh). colors.lua is absent on
# purpose: hyprland.lua has a pcall fallback for it.
cat >"$work/home/.config/hypr/monitors.lua" <<'EOF'
local M = {}
M[#M + 1] = { name = "HDMI-A-2", mode = "preferred", position = "auto", scale = "1", ws_first = 1, ws_count = 6 }
M[#M + 1] = { name = "DP-1", mode = "preferred", position = "auto", scale = "1", ws_first = 7, ws_count = 6 }
M.app_workspaces = { vesktop = 8, obsidian = 9 }
for _, m in ipairs(M) do
    hl.monitor({ output = m.name, mode = m.mode, position = m.position, scale = m.scale })
end
for _, m in ipairs(M) do
    for i = 0, m.ws_count - 1 do
        hl.workspace_rule({ workspace = tostring(m.ws_first + i), monitor = m.name, persistent = true })
    end
end
return M
EOF

cp "$ROOT/modules/hypr/home/.config/hypr/hyprland.lua" "$work/home/.config/hypr/hyprland.lua"

# Strip Hyprland's ANSI colors so the greps stay readable.
run_verify() {
    (cd "$work" && HOME="$work/home" XDG_CONFIG_HOME="$work/home/.config" \
        Hyprland --verify-config 2>&1 |
        sed -r 's/\x1b\[[0-9;]*m//g')
}

# --- plugin installed: the plugin must load -------------------------------
out="$(run_verify)"
if grep -qF 'config ok' <<<"$out"; then
    pass "hyprland.lua passes config verification with the plugin installed"
else
    fail "hyprland.lua failed verification with the plugin installed: $(tail -2 <<<"$out")"
fi

if grep -qF '[split-monitor-workspaces] Initializing' <<<"$out"; then
    pass "the plugin loads: require-based detection found it"
else
    fail "the plugin did not load: no '[split-monitor-workspaces] Initializing' in the --verify-config output"
fi

# --- plugin absent: the native variant must stay valid --------------------
rm "$work/home/.config/hypr/plugins/split-monitor-workspaces"
out="$(run_verify)"
if grep -qF 'config ok' <<<"$out"; then
    pass "hyprland.lua passes config verification without the plugin"
else
    fail "hyprland.lua failed verification without the plugin: $(tail -2 <<<"$out")"
fi

if grep -qF '[split-monitor-workspaces] Initializing' <<<"$out"; then
    fail "the plugin loaded even though its symlink is gone"
else
    pass "the plugin does not load without the symlink"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
