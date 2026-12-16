#!/usr/bin/env bash
# monitor-profiles.sh behaviour with stubbed hyprctl/notify-send: the apply
# paths that exercise the shared helpers (is_internal classification,
# apply_monitor's hl.monitor construction, lua_escape), the layout math
# (mode_of/logical_width, scale), the ask/no-internal branches, status,
# set-layout, dry-run and the failure paths. Verified with stubs only. The
# hyprctl stub answers monitors -j in the real Hyprland 0.57.2 JSON shape
# (src/ipc/s1/Commands.cpp monitorsRequest template: name/width/height/
# refreshRate/scale/x/y/disabled). `watch` is not covered: it needs socat
# and a Hyprland socket and is not part of this script's apply path.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HELPER="$ROOT/modules/monitor-profiles/home/.local/bin/monitor-profiles.sh"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/home" "$work/state" "$work/config"

# hyprctl stub: logs every call; answers monitors -j from the JSON file the
# test swaps; eval exits with EVAL_RC so the failure path is testable.
# shellcheck disable=SC2016 # the stub's single quotes keep its $vars for run-time expansion
cat >"$work/bin/hyprctl" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >>"$HYPRCTL_LOG"
case "$1" in
    monitors)
        cat "$MONITORS_JSON"
        ;;
    eval)
        exit "${EVAL_RC:-0}"
        ;;
esac
exit 0
EOF
chmod +x "$work/bin/hyprctl"

# notify-send stub: logs the notification.
# shellcheck disable=SC2016 # the stub's single quotes keep its $vars for run-time expansion
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"$NOTIFY_LOG"\nexit 0\n' \
    >"$work/bin/notify-send"
chmod +x "$work/bin/notify-send"

export PATH="$work/bin:$PATH"
export HOME="$work/home"
export XDG_STATE_HOME="$work/state"
export XDG_CONFIG_HOME="$work/config"
export HYPRLAND_INSTANCE_SIGNATURE="test-instance"
export HYPRCTL_LOG="$work/calls"
export NOTIFY_LOG="$work/notify-calls"

LIVE_CONFIG="$XDG_CONFIG_HOME/hypr/monitor-profiles.conf"
BACKUP_DIR="$XDG_STATE_HOME/dotfiles/monitor-profiles"

# Monitor fixtures in the real Hyprland 0.57.2 monitors -j shape (subset of
# fields, real types: refreshRate and scale are floats, disabled a bool).
mon() {   # $1 name, $2 width, $3 height, $4 refresh, $5 x, $6 scale
    printf '{"id": 0, "name": "%s", "description": "", "make": "", "model": "", "serial": "", "width": %s, "height": %s, "refreshRate": %s, "x": %s, "y": 0, "scale": %s, "focused": false, "dpmsStatus": true, "disabled": false}' \
        "$1" "$2" "$3" "$4" "$5" "$6"
}
{
    printf '['
    mon eDP-1 1920 1080 59.97300 0 1
    printf ',\n'
    mon HDMI-A-1 2560 1440 59.95100 1920 1
    printf ']\n'
} >"$work/monitors-dock.json"
# Two external monitors: the right layout must accumulate the x offset.
{
    printf '['
    mon eDP-1 1920 1080 59.97300 0 1
    printf ',\n'
    mon HDMI-A-1 2560 1440 59.95100 1920 1
    printf ',\n'
    mon DP-1 1920 1080 60.00000 0 1
    printf ']\n'
} >"$work/monitors-two-ext.json"
# Internal panel at 1.25 scale: the external x offset is the logical width.
{
    printf '['
    mon eDP-1 2560 1440 59.97300 0 1.25
    printf ',\n'
    mon HDMI-A-1 2560 1440 59.95100 0 1
    printf ']\n'
} >"$work/monitors-scale.json"
{ printf '['; mon HDMI-A-1 2560 1440 59.95100 0 1; printf ']\n'; } \
    >"$work/monitors-external.json"
{
    printf '['
    mon HDMI-A-1 2560 1440 59.95100 0 1
    printf ',\n'
    mon DP-1 1920 1080 60.00000 0 1
    printf ']\n'
} >"$work/monitors-two-ext-only.json"
{ printf '['; mon eDP-1 1920 1080 59.97300 0 1; printf ']\n'; } \
    >"$work/monitors-internal.json"
