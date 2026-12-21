#!/usr/bin/env bash
# Control Center behavior: the real rofi build path. tests/control-center.sh
# overrides pick_icon/rofi_pick/message, so nothing there exercises the code
# that assembles rofi's arguments. This test keeps those functions real and
# stubs only the rofi binary, which records every invocation (args + stdin).
# It guards the December 2026 regression class: a page stopped opening while
# the suite stayed green.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CC="$ROOT/modules/control-center/.local/bin/dotfiles-control-center"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

HOME="$work/home"
# A copy of the module's real rasi: the theme path must be readable, but the
# script under test has write paths into $CONFIG_HOME, which must not touch
# the repo tree.
XDG_CONFIG_HOME="$work/xdg"
XDG_CACHE_HOME="$work/cache"
XDG_STATE_HOME="$work/state"
mkdir -p "$HOME" "$XDG_CACHE_HOME" "$XDG_STATE_HOME" "$work/bin" \
    "$work/xdg/rofi" "$work/sysfs-net" "$work/sysfs-bt"
cp "$ROOT/modules/control-center/.config/rofi/control-center.rasi" \
    "$XDG_CONFIG_HOME/rofi/control-center.rasi"
export HOME XDG_CONFIG_HOME XDG_CACHE_HOME XDG_STATE_HOME
# Hardware probes read sysfs; empty roots hide the radio rows deterministically.
WIFI_SYSFS="$work/sysfs-net"
BLUETOOTH_SYSFS="$work/sysfs-bt"
export WIFI_SYSFS BLUETOOTH_SYSFS

# The rofi stub: logs "args" per call and the stdin rows per call (rofi.log,
# rofi.log.<n>). Cancel mode (no ROFI_STUB_INDEX/TEXT) exits 1 like Esc.
# ROFI_STUB_INDEX answers index menus (-format i); ROFI_STUB_ONCE answers only
# the first such call; ROFI_STUB_TEXT answers dmenu rows.
ROFI_STUB_LOG="$work/rofi.log"
ROFI_STUB_N="$work/rofi.n"
export ROFI_STUB_LOG ROFI_STUB_N
cat >"$work/bin/rofi" <<'ROFI'
#!/bin/sh
n=$(( $(cat "$ROFI_STUB_N" 2>/dev/null || echo 0) + 1 ))
printf '%s\n' "$n" >"$ROFI_STUB_N"
printf '%s\n' "$*" >>"$ROFI_STUB_LOG"
# Drain piped rows, but never the terminal: message() calls rofi -e without a
# stdin redirect, so an interactive session would block here forever.
[ -t 0 ] || cat >>"$ROFI_STUB_LOG.$n"
case " $* " in
    *" -v "*) printf 'Version: 1.7.5\n'; exit 0 ;;
esac
case " $* " in
    *" -format i "*)
        if [ -n "${ROFI_STUB_ONCE:-}" ] && [ "$n" -gt 1 ]; then
            exit 1
        fi
        [ -n "${ROFI_STUB_INDEX:-}" ] || exit 1
        printf '%s\n' "$ROFI_STUB_INDEX"
        ;;
    *" -e "*)
        exit 0
        ;;
    *)
        [ -n "${ROFI_STUB_TEXT:-}" ] || exit 1
        printf '%s\n' "$ROFI_STUB_TEXT"
        ;;
esac
ROFI
printf '#!/bin/sh\nprintf "ethernet\\nloopback\\n"\n' >"$work/bin/nmcli"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/notify"\n' "$work" >"$work/bin/notify-send"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/notify"\n' "$work" >"$work/bin/dunstify"
# The Update row must never reach the host's dotfiles-update-check.sh: a cold
# cache there spawns a background GitHub check, and notify() prefers the host's
# dunstify — a live notification during the test run. Answer from a stubbed
# warm cache; the background refresh path is covered in tests/control-center.sh.
# shellcheck disable=SC2016 # the stub expands $* and $1 at its own runtime
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/update-check.calls"\n[ "$1" = --cached ] && echo "up to date"\n' "$work" >"$work/bin/dotfiles-update-check.sh"
printf '#!/bin/sh\nprintf "called\\n" >>"%s/powermenu.calls"\n' "$work" >"$work/bin/powermenu.sh"
chmod +x "$work/bin/"*
PATH="$work/bin:$PATH"
export PATH

# shellcheck source=/dev/null
source "$CC"

reset_rofi_log() {
    rm -f "$ROFI_STUB_LOG" "$ROFI_STUB_N"
    rm -f "$ROFI_STUB_LOG".[0-9]* 2>/dev/null || true
}

