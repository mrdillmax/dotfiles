#!/usr/bin/env bash
# lid-handler.sh behaviour with stubbed hyprctl/systemctl: lid-close disable
# plus state capture, lid-open restore (saved state and the preferred/auto
# fallback), internal-panel detection (is_internal), Lua escaping
# (lua_escape), status, dry-run and the usage contract. Verified with stubs
# only. The hyprctl stub answers monitors -j / monitors all -j in the real
# Hyprland 0.57.2 JSON shape (src/ipc/s1/Commands.cpp monitorsRequest
# template: name/width/height/refreshRate/scale/x/y/disabled).
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HELPER="$ROOT/modules/lid/home/.local/bin/lid-handler.sh"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/home" "$work/state" "$work/config"

# hyprctl stub: logs every call; answers monitors -j and monitors all -j from
# the JSON files the test swaps; eval exits with EVAL_RC so the failure path
# is testable.
# shellcheck disable=SC2016 # the stub's single quotes keep its $vars for run-time expansion
cat >"$work/bin/hyprctl" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >>"$HYPRCTL_LOG"
case "$1" in
    monitors)
        case "$2" in
            -j) cat "$MONITORS_JSON" ;;
            all) cat "$MONITORS_ALL_JSON" ;;
        esac
        ;;
    eval)
        exit "${EVAL_RC:-0}"
        ;;
esac
exit 0
EOF
chmod +x "$work/bin/hyprctl"

# systemctl stub: logs suspend requests.
# shellcheck disable=SC2016 # the stub's single quotes keep its $vars for run-time expansion
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"$SYSTEMCTL_LOG"\nexit 0\n' \
    >"$work/bin/systemctl"
chmod +x "$work/bin/systemctl"

export PATH="$work/bin:$PATH"
export HOME="$work/home"
export XDG_STATE_HOME="$work/state"
export XDG_CONFIG_HOME="$work/config"
export HYPRLAND_INSTANCE_SIGNATURE="test-instance"
export HYPRCTL_LOG="$work/calls"
export SYSTEMCTL_LOG="$work/systemctl-calls"

STATE_FILE="$XDG_STATE_HOME/dotfiles/lid.conf"

# Monitor fixtures in the real Hyprland 0.57.2 monitors -j shape (subset of
# fields, real types: refreshRate and scale are floats, disabled a bool).
mon() {   # $1 name, $2 width, $3 height, $4 refresh, $5 x, $6 scale, $7 disabled
    printf '{"id": 0, "name": "%s", "description": "", "make": "", "model": "", "serial": "", "width": %s, "height": %s, "refreshRate": %s, "x": %s, "y": 0, "scale": %s, "focused": false, "dpmsStatus": true, "disabled": %s}' \
        "$1" "$2" "$3" "$4" "$5" "$6" "$7"
}
{
    printf '['
    mon eDP-1 1920 1080 59.97300 0 1 false
    printf ',\n'
    mon HDMI-A-1 2560 1440 59.95100 1920 1 false
    printf ']\n'
} >"$work/monitors-active.json"
{ printf '['; mon eDP-1 1920 1080 59.97300 0 1 false; printf ']\n'; } \
    >"$work/monitors-internal.json"
{ printf '['; mon HDMI-A-1 2560 1440 59.95100 0 1 false; printf ']\n'; } \
    >"$work/monitors-external.json"
printf '[]\n' >"$work/monitors-none.json"
{
    printf '['
    mon eDP-1 1920 1080 59.97300 0 1 false
    printf ',\n'
    mon LVDS-1 1366 768 60.00000 0 1 false
    printf ',\n'
    mon DSI-1 1080 1920 60.00000 0 1 false
    printf ',\n'
    mon DPI-1 1920 1080 60.00000 0 1 false
    printf ',\n'
    mon HDMI-A-1 2560 1440 59.95100 0 1 false
    printf ',\n'
    mon DP-1 1920 1080 60.00000 0 1 false
    printf ']\n'
} >"$work/monitors-kinds.json"
# `monitors all -j` answer for the no-state open: the internal panel is the
# only disabled internal output; DP-1 is disabled but external and must not
# be re-enabled; HDMI-A-1 is active.
{
    printf '['
    mon eDP-1 1920 1080 59.97300 0 1 true
    printf ',\n'
    mon DP-1 1920 1080 60.00000 0 1 true
    printf ',\n'
    mon HDMI-A-1 2560 1440 59.95100 0 1 false
    printf ']\n'
} >"$work/monitors-all.json"

export MONITORS_JSON="$work/monitors-active.json"
export MONITORS_ALL_JSON="$work/monitors-all.json"

run() { "$HELPER" "$@"; }