# One monitor per output-name family for the status classification check.
{
    printf '['
    mon eDP-1 1920 1080 59.97300 0 1
    printf ',\n'
    mon LVDS-1 1366 768 60.00000 0 1
    printf ',\n'
    mon DSI-1 1080 1920 60.00000 0 1
    printf ',\n'
    mon DPI-1 1920 1080 60.00000 0 1
    printf ',\n'
    mon HDMI-A-1 2560 1440 59.95100 0 1
    printf ',\n'
    mon DP-1 1920 1080 60.00000 0 1
    printf ']\n'
} >"$work/monitors-kinds.json"
# A monitor name carrying a double quote: pins the escaping of this
# script's lua_escape copy through the public apply path. Only a quote is
# used: jq's @tsv escapes backslashes (the scripts' TSV readers do not
# unescape them), so a backslash in the name would not reach apply_monitor
# intact — a quote does.
{
    printf '['
    mon eDP-1 1920 1080 59.97300 0 1
    printf ',\n'
    # shellcheck disable=SC1003 # the single-quoted literal is intentional: the JSON string needs the \" pair
    mon 'DP-1\"q' 1920 1080 60.00000 0 1
    printf ']\n'
} >"$work/monitors-escape.json"
printf '[]\n' >"$work/monitors-none.json"

export MONITORS_JSON="$work/monitors-dock.json"

run() { "$HELPER" "$@"; }

# --- set-layout and status -----------------------------------------------------
out="$(run set-layout right 2>&1)"; rc=$?
if ((rc == 0)) && [[ -r $LIVE_CONFIG ]] && grep -qF 'DOCK_LAYOUT=right' "$LIVE_CONFIG" \
    && [[ $out == *"stored DOCK_LAYOUT=right"* ]]; then
    pass "set-layout writes the preference and confirms it"
else
    fail "set-layout wrong (rc=$rc, out=$out, conf=$(cat "$LIVE_CONFIG" 2>/dev/null))"
fi

out="$(run set-layout sideways 2>&1)"; rc=$?
if ((rc != 0)) && [[ $out == *"invalid layout: sideways"* ]]; then
    pass "set-layout rejects an unknown layout"
else
    fail "set-layout accepted a bad layout (rc=$rc, out=$out)"
fi

out="$(run status 2>&1)"; rc=$?
if ((rc == 0)) && [[ $out == *"layout: right"* ]] && [[ $out == *"config: $LIVE_CONFIG"* ]]; then
    pass "status shows the layout and the config path"
else
    fail "status header wrong (rc=$rc, out=$out)"
fi
# The monitor-profiles copy of is_internal: every output-name family must be
# classified, so a mutation of this script's regex goes red here too.
export MONITORS_JSON="$work/monitors-kinds.json"
out="$(run status 2>&1)"; rc=$?
for pair in eDP-1:internal LVDS-1:internal DSI-1:internal DPI-1:internal \
    HDMI-A-1:external DP-1:external; do
    name="${pair%%:*}"; want="${pair##*:}"
    line="$(grep -F "monitor: $name" <<<"$out" | head -n1)"
    if [[ $line == *$want ]]; then
        pass "status labels $name as $want"
    else
        fail "status mislabels $name (want $want): ${line:-<no line>}"
    fi
done
export MONITORS_JSON="$work/monitors-dock.json"

# --- apply: right layout (default) ----------------------------------------------
: >"$HYPRCTL_LOG"; rm -rf -- "$BACKUP_DIR"
out="$(run apply 2>&1)"; rc=$?
edp_line="$(grep -nF 'output = "eDP-1"' "$HYPRCTL_LOG" | head -n1 | cut -d: -f1)"
hdmi_line="$(grep -nF 'output = "HDMI-A-1"' "$HYPRCTL_LOG" | head -n1 | cut -d: -f1)"
if ((rc == 0)) \
    && grep -qF 'eval hl.monitor({ output = "eDP-1", mode = "1920x1080@60", position = "0x0", scale = 1 })' "$HYPRCTL_LOG" \
    && grep -qF 'eval hl.monitor({ output = "HDMI-A-1", mode = "2560x1440@60", position = "1920x0", scale = 1 })' "$HYPRCTL_LOG" \
    && [[ -n $edp_line && -n $hdmi_line ]] && ((edp_line < hdmi_line)) \
    && [[ $out == *"applied right layout for 1 external monitor(s)"* ]]; then
    pass "apply right places the internal panel first, the external to its right"
else
    fail "apply right wrong (rc=$rc, out=$out, log=$(cat "$HYPRCTL_LOG"))"
fi
if ls "$BACKUP_DIR"/monitors-*.json >/dev/null 2>&1 \
    && grep -qF 'eDP-1' "$BACKUP_DIR"/monitors-*.json; then
    pass "apply saves the pre-apply monitor state"
else
    fail "apply did not save the pre-apply monitor state"
fi

