#!/usr/bin/env bash
# Mouse tuner behavior: reading live option values and managed-block saves.
# The regression this guards against: `hyprctl getoption` answers two lines
# ("int: N" then "set: ..."; Hyprland 0.57 src/ipc/s1/Commands.cpp), so the
# value is the FIRST line and the tuner must not read the "set:" metadata
# line. The save checks guard the other regression: save_state used to
# regenerate the whole hosts/<host>/input.lua, wiping hand-written gestures;
# it must now keep everything outside the managed block.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TUNE="$ROOT/modules/mouse-sensitivity/home/.local/bin/mouse-tune.sh"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

stub="$(mktemp -d)"
trap 'rm -rf "$stub"' EXIT

# hyprctl stub answering in the real two-line format for every option type.
cat >"$stub/hyprctl" <<'EOF'
#!/bin/sh
case "$1" in
    version) printf 'Hyprland 0.57.2\n' ;;
    getoption)
        case "$2" in
            input:follow_mouse)   printf 'int: 2\nset: false\n' ;;
            input:sensitivity)    printf 'float: -0.30\nset: true\n' ;;
            input:accel_profile)  printf 'str: flat\nset: true\n' ;;
            input:force_no_accel) printf 'bool: false\nset: true\n' ;;
            input:scroll_factor)  printf 'float: 1.00\nset: true\n' ;;
            input:touchpad:*)     printf 'bool: true\nset: true\n' ;;
            *) printf 'no such option\n' ;;
        esac
        ;;
    devices)
        if [ -n "${TUNE_STUB_DEVICES:-}" ]; then
            printf '{"mice": [{"name": "%s"}], "touch": []}\n' "$TUNE_STUB_DEVICES"
        else
            printf '{"mice": [], "touch": []}\n'
        fi
        ;;
esac
exit 0
EOF
chmod +x "$stub/hyprctl"

PATH="$stub:$PATH"
out="$("$TUNE" --show 2>"$stub/err")"
rc=$?

if ((rc != 0)); then
    fail "mouse-tune.sh --show exited $rc: $(tail -n1 "$stub/err")"
else
    pass "mouse-tune.sh --show runs against a stubbed session"
fi

if grep -qxF 'follow_mouse:    2' <<<"$out"; then
    pass "follow_mouse reads the value line, not the 'set:' line"
else
    fail "follow_mouse shows: $(grep 'follow_mouse:' <<<"$out")"
fi
if grep -qxF 'sensitivity:     -0.30' <<<"$out"; then
    pass "sensitivity keeps its float value"
else
    fail "sensitivity shows: $(grep 'sensitivity:' <<<"$out")"
fi
if grep -qxF 'accel_profile:   flat' <<<"$out"; then
    pass "accel_profile keeps its string value"
else
    fail "accel_profile shows: $(grep 'accel_profile:' <<<"$out")"
fi

# --- managed-block save -------------------------------------------------------

# save_state keeps hand-written content outside the managed block and rewrites
# only the block itself. The script is sourceable (its program-only main
# guard), so these checks call save_state directly against a stubbed session.

set --
# shellcheck source=/dev/null
source "$TUNE"
# Sourcing runs the tuner's `set -euo pipefail`; the checks below compare exit
# codes, so drop the fatal mode this test never asked for.
set +e

repo="$stub/repo"
mkdir -p "$repo/hosts/laptop" "$repo/modules" "$stub/home/.config/hypr"
HOME="$stub/home"
export DOTFILES_DIR="$repo"

# Tuner state, normally initialised by the program's main section. The sourced
# save_state and render_state read these globals; export follows the
# tests/services.sh pattern and tells shellcheck they are read outside.
export HOST=laptop SHOW_TOUCHPAD=1 SENS=-0.45 FM=2 ACCEL='' FNA=false SCROLL=1.00 \
    TP_NAT=true TP_TAP=true TP_DWT=true GSWIPE=true GFINGERS=3 GDISTANCE=300 \
    GCANCEL=0.5 GMINSPEED=5 GESTURES_DIRTY=0
