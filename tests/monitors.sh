#!/usr/bin/env bash
# A host without a saved monitor preset still gets workspace slots.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/repo/hosts/test" "$work/home" "$work/state" "$work/backup"
printf 'MON_COUNT=0\n' >"$work/repo/hosts/test/monitors.conf.sh"

export DOTFILES_DIR="$work/repo"
export REAL_HOME="$work/home"
export STATE_FILE="$work/state/managed.tsv"
export BACKUP_DIR="$work/backup"
export HOST_NAME=test
export DRY_RUN=0
# shellcheck source=/dev/null
source "$ROOT/lib/common.sh"
# shellcheck source=/dev/null
source "$ROOT/lib/monitors.sh"

# shellcheck disable=SC2329 # called indirectly by render_monitors
detect_monitors() {
    printf 'HDMI-A-1\t1920x1080@60\t0x0\t1\t1920\n'
    printf 'DP-1\t2560x1440@144\t1920x0\t1\t2560\n'
}

render_monitors >/dev/null 2>&1
live_conf="$REAL_HOME/.config/hypr/monitors.conf.sh"
live_lua="$REAL_HOME/.config/hypr/monitors.lua"
if grep -qx 'MON_COUNT=2' "$live_conf"; then
    pass "an empty preset generates one entry per detected monitor"
else
    fail "generated monitor count: $(grep -n 'MON_COUNT' "$live_conf" 2>/dev/null)"
fi
if grep -q 'MON_WS_COUNT=(6 6)' "$live_conf" &&
    grep -q 'MON_WS_FIRST=(1 7)' "$live_conf"; then
    pass "two monitors split the 12 workspace keys 6+6"
else
    fail "workspace arrays: $(grep -E 'MON_WS_' "$live_conf" 2>/dev/null)"
fi
if grep -q 'M\[#M + 1\] = { name = "HDMI-A-1"' "$live_lua"; then
    pass "the generated Lua config carries the monitors"
else
    fail "monitors.lua was not generated"
fi
if grep -q 'name = "DP-1".*ws_first = 7, ws_count = 6' "$live_lua"; then
    pass "the second monitor owns workspaces 7-12"
else
    fail "second monitor range: $(grep 'DP-1' "$live_lua" 2>/dev/null)"
fi
if grep -q 'vesktop = 8, obsidian = 9' "$live_lua"; then
    pass "app workspaces land on the second monitor (8/9)"
else
    fail "app workspaces: $(grep 'app_workspaces' "$live_lua" 2>/dev/null)"
fi

# Five monitors: the 12 keys split 3+3+2+2+2, remainder to the first monitors.
# shellcheck disable=SC2329 # called indirectly by render_monitors
detect_monitors() {
    printf 'eDP-1\t1920x1080@60\t0x0\t1\t1920\n'
    printf 'DP-1\t2560x1440@144\t1920x0\t1\t2560\n'
    printf 'DP-2\t2560x1440@144\t4480x0\t1\t2560\n'
    printf 'DP-3\t1920x1080@60\t7040x0\t1\t1920\n'
    printf 'HDMI-A-1\t1920x1080@60\t8960x0\t1\t1920\n'
}
render_monitors >/dev/null 2>&1
if grep -q 'MON_WS_COUNT=(3 3 2 2 2)' "$live_conf" &&
    grep -q 'MON_WS_FIRST=(1 4 7 9 11)' "$live_conf"; then
    pass "five monitors split the 12 keys 3+3+2+2+2"
else
    fail "five-monitor split: $(grep -E 'MON_WS_' "$live_conf" 2>/dev/null)"
fi

# --- Manual override path ---------------------------------------------------

preset() {
    cat >"$work/repo/hosts/test/monitors.conf.sh" <<EOF
MON_COUNT=2
MON_NAME=("HDMI-A-1" "DP-1")
MON_MODE=("preferred" "preferred")
MON_POSITION=("auto" "auto")
MON_SCALE=("1" "1")
MON_WS_FIRST=($1)
MON_WS_COUNT=($2)
APP_WS_VESKTOP=0
APP_WS_OBSIDIAN=0
EOF
}

# A valid manual layout is rendered as-is, even when it uses fewer slots
# than the key pool.
preset "1 4" "3 4"
out="$(render_monitors 2>&1)"
if [[ $out != *warning* ]]; then
    pass "a valid manual layout renders without warnings"
else
    fail "unexpected warning for a valid layout: $out"
fi
if grep -q 'name = "HDMI-A-1".*ws_first = 1, ws_count = 3' "$live_lua" &&
    grep -q 'name = "DP-1".*ws_first = 4, ws_count = 4' "$live_lua"; then
    pass "the manual layout keeps its own workspace ranges"
else
    fail "manual ranges in lua: $(grep 'M\[#M' "$live_lua" 2>/dev/null)"