# --- apply: two external monitors accumulate the offset --------------------------
export MONITORS_JSON="$work/monitors-two-ext.json"
: >"$HYPRCTL_LOG"; rm -rf -- "$BACKUP_DIR"
out="$(run apply 2>&1)"; rc=$?
if ((rc == 0)) \
    && grep -qF 'eval hl.monitor({ output = "HDMI-A-1", mode = "2560x1440@60", position = "1920x0", scale = 1 })' "$HYPRCTL_LOG" \
    && grep -qF 'eval hl.monitor({ output = "DP-1", mode = "1920x1080@60", position = "4480x0", scale = 1 })' "$HYPRCTL_LOG" \
    && [[ $out == *"applied right layout for 2 external monitor(s)"* ]]; then
    pass "apply right stacks a second external monitor after the first"
else
    fail "apply right with two externals wrong (rc=$rc, log=$(cat "$HYPRCTL_LOG"))"
fi

# --- apply: left layout -----------------------------------------------------------
export MONITORS_JSON="$work/monitors-dock.json"
run set-layout left >/dev/null 2>&1
: >"$HYPRCTL_LOG"; rm -rf -- "$BACKUP_DIR"
out="$(run apply 2>&1)"; rc=$?
if ((rc == 0)) \
    && grep -qF 'eval hl.monitor({ output = "HDMI-A-1", mode = "2560x1440@60", position = "-2560x0", scale = 1 })' "$HYPRCTL_LOG" \
    && [[ $out == *"applied left layout for 1 external monitor(s)"* ]]; then
    pass "apply left places the external monitor left of the internal one"
else
    fail "apply left wrong (rc=$rc, log=$(cat "$HYPRCTL_LOG"))"
fi

# --- apply: mirror layout ----------------------------------------------------------
run set-layout mirror >/dev/null 2>&1
: >"$HYPRCTL_LOG"
out="$(run apply 2>&1)"; rc=$?
if ((rc == 0)) \
    && grep -qF 'eval hl.monitor({ output = "HDMI-A-1", mode = "1920x1080@60", position = "0x0", scale = 1 })' "$HYPRCTL_LOG"; then
    pass "apply mirror clones the internal mode at the origin"
else
    fail "apply mirror wrong (rc=$rc, log=$(cat "$HYPRCTL_LOG"))"
fi

# --- apply: fractional scale drives the offset -------------------------------------
run set-layout right >/dev/null 2>&1
export MONITORS_JSON="$work/monitors-scale.json"
: >"$HYPRCTL_LOG"
out="$(run apply 2>&1)"; rc=$?
if ((rc == 0)) \
    && grep -qF 'eval hl.monitor({ output = "eDP-1", mode = "2560x1440@60", position = "0x0", scale = 1.25 })' "$HYPRCTL_LOG" \
    && grep -qF 'eval hl.monitor({ output = "HDMI-A-1", mode = "2560x1440@60", position = "2048x0", scale = 1 })' "$HYPRCTL_LOG"; then
    pass "apply offsets the external monitor by the logical (scaled) width"
else
    fail "apply with fractional scale wrong (rc=$rc, log=$(cat "$HYPRCTL_LOG"))"
fi

# --- apply: lua_escape through a monitor name ------------------------------------
# The crafted fixture name (a double quote) pins the escaping of this
# script's lua_escape copy: the eval string must carry the escaped form.
export MONITORS_JSON="$work/monitors-escape.json"
run set-layout right >/dev/null 2>&1
: >"$HYPRCTL_LOG"
out="$(run apply 2>&1)"; rc=$?
if ((rc == 0)) \
    && grep -qF 'eval hl.monitor({ output = "DP-1\"q", mode = "1920x1080@60", position = "1920x0", scale = 1 })' "$HYPRCTL_LOG"; then
    pass "apply escapes the quote in the output name"
else
    fail "apply did not escape the name (rc=$rc, log=$(cat "$HYPRCTL_LOG"))"
fi

# --- apply: DOCK_LAYOUT=ask only notifies ------------------------------------------
run set-layout ask >/dev/null 2>&1
export MONITORS_JSON="$work/monitors-dock.json"
: >"$HYPRCTL_LOG"; : >"$NOTIFY_LOG"; rm -rf -- "$BACKUP_DIR"
out="$(run apply 2>&1)"; rc=$?
if ((rc == 0)) && ! grep -qF 'eval' "$HYPRCTL_LOG" \
    && grep -qF 'monitor layout changed' "$NOTIFY_LOG" \
    && [[ $out == *"DOCK_LAYOUT=ask leaves it untouched"* ]]; then
    pass "apply with ask leaves the layout untouched and notifies"
else
    fail "apply ask wrong (rc=$rc, out=$out, notify=$(cat "$NOTIFY_LOG"))"
