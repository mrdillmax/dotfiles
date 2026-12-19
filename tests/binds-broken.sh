#!/usr/bin/env bash
# binds-cheatsheet --broken against rendered desktop and laptop configs: the
# desktop render (no lid module) must carry no dead references, the laptop
# render (lid module present) keeps the lid-switch binds and resolves them.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHEATSHEET="$ROOT/modules/binds-cheatsheet/.local/bin/binds-cheatsheet.sh"
HYPR="$ROOT/modules/hypr/.config/hypr/hyprland.lua"
BINDS="$ROOT/modules/hypr/.config/hypr/binds.lua"
LID_LUA="$ROOT/modules/lid/.config/hypr/lid.lua"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

# --- the lid-switch binds live in the lid module snippet ---------------------
if grep -q 'lid-handler' "$HYPR"; then
    fail "hyprland.lua still references lid-handler.sh (desktop dead reference)"
else
    pass "hyprland.lua has no lid-handler reference"
fi

if grep -q 'pcall(dofile, HOME .. "/.config/hypr/lid.lua")' "$HYPR"; then
    pass "hyprland.lua loads the lid module snippet"
else
    fail "hyprland.lua does not dofile lid.lua"
fi

if [[ -r $LID_LUA ]]; then
    pass "the lid module ships lid.lua"
    for want in 'switch:on:Lid Switch' 'switch:off:Lid Switch' 'lid-handler.sh closed' 'lid-handler.sh open'; do
        if grep -qF "$want" "$LID_LUA"; then
            pass "lid.lua registers: $want"
        else
            fail "lid.lua is missing: $want"
        fi
    done
else
    fail "the lid module does not ship lid.lua"
fi

# --- rendered desktop config --------------------------------------------------
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

home="$work/desktop"
mkdir -p "$home/.config/hypr" "$home/.local/bin" "$work/bin"
cp "$HYPR" "$home/.config/hypr/hyprland.lua"
cp "$BINDS" "$home/.config/hypr/binds.lua"

# Stub every command the desktop binds reference; a bind pointing at a command
# missing from this list is exactly the dead reference this test must catch.
# lid-handler.sh is deliberately NOT stubbed here: on a desktop render it must
# stay missing so a re-added lid bind fails the test. Binds resolve
# theme-menu.sh and friends through PATH, powermenu.sh and dunst-history.sh
# through $HOME/.local/bin (hyprland.lua local vars).
stub() {
    printf '#!/usr/bin/env bash\nexit 0\n' >"$1"
    chmod +x "$1"
}

stub_home_bins() {
    local cmd
    for cmd in powermenu.sh dunst-history.sh; do
        stub "$1/.local/bin/$cmd"
    done
}

# Explicit PATH, never the host's: this machine's ~/.local/bin provides the
# real lid-handler.sh, which would mask a re-added dead bind. /usr/bin:/bin
# keeps bash and the cheatsheet's sed/tr available; the stubs are never run,
# the cheatsheet only checks `command -v`.
sys_path="/usr/bin:/bin"

for cmd in kitty dolphin rofi qalculate-gtk hyprpicker grimblast hyprctl \
           theme-menu.sh binds-cheatsheet.sh gamemode.sh idle-tune.sh \
           monitor-profiles.sh autostart.sh lock-screen.sh clipboard-menu.sh \
           secondary-clipboard.sh; do
    stub "$work/bin/$cmd"
done
stub_home_bins "$home"

out="$(HOME="$home" PATH="$work/bin:$sys_path" "$CHEATSHEET" --broken 2>&1)"
status=$?
if ((status == 0)); then
    pass "desktop render: --broken exits 0"
else
    fail "desktop render: --broken exited $status: $out"
fi
if [[ $out == *lid-handler* ]]; then
    fail "desktop render still lists lid-handler.sh as broken"
else
    pass "desktop render lists no lid-handler bind"
fi

# --- rendered laptop config ---------------------------------------------------
lhome="$work/laptop"
mkdir -p "$lhome/.config/hypr" "$lhome/.local/bin" "$work/laptopbin"
cp "$HYPR" "$lhome/.config/hypr/hyprland.lua"
cp "$BINDS" "$lhome/.config/hypr/binds.lua"
stub_home_bins "$lhome"
if [[ -r $LID_LUA ]]; then
    cp "$LID_LUA" "$lhome/.config/hypr/lid.lua"
else
    fail "cannot render the laptop config: lid.lua missing"
fi

# The laptop provides lid-handler.sh, so the bind resolves there.
stub "$work/laptopbin/lid-handler.sh"

out="$(HOME="$lhome" PATH="$work/bin:$work/laptopbin:$sys_path" "$CHEATSHEET" --broken 2>&1)"
status=$?
if ((status == 0)); then
    pass "laptop render: --broken exits 0"
else
    fail "laptop render: --broken exited $status: $out"
fi

out="$(HOME="$lhome" PATH="$work/bin:$work/laptopbin:$sys_path" "$CHEATSHEET" --plain 2>&1)"
if [[ $out == *"switch:on:Lid Switch"* && $out == *"lid-handler.sh closed"* ]]; then
    pass "laptop cheatsheet shows the lid-switch binds"
else
    fail "laptop cheatsheet hides the lid-switch binds"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