fi
if grep -q 'vesktop = 5, obsidian = 6' "$live_lua"; then
    pass "app workspaces follow the manual second-monitor range"
else
    fail "app workspaces: $(grep 'app_workspaces' "$live_lua" 2>/dev/null)"
fi
if grep -q 'MON_WS_FIRST=(1 4)' "$live_conf"; then
    pass "the installed copy keeps the manual preset"
else
    fail "installed copy: $(grep -E 'MON_WS_' "$live_conf" 2>/dev/null)"
fi

# Overlapping ranges are rejected and the automatic split takes over.
preset "1 3" "6 6"
out="$(render_monitors 2>&1)"
if [[ $out == *"share workspace numbers"* ]]; then
    pass "overlapping ranges are rejected with a warning"
else
    fail "overlap warning missing: $out"
fi
if grep -q 'MON_WS_FIRST=(1 7)' "$live_conf" &&
    grep -q 'MON_WS_COUNT=(6 6)' "$live_conf" &&
    grep -q 'name = "DP-1".*ws_first = 7, ws_count = 6' "$live_lua"; then
    pass "overlapping ranges fall back to the automatic 6+6 split"
else
    fail "fallback after overlap: $(grep -E 'MON_WS_' "$live_conf" 2>/dev/null)"
fi
if grep -q 'Preset workspace layout invalid' "$live_conf"; then
    pass "the installed copy says the fallback was applied"
else
    fail "fallback header missing: $(head -1 "$live_conf")"
fi

# More slots than keys are rejected too: every slot needs a bindable key.
preset "1 5" "8 8"
out="$(render_monitors 2>&1)"
if [[ $out == *"exceed the 12 bindable keys"* ]]; then
    pass "a layout over the key pool is rejected with a warning"
else
    fail "pool warning missing: $out"
fi
if grep -q 'MON_WS_FIRST=(1 7)' "$live_conf" &&
    grep -q 'name = "DP-1".*ws_first = 7, ws_count = 6' "$live_lua"; then
    pass "an over-pool layout falls back to the automatic split"
else
    fail "fallback after over-pool: $(grep -E 'MON_WS_' "$live_conf" 2>/dev/null)"
fi

# A preset without workspace arrays falls back instead of emitting broken Lua.
cat >"$work/repo/hosts/test/monitors.conf.sh" <<'EOF'
MON_COUNT=2
MON_NAME=("HDMI-A-1" "DP-1")
MON_MODE=("preferred" "preferred")
MON_POSITION=("auto" "auto")
MON_SCALE=("1" "1")
APP_WS_VESKTOP=0
APP_WS_OBSIDIAN=0
EOF
out="$(render_monitors 2>&1)"
if [[ $out == *"need one entry per monitor"* ]]; then
    pass "a preset without workspace arrays is rejected with a warning"
else
    fail "missing-arrays warning missing: $out"
fi
if grep -q 'MON_WS_FIRST=(1 7)' "$live_conf" &&
    grep -q 'name = "DP-1".*ws_first = 7, ws_count = 6' "$live_lua"; then
    pass "a preset without workspace arrays falls back to the automatic split"
else
    fail "fallback after missing arrays: $(grep -E 'MON_WS_' "$live_conf" 2>/dev/null)"
fi

# Non-integer entries are rejected as well.
preset "1 x" "6 6"
out="$(render_monitors 2>&1)"
if [[ $out == *"positive integers"* ]]; then
    pass "non-integer workspace entries are rejected with a warning"
else
    fail "non-integer warning missing: $out"
fi

# The interactive layout keeps its totals inside the key pool.
# shellcheck disable=SC2329 # called indirectly by build_layout
tui_input() { printf '%s\n' "9"; }
# shellcheck disable=SC2329 # called by write_repo_monitors
tui_confirm() { return 0; }
detect_monitors() {
    printf 'HDMI-A-1\t1920x1080@60\t0x0\t1\t1920\n'
    printf 'DP-1\t2560x1440@144\t1920x0\t1\t2560\n'
}
# shellcheck disable=SC2034 # build_layout reads the global rows
mapfile -t rows < <(detect_monitors)
out="$(build_layout "HDMI-A-1 DP-1" auto 2>&1)"
if [[ $out == *"exceed the 12 bindable keys"* ]]; then
    pass "build_layout warns when the slots exceed the key pool"
else
    fail "build_layout pool warning missing: $out"
fi
if grep -q 'MON_WS_COUNT=(6 6)' "$work/repo/hosts/test/monitors.conf.sh"; then
    pass "build_layout clamps the per-monitor count to the pool"
else
    fail "clamped preset: $(grep -E 'MON_WS_' "$work/repo/hosts/test/monitors.conf.sh" 2>/dev/null)"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