fi
if ! ls "$BACKUP_DIR"/monitors-*.json >/dev/null 2>&1; then
    pass "apply ask does not save a backup or touch monitors"
else
    fail "apply ask wrote a backup"
fi

# --- apply: no internal panel --------------------------------------------------------
export MONITORS_JSON="$work/monitors-external.json"
run set-layout right >/dev/null 2>&1
: >"$HYPRCTL_LOG"
out="$(run apply 2>&1)"; rc=$?
if ((rc == 0)) && [[ $out == *"no internal panel name found; treating HDMI-A-1 as primary"* ]] \
    && grep -qF 'eval hl.monitor({ output = "HDMI-A-1", mode = "2560x1440@60", position = "0x0", scale = 1 })' "$HYPRCTL_LOG"; then
    pass "apply without an internal panel promotes the only monitor"
else
    fail "apply single-external wrong (rc=$rc, out=$out)"
fi

export MONITORS_JSON="$work/monitors-two-ext-only.json"
: >"$HYPRCTL_LOG"
out="$(run apply 2>&1)"; rc=$?
if ((rc == 0)) && [[ $out == *"no internal panel detected; desktop layout left unchanged"* ]] \
    && ! grep -qF 'eval' "$HYPRCTL_LOG"; then
    pass "apply without an internal panel leaves a desktop layout unchanged"
else
    fail "apply two-externals-no-internal wrong (rc=$rc, out=$out)"
fi

# --- apply: internal only ----------------------------------------------------------------
export MONITORS_JSON="$work/monitors-internal.json"
: >"$HYPRCTL_LOG"
out="$(run apply 2>&1)"; rc=$?
if ((rc == 0)) \
    && grep -qF 'eval hl.monitor({ output = "eDP-1", mode = "1920x1080@60", position = "0x0", scale = 1 })' "$HYPRCTL_LOG" \
    && [[ $out == *"single internal panel: eDP-1"* ]]; then
    pass "apply with only the internal panel places it at the origin"
else
    fail "apply internal-only wrong (rc=$rc, out=$out)"
fi

# --- apply: invalid DOCK_LAYOUT falls back to right --------------------------------------
export MONITORS_JSON="$work/monitors-dock.json"
printf 'DOCK_LAYOUT=sideways\n' >"$LIVE_CONFIG"
: >"$HYPRCTL_LOG"
out="$(run apply 2>&1)"; rc=$?
if [[ $out == *"invalid DOCK_LAYOUT"* ]] &&
    grep -qF 'eval hl.monitor({ output = "HDMI-A-1", mode = "2560x1440@60", position = "1920x0", scale = 1 })' "$HYPRCTL_LOG"; then
    pass "an invalid DOCK_LAYOUT warns and falls back to right"
else
    fail "invalid DOCK_LAYOUT handling wrong (rc=$rc, out=$out)"
fi

# --- apply: no monitors --------------------------------------------------------------------
export MONITORS_JSON="$work/monitors-none.json"
: >"$HYPRCTL_LOG"
out="$(run apply 2>&1)"; rc=$?
if ((rc == 0)) && [[ $out == *"no monitors reported by hyprctl"* ]] \
    && ! grep -qF 'eval' "$HYPRCTL_LOG"; then
    pass "apply with no monitors warns and does nothing"
else
    fail "apply no-monitors wrong (rc=$rc, out=$out)"
fi

# --- apply --dry-run ------------------------------------------------------------------------
export MONITORS_JSON="$work/monitors-dock.json"
printf 'DOCK_LAYOUT=right\n' >"$LIVE_CONFIG"
rm -rf -- "$BACKUP_DIR"; : >"$HYPRCTL_LOG"
out="$(run apply --dry-run 2>&1)"; rc=$?
if ((rc == 0)) && [[ $out == *"[dry-run] hyprctl eval"* ]] \
    && ! grep -qF 'eval' "$HYPRCTL_LOG" \
    && ! ls "$BACKUP_DIR"/monitors-*.json >/dev/null 2>&1 \
    && [[ $out != *"applied right layout"* ]]; then
    pass "apply --dry-run prints the commands and changes nothing"
else
    fail "apply --dry-run changed state (rc=$rc, log=$(cat "$HYPRCTL_LOG"))"
fi

# --- apply: hyprctl eval failure ---------------------------------------------------------------
: >"$HYPRCTL_LOG"
export EVAL_RC=1
out="$(run apply 2>&1)"; rc=$?
unset EVAL_RC
if ((rc != 0)) && [[ $out == *"failed to apply monitor eDP-1 (1920x1080@60 at 0x0)"* ]]; then
    pass "apply reports a failed monitor eval and exits non-zero"
else
    fail "apply swallowed the eval failure (rc=$rc, out=$out)"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