# Every page must reach rofi through the real menu builders and return 0 on
# cancel (Esc). A page that dies before the menu (the December regression) or
# builds no menu at all fails here.
for page in docs_page menu_page features_page style_page configuration_page \
    configs_page install_page uninstall_page update_page; do
    reset_rofi_log
    (
        unset ROFI_STUB_INDEX ROFI_STUB_TEXT ROFI_STUB_ONCE
        "$page"
    ) >"$work/page.out" 2>&1
    rc=$?
    log="$(cat "$ROFI_STUB_LOG" 2>/dev/null)"
    if ((rc == 0)) && [[ -n $log ]] && grep -q -- '-markup-rows' <<<"$log"; then
        pass "$page opens a menu through the real rofi path"
    else
        fail "$page never reached rofi (rc=$rc, log=${log:-empty})"
        sed 's/^/    /' "$work/page.out" 2>/dev/null | head -5
    fi
done

# Each app config section (task 173; the Configs tab since task 182) must
# also reach rofi through the real menu builders and return 0 on cancel, like
# the top-level pages.
for app in Hyprland Waybar Rofi Kitty Dunst Fish Matugen; do
    reset_rofi_log
    (
        unset ROFI_STUB_INDEX ROFI_STUB_TEXT ROFI_STUB_ONCE
        app_config_page "$app"
    ) >"$work/page.out" 2>&1
    rc=$?
    log="$(cat "$ROFI_STUB_LOG" 2>/dev/null)"
    if ((rc == 0)) && [[ -n $log ]] && grep -q -- '-markup-rows' <<<"$log"; then
        pass "the $app config section opens a menu through the real rofi path"
    else
        fail "the $app config section never reached rofi (rc=$rc, log=${log:-empty})"
        sed 's/^/    /' "$work/page.out" 2>/dev/null | head -5
    fi
done

# Property-level check for the rofi stack (gamescope captures no layer-shell
# frames): the section rows must carry the file names, the reload row and the
# icon markup.
reset_rofi_log
(
    unset ROFI_STUB_INDEX ROFI_STUB_TEXT ROFI_STUB_ONCE
    app_config_page Hyprland
) >/dev/null 2>&1
section_rows="$(cat "$ROFI_STUB_LOG.1" 2>/dev/null)"
if grep -q 'hyprland.lua' <<<"$section_rows" &&
    grep -q 'Reload Hyprland' <<<"$section_rows" &&
    grep -q 'JetBrainsMono Nerd Font' <<<"$section_rows"; then
    pass "the Hyprland section rows carry file names and icon markup"
else
    fail "Hyprland section rows: ${section_rows:-none}"
fi

# The Update row must consume the stubbed check, never the host's: a stub
# regression would silently re-open the live GitHub check and dunstify popup.
if grep -qx -- '--cached' "$work/update-check.calls" 2>/dev/null; then
    pass "the Update row answers from the stubbed check"
else
    fail "the Update row did not use the stubbed check: $(cat "$work/update-check.calls" 2>/dev/null)"
fi

# The theme is applied when the rasi is readable (XDG_CONFIG_HOME holds a copy
# of the module's real control-center.rasi in this test).
log="$(cat "$ROFI_STUB_LOG" 2>/dev/null)"
if grep -q -- '-theme ' <<<"$log"; then
    pass "menus pass the control-center theme to rofi"
else
    fail "rofi got no -theme despite a readable rasi"
fi

# power_page execs powermenu.sh.
(
    power_page
) >"$work/page.out" 2>&1
if [[ -e $work/powermenu.calls ]]; then
    pass "power_page execs powermenu.sh"
else
    fail "power_page did not exec powermenu.sh"
fi

# pick_icon parses the real rofi index output and maps it to the row labels.
reset_rofi_log
out="$(
    export ROFI_STUB_INDEX=1
    pick_icon "T" $'a|Alpha' $'b|Beta' $'c|Gamma'
)"
if [[ $out == Beta ]]; then
    pass "pick_icon maps the rofi index to the label"
else
    fail "pick_icon returned '$out' for index 1"
fi
if grep -q "JetBrainsMono Nerd Font" "$ROFI_STUB_LOG.1" 2>/dev/null; then
    pass "pick_icon feeds icon-markup rows to rofi"
else
    fail "pick_icon sent no icon markup rows"