# shellcheck disable=SC2034 # read by the sourced devices_with_settings
declare -A DEV_SENS=() DEV_ACCEL=() DEV_SCROLL=()

target="$repo/hosts/laptop/input.lua"

# Stubs for the tuner's prompts: TUNE_CHOICE feeds choose(); TUNE_QUEUE_FILE
# holds one answer per line for the looping menus (device_menu). The menus
# call choose() inside command substitutions, so the queue lives in a file:
# an in-memory queue would never drain because the pop dies with the
# subshell. A save never reaches choose() when the target carries well-formed
# markers, so an empty TUNE_CHOICE makes the stub fail and the check red
# instead of hanging.
TUNE_CHOICE=""
TUNE_QUEUE_FILE=""
# shellcheck disable=SC2329
choose() {
    if [[ -n $TUNE_QUEUE_FILE && -f $TUNE_QUEUE_FILE ]]; then
        local first
        first="$(sed -n '1p' "$TUNE_QUEUE_FILE")"
        [[ -n $first ]] || return 1
        sed -i '1d' "$TUNE_QUEUE_FILE"
        printf '%s\n' "$first"
        return 0
    fi
    [[ -n $TUNE_CHOICE ]] || return 1
    printf '%s\n' "$TUNE_CHOICE"
}
# shellcheck disable=SC2329
confirm() { return 0; }

# Answers for the looping menus (device_menu), one per line.
queue_answers() {
    TUNE_QUEUE_FILE="$stub/queue-file"
    printf '%s\n' "$@" >"$TUNE_QUEUE_FILE"
}

# Everything before the managed block, and the block itself. Marker matching
# mirrors replace_managed_block: the full line, no indentation.
outside_of() {
    awk -v b="$MANAGED_BEGIN" '$0 == b { exit } { print }' "$1"
}
block_of() {
    awk -v b="$MANAGED_BEGIN" -v e="$MANAGED_END" '
        $0 == b { inb = 1 }
        inb { print }
        $0 == e { inb = 0 }
    ' "$1"
}
# Lua validity rides along with the save checks. luac is an optional
# interpreter (tests/AGENTS.md): when it is missing, the compile step is
# skipped and the behaviour checks still pass.
lua_ok() {
    command -v luac >/dev/null 2>&1 || return 0
    luac -p "$1" 2>/dev/null
}

write_unmanaged() {
    printf '%s\n' '-- Hand-written gestures, no tuner block.' \
        'local terminal = "kitty"' '' \
        'hl.gesture({' '    fingers = 3,' '    direction = "horizontal",' \
        '    action = "workspace",' '})' >"$target"
}

# First save on a file without markers: keeping appends the block and keeps
# the hand-written content above it; the live copy gets the same merged file.
write_unmanaged
TUNE_CHOICE="Keep it and append the tuner block (default)"
( save_state ) >"$stub/keep-out" 2>&1
rc=$?
if ((rc == 0)) && grep -qxF 'local terminal = "kitty"' "$target" &&
    grep -qF -- "$MANAGED_BEGIN" "$target" &&
    grep -qF 'sensitivity = -0.45' "$target" &&
    lua_ok "$target" &&
    cmp -s -- "$target" "$stub/home/.config/hypr/input.lua"; then
    pass "unmanaged file: keep appends the block, preserves hand-written content and the live copy"
else
    fail "keep save: rc=$rc out=$(tail -n1 "$stub/keep-out" 2>/dev/null) file=$(cat "$target" 2>/dev/null)"
fi
term_line="$(grep -nxF 'local terminal = "kitty"' "$target" | cut -d: -f1)"
begin_line="$(grep -nF -- "$MANAGED_BEGIN" "$target" | cut -d: -f1 | head -1)"
if [[ $term_line =~ ^[0-9]+$ && $begin_line =~ ^[0-9]+$ ]] && ((term_line < begin_line)); then
    pass "keep save: hand-written content stays above the managed block"
