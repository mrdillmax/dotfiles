#!/usr/bin/env bash
# Optional modules install like every other module; the OPTIONAL=1 marker
# documents the features the control center can toggle.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

if grep -qx 'OPTIONAL=1' "$ROOT/modules/ram-cache/module.conf"; then
    pass "ram-cache is marked optional in module.conf"
else
    fail "ram-cache/module.conf has no OPTIONAL=1"
fi
if grep -qx 'OPTIONAL=1' "$ROOT/modules/workspaces-split/module.conf"; then
    pass "workspaces-split is optional"
else
    fail "workspaces-split should be optional"
fi
if grep -qx 'OPTIONAL=1' "$ROOT/modules/split-monitor-workspaces/module.conf"; then
    pass "split-monitor-workspaces is optional"
else
    fail "split-monitor-workspaces should be optional"
fi

if grep -Eq '\| .*ram-cache.* \| .*\(optional\)' "$ROOT/docs/modules.md" &&
    grep -Eq '\| .*workspaces-split.* \| .*\(optional\)' "$ROOT/docs/modules.md" &&
    grep -Eq '\| .*split-monitor-workspaces.* \| .*\(optional\)' "$ROOT/docs/modules.md"; then
    pass "the generated module table marks the optional modules"
else
    fail "docs/modules.md does not mark optional modules"
fi

if "$ROOT/scripts/modules-doc.sh" --check >/dev/null 2>&1; then
    pass "docs/modules.md is current"
else
    fail "docs/modules.md is stale"
fi