# --- closed: internal + external --------------------------------------------
: >"$HYPRCTL_LOG"; : >"$SYSTEMCTL_LOG"
out="$(run closed 2>&1)"; rc=$?
if ((rc == 0)) && [[ -r $STATE_FILE ]] \
    && grep -qF $'eDP-1\t1920x1080@60\t0x0\t1' "$STATE_FILE"; then
    pass "closed captures the internal panel row into the state file"
else
    fail "closed did not save the internal row (rc=$rc, state=$(cat "$STATE_FILE" 2>/dev/null))"
fi
if grep -qF 'eval hl.monitor({ output = "eDP-1", disabled = true })' "$HYPRCTL_LOG" \
    && [[ $out == *"disabled 1 internal panel(s); 1 external stay active"* ]]; then
    pass "closed disables the internal panel and reports the external one"
else
    fail "closed did not disable the internal panel (rc=$rc, out=$out)"
fi
if [[ ! -s $SYSTEMCTL_LOG ]]; then
    pass "closed with an active external monitor does not suspend"
else
    fail "closed suspended despite the external monitor: $(cat "$SYSTEMCTL_LOG")"
fi

# --- closed: internal only -> suspend ---------------------------------------
export MONITORS_JSON="$work/monitors-internal.json"
rm -f -- "$STATE_FILE"; : >"$HYPRCTL_LOG"; : >"$SYSTEMCTL_LOG"
out="$(run closed 2>&1)"; rc=$?
if [[ $out == *"no external monitor; suspending"* ]] \
    && grep -qF 'suspend' "$SYSTEMCTL_LOG" \
    && ! grep -qF 'eval' "$HYPRCTL_LOG" \
    && [[ ! -e $STATE_FILE ]]; then
    pass "closed with only the internal panel suspends without touching monitors"
else
    fail "closed internal-only path wrong (rc=$rc, out=$out, log=$(cat "$HYPRCTL_LOG"))"
fi

# --- closed: external only -> nothing ---------------------------------------
export MONITORS_JSON="$work/monitors-external.json"
: >"$HYPRCTL_LOG"; : >"$SYSTEMCTL_LOG"
out="$(run closed 2>&1)"; rc=$?
if ((rc == 0)) && [[ $out == *"no internal panel detected; leaving 1 external monitor(s) active"* ]] \
    && [[ ! -s $SYSTEMCTL_LOG ]] && [[ ! -e $STATE_FILE ]]; then
    pass "closed with only external monitors leaves the layout alone"
else
    fail "closed external-only path wrong (rc=$rc, out=$out)"
fi

# --- closed: no monitors -> suspend ------------------------------------------
export MONITORS_JSON="$work/monitors-none.json"
: >"$SYSTEMCTL_LOG"
out="$(run closed 2>&1)"; rc=$?
if [[ $out == *"no external monitor; suspending"* ]] && grep -qF 'suspend' "$SYSTEMCTL_LOG"; then
    pass "closed with no monitors suspends"
else
    fail "closed no-monitor path wrong (rc=$rc, out=$out)"
fi

# --- status: is_internal labels every output-name family ---------------------
export MONITORS_JSON="$work/monitors-kinds.json"
rm -f -- "$STATE_FILE"
out="$(run status 2>&1)"; rc=$?
for pair in eDP-1:internal LVDS-1:internal DSI-1:internal DPI-1:internal \
    HDMI-A-1:external DP-1:external; do
    name="${pair%%:*}"; want="${pair##*:}"
    line="$(grep -F "active: $name" <<<"$out" | head -n1)"
    if [[ $line == *"($want)"* ]]; then
        pass "status labels $name as $want"
    else
        fail "status mislabels $name (want $want): ${line:-<no line>}"
    fi
done

# --- status: saved state rendering and the missing-state marker --------------
printf '# Internal panel state captured when the lid was closed.\n# name\tmode\tposition\tscale\neDP-1\t1920x1080@60\t0x0\t1\n' \
    >"$STATE_FILE"
out="$(run status 2>&1)"; rc=$?
if [[ $out == *"saved: eDP-1"*"1920x1080@60"* ]]; then
    pass "status shows the saved internal-panel row"
else
    fail "status did not show the saved row: $out"
fi
rm -f -- "$STATE_FILE"
out="$(run status 2>&1)"
if [[ $out == *"(missing)"* ]]; then
    pass "status marks a missing state file"
else
    fail "status did not mark the missing state file: $out"
fi