else
    fail "keep save: layout terminal=$term_line begin=$begin_line"
fi

# Replacing is the explicit drop: the hand-written content is gone.
write_unmanaged
TUNE_CHOICE="Replace the whole file (hand-written content is lost)"
( save_state ) >"$stub/replace-out" 2>&1
rc=$?
if ((rc == 0)) && ! grep -qxF 'local terminal = "kitty"' "$target" &&
    grep -qF -- "$MANAGED_BEGIN" "$target" &&
    grep -qF 'sensitivity = -0.45' "$target" &&
    lua_ok "$target"; then
    pass "unmanaged file: replace drops the hand-written content"
else
    fail "replace save: rc=$rc file=$(cat "$target" 2>/dev/null)"
fi

# A shipped, migrated file (a copy of the real laptop input.lua): an untouched
# save keeps the hand-written part byte-identical, updates the block and does
# not write gesture keys.
TUNE_CHOICE=""
cp -- "$ROOT/hosts/laptop/input.lua" "$target"
before_outside="$(outside_of "$target")"
( save_state ) >"$stub/merge-out" 2>&1
rc=$?
block="$(block_of "$target")"
if ((rc == 0)) && [[ $(outside_of "$target") == "$before_outside" ]] &&
    grep -qF 'sensitivity = -0.45' "$target" && ! grep -qF 'sensitivity = 0.0' "$target" &&
    ! grep -q 'workspace_swipe' <<<"$block" &&
    grep -qF 'workspace_swipe_distance = 300' "$target" &&
    lua_ok "$target"; then
    pass "migrated file: merge keeps the hand-written part byte-identical and skips gesture keys"
else
    fail "merge save: rc=$rc block=[$block]"
fi

# Touching the gesture menu marks the gesture keys for the block.
GESTURES_DIRTY=1
( save_state ) >"$stub/dirty-out" 2>&1
rc=$?
block="$(block_of "$target")"
if ((rc == 0)) && [[ $(outside_of "$target") == "$before_outside" ]] &&
    grep -qF 'workspace_swipe = true' <<<"$block" &&
    grep -qF 'workspace_swipe_distance = 300' <<<"$block" &&
    lua_ok "$target"; then
    pass "managed file: GESTURES_DIRTY writes the gesture keys into the block"
else
    fail "dirty gestures save: rc=$rc block=[$block]"
fi
GESTURES_DIRTY=0

# --- per-device overrides across sessions -------------------------------------

# render_state emits hl.device blocks only for devices in the DEV_* arrays,
# and every save regenerates the whole managed block, so a save that never
# opens the device menu used to drop the blocks an earlier session saved.
# seed_device_overrides carries them from the saved block at startup; "Reset
# this device" still unsets them, so the next save drops them.

# A file from an earlier session: a hand-written hl.device outside the managed
# block (preserved verbatim, must not be seeded into the block) and two device
# blocks inside it, in the format render_state writes.
cat >"$target" <<EOF
-- Hand-written device, outside the managed block.
hl.device({ name = "Outside Mouse" })
$MANAGED_BEGIN
-- Generated by mouse-tune.sh on 2026-01-01 00:00:00.

hl.device({
    name = "Test Mouse",
    sensitivity = -0.30,
    accel_profile = "flat",
    scroll_factor = 1.50,
})

hl.device({
    name = "Odd \\"Quote\\" Mouse",
    scroll_factor = 2.00,
})
$MANAGED_END
EOF

# A fresh session starts with empty arrays; the seed reads the saved block.
DEV_SENS=()
DEV_ACCEL=()
DEV_SCROLL=()
seed_device_overrides