fi
for bad in 5 abc; do
    reset_rofi_log
    out="$(
        export ROFI_STUB_INDEX="$bad"
        pick_icon "T" $'a|Alpha' $'b|Beta'
    )"
    rc=$?
    if ((rc != 0)) && [[ -z $out ]]; then
        pass "pick_icon refuses index $bad"
    else
        fail "pick_icon accepted bad index '$bad' (rc=$rc, out=$out)"
    fi
done

# ask_confirm goes through the real rofi_pick dmenu path.
reset_rofi_log
(
    export ROFI_STUB_TEXT=Yes
    ask_confirm "q"
)
rc=$?
log="$(cat "$ROFI_STUB_LOG" 2>/dev/null)"
if ((rc == 0)) && grep -q -- '-dmenu' <<<"$log"; then
    pass "ask_confirm accepts Yes through rofi_pick"
else
    fail "ask_confirm Yes failed (rc=$rc)"
fi
reset_rofi_log
(
    export ROFI_STUB_TEXT=No
    ask_confirm "q"
)
rc=$?
if ((rc != 0)); then
    pass "ask_confirm refuses No"
else
    fail "ask_confirm accepted No"
fi

# message shows text through rofi -e (error/message mode).
reset_rofi_log
(
    message "hello world"
)
log="$(cat "$ROFI_STUB_LOG" 2>/dev/null)"
if grep -q -- '-e hello world' <<<"$log"; then
    pass "message passes the text to rofi -e"
else
    fail "message did not use rofi -e: ${log:-empty}"
fi

# A multi-line message must not go through -e: rofi sizes an error dialog to
# its text and never scrolls, so a 40-row list runs off the screen. Those go
# through dmenu, which caps the list and scrolls.
reset_rofi_log
(
    message $'first line\nsecond line'
)
log="$(cat "$ROFI_STUB_LOG" 2>/dev/null)"
rows="$(cat "$ROFI_STUB_LOG.1" 2>/dev/null)"
if [[ -n $log ]] && [[ $log != *" -e "* ]] && grep -q -- '-dmenu' <<<"$log" &&
    [[ $rows == $'first line\nsecond line' ]]; then
    pass "message feeds multi-line output to dmenu"
else
    fail "multi-line message did not reach dmenu (log=${log:-empty}, rows=${rows:-none})"
fi

# The main menu routes an index into the page functions: selecting Features
# must open the Features menu, and Configuration its own (the December 2026
# failure). Features sits directly after Menu, so Configuration shifted to 4.
reset_rofi_log
(
    export ROFI_STUB_ONCE=1 ROFI_STUB_INDEX=2
    main_menu
) >"$work/page.out" 2>&1
rc=$?
log="$(cat "$ROFI_STUB_LOG" 2>/dev/null)"
if ((rc == 0)) && grep -q 'placeholder: "Features"' <<<"$log"; then
    pass "main menu index 2 opens the Features page"
else
    fail "main menu did not open Features (rc=$rc)"
    sed 's/^/    /' "$work/page.out" 2>/dev/null | head -5
fi

reset_rofi_log
(
    export ROFI_STUB_ONCE=1 ROFI_STUB_INDEX=4
    main_menu
) >"$work/page.out" 2>&1
rc=$?
log="$(cat "$ROFI_STUB_LOG" 2>/dev/null)"
config_rows="$(cat "$ROFI_STUB_LOG.2" 2>/dev/null)"
if ((rc == 0)) && grep -q 'placeholder: "Configuration"' <<<"$log" &&
    grep -q 'Sound' <<<"$config_rows"; then
    pass "main menu index 4 opens the Configuration page"
else
    fail "main menu did not open Configuration (rc=$rc)"
    sed 's/^/    /' "$work/page.out" 2>/dev/null | head -5
fi

# The Configs tab sits right after Configuration (task 182): index 5 opens
# it and its rows carry the app sections.
reset_rofi_log
(
    export ROFI_STUB_ONCE=1 ROFI_STUB_INDEX=5
    main_menu
) >"$work/page.out" 2>&1
rc=$?
log="$(cat "$ROFI_STUB_LOG" 2>/dev/null)"
configs_rows="$(cat "$ROFI_STUB_LOG.2" 2>/dev/null)"
if ((rc == 0)) && grep -q 'placeholder: "Configs"' <<<"$log" &&
    grep -q 'Hyprland' <<<"$configs_rows" &&
    grep -q 'Waybar' <<<"$configs_rows"; then
    pass "main menu index 5 opens the Configs page"
else
    fail "main menu did not open Configs (rc=$rc)"
    sed 's/^/    /' "$work/page.out" 2>/dev/null | head -5
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