# --- open: restore from the saved state --------------------------------------
export MONITORS_JSON="$work/monitors-active.json"
printf 'eDP-1\t1920x1080@60\t0x0\t1\n' >"$STATE_FILE"
: >"$HYPRCTL_LOG"
out="$(run open 2>&1)"; rc=$?
if ((rc == 0)) \
    && grep -qF 'eval hl.monitor({ output = "eDP-1", mode = "1920x1080@60", position = "0x0", scale = 1 })' "$HYPRCTL_LOG" \
    && [[ ! -e $STATE_FILE ]] \
    && [[ $out == *"internal panel restored"* ]]; then
    pass "open restores the saved panel and removes the state file"
else
    fail "open restore path wrong (rc=$rc, out=$out, log=$(cat "$HYPRCTL_LOG"))"
fi

# --- open: lua_escape through the state file ---------------------------------
# A crafted state row pins the escaping of both special characters the helper
# handles: a quote and a backslash in the output name.
printf 'eDP"1\\\t1920x1080@60\t0x0\t1\n' >"$STATE_FILE"
: >"$HYPRCTL_LOG"
out="$(run open 2>&1)"; rc=$?
if ((rc == 0)) && grep -qF 'output = "eDP\"1\\"' "$HYPRCTL_LOG"; then
    pass "open escapes quotes and backslashes in the output name"
else
    fail "open did not escape the name (rc=$rc, log=$(cat "$HYPRCTL_LOG"))"
fi

# --- open: no state, disabled internal panel -> preferred/auto ---------------
rm -f -- "$STATE_FILE"
: >"$HYPRCTL_LOG"
out="$(run open 2>&1)"; rc=$?
if ((rc == 0)) \
    && grep -qF 'eval hl.monitor({ output = "eDP-1", mode = "preferred", position = "auto", scale = auto })' "$HYPRCTL_LOG" \
    && ! grep -qF 'output = "DP-1"' "$HYPRCTL_LOG" \
    && [[ $out == *"re-enabled 1 internal panel(s) with auto settings"* ]]; then
    pass "open without state re-enables only the disabled internal panel"
else
    fail "open fallback path wrong (rc=$rc, out=$out, log=$(cat "$HYPRCTL_LOG"))"
fi

# --- open: no state, nothing disabled ----------------------------------------
printf '[{"name": "HDMI-A-1", "width": 2560, "height": 1440, "refreshRate": 59.95100, "x": 0, "y": 0, "scale": 1, "disabled": false}]\n' \
    >"$work/monitors-all-active.json"
export MONITORS_ALL_JSON="$work/monitors-all-active.json"
: >"$HYPRCTL_LOG"
out="$(run open 2>&1)"; rc=$?
if ((rc == 0)) && [[ $out == *"no saved state and no disabled internal panel; nothing to restore"* ]] \
    && ! grep -qF 'eval' "$HYPRCTL_LOG"; then
    pass "open without state and nothing disabled is a no-op"
else
    fail "open no-op path wrong (rc=$rc, out=$out)"
fi

# --- closed --dry-run ---------------------------------------------------------
export MONITORS_JSON="$work/monitors-active.json"
rm -f -- "$STATE_FILE"; : >"$HYPRCTL_LOG"; : >"$SYSTEMCTL_LOG"
out="$(run closed --dry-run 2>&1)"; rc=$?
if ((rc == 0)) && [[ $out == *"[dry-run]"* ]] \
    && ! grep -qF 'eval' "$HYPRCTL_LOG" \
    && [[ ! -e $STATE_FILE ]] && [[ ! -s $SYSTEMCTL_LOG ]]; then
    pass "closed --dry-run prints commands and changes nothing"
else
    fail "closed --dry-run changed state (rc=$rc, log=$(cat "$HYPRCTL_LOG"))"
fi

# --- closed: hyprctl eval failure ---------------------------------------------
export EVAL_RC=1
: >"$HYPRCTL_LOG"
out="$(run closed 2>&1)"; rc=$?
unset EVAL_RC
if ((rc != 0)) && [[ $out == *"failed to disable eDP-1"* ]]; then
    pass "closed reports a failed disable and exits non-zero"
else
    fail "closed swallowed the eval failure (rc=$rc, out=$out)"
fi

# --- usage contract -------------------------------------------------------------
out="$(run 2>&1)"; rc=$?
if ((rc == 2)) && [[ $out == *"Usage: lid-handler.sh"* ]]; then
    pass "no command prints the usage and exits 2"
else
    fail "no-command contract wrong (rc=$rc, out=$out)"
fi
out="$(run --help 2>&1)"; rc=$?
if ((rc == 0)) && [[ $out == *"Usage: lid-handler.sh"* ]]; then
    pass "--help prints the usage and exits 0"
else
    fail "--help contract wrong (rc=$rc, out=$out)"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