# The quoted device name needs a quoted subscript: an unquoted one loses its
# quotes to expansion and looks up the wrong key.
if [[ ${DEV_SENS[Test Mouse]:-} == -0.30 && ${DEV_ACCEL[Test Mouse]:-} == flat &&
    ${DEV_SCROLL[Test Mouse]:-} == 1.50 && ${DEV_SCROLL["Odd \"Quote\" Mouse"]:-} == 2.00 ]]; then
    pass "seed: the saved hl.device blocks populate the DEV_* arrays"
else
    fail "seed: sens=[${DEV_SENS[Test Mouse]:-}] accel=[${DEV_ACCEL[Test Mouse]:-}] scroll=[${DEV_SCROLL[Test Mouse]:-}] odd=[${DEV_SCROLL["Odd \"Quote\" Mouse"]:-}]"
fi
if [[ -z ${DEV_SENS[Outside Mouse]:-} && -z ${DEV_ACCEL[Outside Mouse]:-} && -z ${DEV_SCROLL[Outside Mouse]:-} ]]; then
    pass "seed: hand-written hl.device outside the block is not seeded"
else
    fail "seed: the outside device leaked into the arrays"
fi

# An untouched save keeps both blocks, re-escapes the quoted name and leaves
# the hand-written line above the block alone.
( save_state ) >"$stub/dev-keep-out" 2>&1
rc=$?
block="$(block_of "$target")"
if ((rc == 0)) && grep -qF 'name = "Test Mouse",' <<<"$block" &&
    grep -qF 'sensitivity = -0.30,' <<<"$block" &&
    grep -qF 'accel_profile = "flat",' <<<"$block" &&
    grep -qF 'scroll_factor = 1.50,' <<<"$block" &&
    grep -qF 'name = "Odd \"Quote\" Mouse",' <<<"$block" &&
    ! grep -qF 'Outside Mouse' <<<"$block" &&
    grep -qxF 'hl.device({ name = "Outside Mouse" })' "$target" &&
    lua_ok "$target"; then
    pass "untouched save: the seeded hl.device blocks survive, the hand-written one stays outside"
else
    fail "untouched save: rc=$rc block=[$block]"
fi

# The device menu itself: entering it without changing anything keeps the
# blocks, and "Reset this device" drops exactly that device's block. Both
# need pointer_devices, which parses the device list with jq.
if command -v jq >/dev/null 2>&1; then
    export TUNE_STUB_DEVICES="Test Mouse"

    DEV_SENS=()
    DEV_ACCEL=()
    DEV_SCROLL=()
    seed_device_overrides
    queue_answers "Test Mouse" "Back"
    device_menu >"$stub/dev-menu-untouched-out" 2>&1
    ( save_state ) >"$stub/dev-menu-keep-out" 2>&1
    rc=$?
    block="$(block_of "$target")"
    if ((rc == 0)) && grep -qF 'name = "Test Mouse",' <<<"$block" &&
        grep -qF 'sensitivity = -0.30,' <<<"$block" &&
        grep -qF 'scroll_factor = 1.50,' <<<"$block" &&
        grep -qF 'name = "Odd \"Quote\" Mouse",' <<<"$block" &&
        lua_ok "$target"; then
        pass "device menu untouched: the seeded hl.device blocks survive the save"
    else
        fail "device menu untouched: rc=$rc block=[$block]"
    fi

    DEV_SENS=()
    DEV_ACCEL=()
    DEV_SCROLL=()
    seed_device_overrides
    queue_answers "Test Mouse" "Reset this device" "Back"
    device_menu >"$stub/dev-menu-reset-out" 2>&1
    ( save_state ) >"$stub/dev-menu-reset-save-out" 2>&1
    rc=$?
    block="$(block_of "$target")"
    if ((rc == 0)) && grep -qF 'reset overrides for Test Mouse' "$stub/dev-menu-reset-out" &&
        ! grep -qF 'Test Mouse' <<<"$block" &&
        grep -qF 'name = "Odd \"Quote\" Mouse",' <<<"$block" &&
        lua_ok "$target"; then
        pass "device reset: the save drops the reset device's block and keeps the others"
    else
        fail "device reset: rc=$rc menu=$(tail -n1 "$stub/dev-menu-reset-out" 2>/dev/null) block=[$block]"
    fi

    unset TUNE_STUB_DEVICES
    TUNE_QUEUE_FILE=""
