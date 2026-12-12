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
    devices) printf '{"mice": [], "touch": []}\n' ;;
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

# Stubs for the tuner's prompts: TUNE_CHOICE feeds choose(); a save never
# reaches choose() when the target carries well-formed markers, so an empty
# TUNE_CHOICE makes the stub fail and the check red instead of hanging.
TUNE_CHOICE=""
# shellcheck disable=SC2329
choose() {
    [[ -n $TUNE_CHOICE ]] || return 1
    printf '%s\n' "$TUNE_CHOICE"
}
# shellcheck disable=SC2329
confirm() { return 0; }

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