plugin="$ROOT/modules/split-monitor-workspaces/plugin"
plugin_lua_ok=1
for lua in "$plugin/init.lua" "$plugin"/lua/*.lua; do
    luac -p "$lua" 2>/dev/null || plugin_lua_ok=0
done
if (( plugin_lua_ok )); then
    pass "the split-monitor-workspaces plugin Lua compiles"
else
    fail "the split-monitor-workspaces plugin has a Lua file that does not compile"
fi

osd="$ROOT/modules/osd"
if [[ -r $osd/module.conf ]] && grep -qx 'OPTIONAL=1' "$osd/module.conf"; then
    pass "osd is optional"
else
    fail "osd module missing or required"
fi
if luac -p "$osd/home/.config/hypr/osd.lua" 2>/dev/null; then
    pass "osd.lua compiles"
else
    fail "osd.lua does not compile"
fi
# The binds osd registers are asserted at runtime by lua-binds.sh.
unit="$osd/home/.config/systemd/user/swayosd-server.service"
if grep -q 'ExecStart=/usr/bin/swayosd-server' "$unit" &&
    grep -q 'After=graphical-session.target' "$unit" &&
    grep -q 'WantedBy=graphical-session.target' "$unit" &&
    grep -q 'StartLimitIntervalSec=0' "$unit"; then
    pass "the swayosd unit waits for the graphical session and keeps retrying"
else
    fail "swayosd unit is not ordered after the session"
fi
for package in swayosd brightnessctl; do
    if awk -F'\t' -v name="$package" '$1 == name {found=1} END{exit !found}' \
        "$ROOT/packages/catalog.tsv"; then
        pass "$package is in the catalog"
    else
        fail "$package has no catalog row"
    fi
done

nightlight="$ROOT/modules/nightlight"
if [[ -x $nightlight/home/.local/bin/nightlight.sh ]] &&
    grep -qx 'OPTIONAL=1' "$nightlight/module.conf"; then
    pass "nightlight helper and optional marker are present"
else
    fail "nightlight module is incomplete"
fi
if luac -p "$nightlight/home/.config/hypr/nightlight.lua" 2>/dev/null; then
    pass "nightlight.lua compiles"
else
    fail "nightlight.lua does not compile"
fi
if awk -F'\t' '$1 == "hyprsunset" {found=1} END{exit !found}' "$ROOT/packages/catalog.tsv"; then
    pass "hyprsunset is in the catalog"
else
    fail "hyprsunset has no catalog row"
fi

udisks="$ROOT/modules/udisks"
if [[ -r $udisks/module.conf ]] && ! grep -qx 'OPTIONAL=1' "$udisks/module.conf"; then
    pass "udisks is installed by default"
else
    fail "udisks is still optional or missing"
fi
unit="$udisks/home/.config/systemd/user/udiskie.service"
if grep -q 'ExecStart=/usr/bin/udiskie --automount --notify --tray' "$unit"; then
    pass "udiskie unit automounts and shows the tray icon"
else
    fail "udiskie unit is missing its flags"
fi
if awk -F'\t' '$1 == "udiskie" && $4 == "yes" {found=1} END{exit !found}' "$ROOT/packages/catalog.tsv"; then
    pass "udiskie is a default catalog row"
else
    fail "udiskie is not a default catalog row"
fi

recorder="$ROOT/modules/recorder"
if [[ -x $recorder/home/.local/bin/record.sh ]] &&
    grep -qx 'OPTIONAL=1' "$recorder/module.conf"; then
    pass "recorder helper and optional marker are present"
else
    fail "recorder module is incomplete"
fi
if luac -p "$recorder/home/.config/hypr/recorder.lua" 2>/dev/null; then
    pass "recorder.lua compiles"
else
    fail "recorder.lua does not compile"
fi
# lua-binds.sh asserts the SUPER+ALT+R bind at runtime.
if awk -F'\t' '$1 == "wf-recorder" && $4 == "no" {found=1} END{exit !found}' "$ROOT/packages/catalog.tsv"; then
    pass "wf-recorder is an opt-in catalog row"
else
    fail "wf-recorder has no opt-in catalog row"
fi

emoji="$ROOT/modules/emoji"
if [[ -r $emoji/module.conf ]] && grep -qx 'OPTIONAL=1' "$emoji/module.conf"; then
    pass "emoji is optional"
else
    fail "emoji module missing or required"
fi
if luac -p "$emoji/home/.config/hypr/emoji.lua" 2>/dev/null; then
    pass "emoji.lua compiles"
else
    fail "emoji.lua does not compile"
fi
# lua-binds.sh asserts the picker bind and its rofimoji command at runtime.
if awk -F'\t' '$1 == "rofimoji" && $4 == "no" {found=1} END{exit !found}' "$ROOT/packages/catalog.tsv"; then
    pass "rofimoji is an opt-in catalog row"
else
    fail "rofimoji has no opt-in catalog row"
fi

hyprtools="$ROOT/modules/hyprtools"
if [[ -r $hyprtools/module.conf ]] && grep -qx 'OPTIONAL=1' "$hyprtools/module.conf"; then
    pass "hyprtools is optional"
else
    fail "hyprtools module missing or required"
fi
for package in hyprshutdown hyprsysteminfo; do
    if awk -F'\t' -v name="$package" '$1 == name && $4 == "no" {found=1} END{exit !found}' \
        "$ROOT/packages/catalog.tsv"; then
        pass "$package is an opt-in catalog row"
    else
        fail "$package has no opt-in catalog row"
    fi
done

hyprfloat="$ROOT/modules/hypr-float"
if [[ -x $hyprfloat/home/.local/bin/hypr-float.sh ]] &&
    grep -qx 'OPTIONAL=1' "$hyprfloat/module.conf" &&
    grep -qx 'REQUIRES=(hypr)' "$hyprfloat/module.conf"; then
    pass "hypr-float helper and optional marker are present"
else
    fail "hypr-float module is incomplete"
fi
if luac -p "$hyprfloat/home/.config/hypr/hypr-float.lua" 2>/dev/null; then
    pass "hypr-float.lua compiles"
else
    fail "hypr-float.lua does not compile"
fi
if [[ -x $hyprfloat/home/.local/bin/hypr-float-titlebar.py ]]; then
    pass "hypr-float titlebar helper is present and executable"
else
    fail "hypr-float titlebar helper is missing or not executable"
fi
if [[ -x $hyprfloat/home/.local/bin/hypr-float-window.sh ]] &&
    [[ -r $hyprfloat/home/.config/waybar/float.jsonc ]]; then
    pass "hypr-float taskbar helper and config are present"
else
    fail "hypr-float taskbar helper or config is missing"
fi
if command -v python3 >/dev/null 2>&1; then
    if python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read())' \
        "$hyprfloat/home/.local/bin/hypr-float-titlebar.py" 2>/dev/null; then
        pass "hypr-float-titlebar.py parses"
    else
        fail "hypr-float-titlebar.py does not parse"
    fi
else
    pass "python3 is not installed; titlebar parse check skipped"
fi
for package in python-gobject gtk-layer-shell; do
    if awk -F'\t' -v name="$package" '$1 == name && $4 == "no" {found=1} END{exit !found}' \
        "$ROOT/packages/catalog.tsv"; then
        pass "$package is an opt-in catalog row"
    else
        fail "$package has no opt-in catalog row"
    fi
done
# lua-binds.sh asserts the hypr-float-all rule; hypr-float.sh asserts
# hyprland.lua loads the file before the window rules.
if grep -Eq '\| .*hypr-float.* \| .*\(optional\)' "$ROOT/docs/modules.md"; then
    pass "docs/modules.md marks hypr-float optional"
else
    fail "docs/modules.md does not mark hypr-float optional"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