else
    pass "device menu overrides: skipped (no jq for pointer_devices)"
fi

# "Reset to session defaults" (reset_live) clears every per-device override,
# so the next save drops all hl.device blocks — the goal's other explicit
# reset. The live-apply calls go to the hyprctl stub; reset_live runs in this
# shell because it clears the DEV_* arrays the following save renders from.
cat >"$target" <<EOF
$MANAGED_BEGIN
hl.device({
    name = "Test Mouse",
    sensitivity = -0.30,
})
$MANAGED_END
EOF
DEV_SENS=()
DEV_ACCEL=()
DEV_SCROLL=()
seed_device_overrides
export SENS_INIT=-0.30 ACCEL_INIT='' FNA_INIT=false SCROLL_INIT=1.00 FM_INIT=2 \
    TP_NAT_INIT=true TP_TAP_INIT=true TP_DWT_INIT=true
reset_live >"$stub/reset-live-out" 2>&1
rc=$?
block="$(block_of "$target")"
if ((rc == 0)) && ((${#DEV_SENS[@]} == 0 && ${#DEV_ACCEL[@]} == 0 && ${#DEV_SCROLL[@]} == 0)); then
    ( save_state ) >"$stub/reset-live-save-out" 2>&1
    rc=$?
    block="$(block_of "$target")"
    if ((rc == 0)) && ! grep -qF 'hl.device' <<<"$block" && lua_ok "$target"; then
        pass "session reset: the save drops every hl.device block"
    else
        fail "session reset save: rc=$rc block=[$block]"
    fi
else
    fail "session reset: rc=$rc out=$(tail -n1 "$stub/reset-live-out" 2>/dev/null)"
fi

# Malformed markers — one without its pair, END before BEGIN, an indented
# BEGIN — the save refuses and leaves the file untouched.
printf '%s\n' "$MANAGED_BEGIN" >"$target"
( save_state ) >"$stub/begin-out" 2>&1
rc=$?
begin_untouched=0
[[ $(cat "$target") == "$MANAGED_BEGIN" ]] || begin_untouched=1
printf '%s\n' "$MANAGED_END" >"$target"
( save_state ) >"$stub/end-out" 2>&1
rc2=$?
end_untouched=0
[[ $(cat "$target") == "$MANAGED_END" ]] || end_untouched=1
printf '%s\n%s\n' "$MANAGED_END" "$MANAGED_BEGIN" >"$target"
( save_state ) >"$stub/order-out" 2>&1
rc3=$?
order_untouched=0
[[ $(cat "$target") == "$MANAGED_END"$'\n'"$MANAGED_BEGIN" ]] || order_untouched=1
printf '  %s\n%s\n' "$MANAGED_BEGIN" "$MANAGED_END" >"$target"
( save_state ) >"$stub/indent-out" 2>&1
rc4=$?
indent_untouched=0
[[ $(cat "$target") == "  $MANAGED_BEGIN"$'\n'"$MANAGED_END" ]] || indent_untouched=1
if ((rc != 0)) && ((rc2 != 0)) && ((rc3 != 0)) && ((rc4 != 0)) &&
    ((begin_untouched == 0)) && ((end_untouched == 0)) &&
    ((order_untouched == 0)) && ((indent_untouched == 0)); then
    pass "malformed markers: save refuses and leaves the file alone"
else
    fail "malformed markers: rc=$rc/$rc2/$rc3/$rc4 untouched=$begin_untouched/$end_untouched/$order_untouched/$indent_untouched"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
