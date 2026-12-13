#!/usr/bin/env bash
# Float taskbar (083): the per-window action helper against a stubbed
# hyprctl/rofi pair, the waybar config fragment's sanity, and the
# hypr-float.sh on/off start-stop wiring. Everything runs headless — no
# display, no live session.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WIN="$ROOT/modules/hypr-float/home/.local/bin/hypr-float-window.sh"
HELPER="$ROOT/modules/hypr-float/home/.local/bin/hypr-float.sh"
FLOATCFG="$ROOT/modules/hypr-float/home/.config/waybar/float.jsonc"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
mkdir -p "$work/bin" "$work/state" "$work/home" "$work/nostub"

# Armed before any check can abort: the companion pidfiles only get values in
# the wiring section below, so the cleanup reads them defensively.
cleanup() {
    local pf
    for pf in "${TB_PIDFILE:-}" "${TT_PIDFILE:-}"; do
        if [[ -n $pf && -r $pf ]]; then
            kill "$(cat "$pf")" 2>/dev/null || true
        fi
    done
    rm -rf "$work"
}
trap cleanup EXIT

# --- hypr-float-window.sh: exact dispatches against stubs ----------------------
# The helper is called by the bar's on-click-window as
# `hypr-float-window.sh {address} {button}`; the stubs log every hyprctl call
# and answer rofi from $ROFI_CHOICE (empty = user pressed Escape).
cat >"$work/bin/hyprctl" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >>"$HYPRCTL_LOG"
exit 0
EOF

cat >"$work/bin/rofi" <<'EOF'
#!/bin/sh
printf 'rofi %s\n' "$*" >>"$ROFI_LOG"
[[ -n ${ROFI_CHOICE:-} ]] && printf '%s\n' "$ROFI_CHOICE"
exit 0
EOF
chmod +x "$work/bin/hyprctl" "$work/bin/rofi"

export HOME="$work/home"
export PATH="$work/bin:$PATH"
export HYPRCTL_LOG="$work/calls"
export ROFI_LOG="$work/rofi"

run_win() { "$WIN" "$@" 2>"$work/err"; }

# Left click focuses the clicked window, addressed by address, never by focus.
: >"$HYPRCTL_LOG"
run_win 0x1a 1
rc=$?
calls="$(cat "$HYPRCTL_LOG")"
if ((rc == 0)) &&
    [[ $calls == 'dispatch hl.dsp.focus({ window = "address:0x1a" })' ]]; then
    pass "left click dispatches the focus on the clicked address"
else
    fail "left click: rc=$rc calls=[$calls] err=[$(cat "$work/err")]"
fi

# Right click + Minimize: focus first, then the 081 global (it minimizes the
# FOCUSED window); the log order proves the sequence.
: >"$HYPRCTL_LOG"
: >"$ROFI_LOG"
ROFI_CHOICE="Minimize" run_win 0x1a 3
rc=$?
mapfile -t call_lines <"$HYPRCTL_LOG"
if ((rc == 0)) && ((${#call_lines[@]} == 2)) &&
    [[ ${call_lines[0]} == 'dispatch hl.dsp.focus({ window = "address:0x1a" })' ]] &&
    [[ ${call_lines[1]} == 'eval if HYPR_FLOAT_MINIMIZE then HYPR_FLOAT_MINIMIZE() end' ]]; then
    pass "minimize focuses the window then evals the 081 global"
else
    fail "minimize: rc=$rc calls=[${call_lines[*]:-none}] err=[$(cat "$work/err")]"
fi

rofiargs="$(cat "$ROFI_LOG")"
if [[ $rofiargs == *'-dmenu'* && $rofiargs == *'launcher.rasi'* ]]; then
    pass "the menu is a rofi dmenu on the repo launcher theme"
else
    fail "rofi invocation: [$rofiargs]"
fi

# Right click + Maximize / Restore: one toggle dispatcher on the address.
: >"$HYPRCTL_LOG"
ROFI_CHOICE="Maximize / Restore" run_win 0x1a 3
calls="$(cat "$HYPRCTL_LOG")"
if [[ $calls == \
    'dispatch hl.dsp.window.fullscreen({ window = "address:0x1a", mode = "maximized", action = "toggle" })' ]]; then
    pass "maximize toggles fullscreen mode=maximized on the address"
else
    fail "maximize: calls=[$calls]"
fi

# Right click + Close.
: >"$HYPRCTL_LOG"
ROFI_CHOICE="Close" run_win 0x1a 3
calls="$(cat "$HYPRCTL_LOG")"
if [[ $calls == 'dispatch hl.dsp.window.close({ window = "address:0x1a" })' ]]; then
    pass "close dispatches window.close on the address"
else
    fail "close: calls=[$calls]"
fi

# Escape / empty menu selection: nothing is dispatched.
: >"$HYPRCTL_LOG"
ROFI_CHOICE="" run_win 0x1a 3
calls="$(cat "$HYPRCTL_LOG")"
if [[ -z $calls ]]; then
    pass "an empty menu selection dispatches nothing"
else
    fail "empty selection dispatched: [$calls]"
fi

# Middle click and unknown buttons: no action, no menu.
: >"$HYPRCTL_LOG"
: >"$ROFI_LOG"
run_win 0x1a 2
calls="$(cat "$HYPRCTL_LOG")"
roficalls="$(cat "$ROFI_LOG")"
if [[ -z $calls && -z $roficalls ]]; then
    pass "middle click is a no-op"
else
    fail "middle click acted: calls=[$calls] rofi=[$roficalls]"
fi

# Malformed addresses never reach a dispatcher (the value ends up in a Lua
# string), and a missing argument is a usage error.
: >"$HYPRCTL_LOG"
run_win '0x1a"; die' 1
rc=$?
calls="$(cat "$HYPRCTL_LOG")"
if ((rc != 0)) && [[ -z $calls ]]; then
    pass "a malformed address is rejected before any dispatch"
else
    fail "malformed address: rc=$rc calls=[$calls]"
fi
run_win 1a 1
rc=$?
calls="$(cat "$HYPRCTL_LOG")"
if ((rc != 0)) && [[ -z $calls ]]; then
    pass "an address without the 0x prefix is rejected"
else
    fail "bare address: rc=$rc calls=[$calls]"
fi

# Left click works without rofi (only the menu needs it); right click warns.
# Explicit PATH: the shebang interpreter plus the hyprctl stub, nothing else —
# the host's ~/.local/bin could provide rofi and mask the guard.
mkdir -p "$work/norofi"
ln -sf "$(command -v bash)" "$work/norofi/bash"
cp "$work/bin/hyprctl" "$work/norofi/hyprctl"
: >"$HYPRCTL_LOG"
if env -i PATH="$work/norofi" HOME="$HOME" HYPRCTL_LOG="$HYPRCTL_LOG" \
    "$WIN" 0x1a 1 2>"$work/err"; then
    calls="$(cat "$HYPRCTL_LOG")"
    if [[ $calls == 'dispatch hl.dsp.focus({ window = "address:0x1a" })' ]]; then
        pass "left click focuses even without rofi"
    else
        fail "left click without rofi: [$calls]"
    fi
else
    fail "left click failed without rofi: $(cat "$work/err")"
fi
: >"$HYPRCTL_LOG"
if env -i PATH="$work/norofi" HOME="$HOME" HYPRCTL_LOG="$HYPRCTL_LOG" \
    "$WIN" 0x1a 3 2>"$work/err"; then
    calls="$(cat "$HYPRCTL_LOG")"
    if [[ -z $calls ]] && grep -q 'rofi is not installed' "$work/err"; then
        pass "right click without rofi warns and dispatches nothing"
    else
        fail "right click without rofi: calls=[$calls] err=[$(cat "$work/err")]"
    fi
else
    fail "right click without rofi failed instead of warning"
fi

# --- float.jsonc: the fragment waybar must accept -------------------------------
# JSONC = JSON with // comments. Strip them string-aware, parse, and pin the
# keys the taskbar depends on (a typo here silently disables the whole bar).
if command -v python3 >/dev/null 2>&1; then
    py_out="$(python3 - "$FLOATCFG" <<'PY'
import json
import re
import sys

text = open(sys.argv[1]).read()
out = []
in_string = False
i = 0
while i < len(text):
    ch = text[i]
    if in_string:
        out.append(ch)
        if ch == "\\":
            i += 1
            if i < len(text):
                out.append(text[i])
        elif ch == '"':
            in_string = False
        i += 1
        continue
    if ch == '"':
        in_string = True
        out.append(ch)
        i += 1
        continue
    if text.startswith("//", i):
        while i < len(text) and text[i] != "\n":
            i += 1
        continue
    out.append(ch)
    i += 1

cfg = json.loads("".join(out))
fails = []

def check(name, cond):
    if not cond:
        fails.append(name)

check("position bottom", cfg.get("position") == "bottom")
check("modules", cfg.get("modules-left") == ["custom/start", "hyprland/workspaces"])
start = cfg.get("custom/start", {})
check("start on-click", start.get("on-click") == "rofi -show drun")
ws = cfg.get("hyprland/workspaces", {}).get("workspace-taskbar", {})
check("taskbar enabled", ws.get("enable") is True)
check("on-click-window", ws.get("on-click-window") == "hypr-float-window.sh {address} {button}")
check("ignore empty class", "^$" in ws.get("ignore-list", []))
check("unlimited icons", ws.get("max-icons") == 0)
check("active window", ws.get("update-active-window") is True)
check("window title in taskbar format",
      "{title}" in cfg.get("hyprland/workspaces", {}).get("format", "")
      or "{title}" in ws.get("format", ""))

if fails:
    print("FAIL " + "; ".join(fails))
    sys.exit(1)
print("OK")
PY
)"
    if [[ $py_out == OK ]]; then
        pass "float.jsonc parses and carries the taskbar keys"
    else
        fail "float.jsonc: $py_out"
    fi
else
    pass "python3 is not installed; float.jsonc checks skipped"
fi

# The bar is launched with the shared style sheet and the fragment, so the
# fragment must not reference a style of its own.
if grep -q 'hypr-float-window.sh {address} {button}' "$FLOATCFG"; then
    pass "the config pins the helper command with both placeholders"
else
    fail "on-click-window does not pin the helper placeholders"
fi

# --- hypr-float.sh on/off start-stop wiring --------------------------------------
cat >"$work/bin/hyprctl" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >>"$HYPRCTL_LOG"
case "$1" in
    getoption)
        case "$2" in
            general:gaps_in) printf 'int: 5\nset: true\n' ;;
            general:gaps_out) printf 'int: 7\nset: true\n' ;;
            general:border_size) printf 'int: 2\nset: true\n' ;;
            *) printf 'no such option\n' ;;
        esac
        ;;
    repl) printf '0x1\n' ;;
esac
exit 0
EOF
# Stub waybar: log the full command line, then idle so kill -0 / kill see a
# real pid. Stub titlebar likewise (on starts both companions).
cat >"$work/bin/waybar" <<'EOF'
#!/bin/sh
printf 'started %s\n' "$*" >>"$WAYBAR_LOG"
exec sleep 60
EOF
cat >"$work/bin/hypr-float-titlebar.py" <<'EOF'
#!/bin/sh
printf 'started %s\n' "$$" >>"$TB_LOG"
exec sleep 60
EOF
chmod +x "$work/bin/hyprctl" "$work/bin/waybar" "$work/bin/hypr-float-titlebar.py"

export PATH="$work/bin:$PATH"
export STATE_DIR="$work/state"
export HYPRLAND_INSTANCE_SIGNATURE="test-instance"
export WAYBAR_LOG="$work/waybar"
export TB_LOG="$work/tb"
: >"$WAYBAR_LOG"
: >"$TB_LOG"
: >"$HYPRCTL_LOG"

# The fragment lives in the repo; point the overridable paths at copies so the
# helper never writes into the repo tree.
TASKBAR_CONFIG="$work/float.jsonc"
TASKBAR_STYLE="$work/style.css"
cp "$FLOATCFG" "$TASKBAR_CONFIG"
: >"$TASKBAR_STYLE"
export TASKBAR_CONFIG TASKBAR_STYLE

TB_PIDFILE="$STATE_DIR/hypr-float-taskbar.pid"
TT_PIDFILE="$STATE_DIR/hypr-float-titlebar.pid"

out="$("$HELPER" on)"
if [[ $out == *'float taskbar started'* ]] && [[ -r $TB_PIDFILE ]]; then
    pass "on starts the float taskbar and records its pid"
else
    fail "on did not start the float taskbar: $out"
fi
# The stub runs in the background; wait for it to log its start.
for _ in $(seq 1 20); do
    [[ -s $WAYBAR_LOG ]] && break
    sleep 0.1
done
started="$(grep -c '^started ' "$WAYBAR_LOG" || true)"
if ((started == 1)) && grep -q -- "-c $TASKBAR_CONFIG -s $TASKBAR_STYLE" "$WAYBAR_LOG"; then
    pass "waybar ran once with the fragment and the shared style"
else
    fail "waybar start: started=$started log=[$(cat "$WAYBAR_LOG")]"
fi
tbpid="$(cat "$TB_PIDFILE" 2>/dev/null)"
if [[ $tbpid =~ ^[0-9]+$ ]] && kill -0 "$tbpid" 2>/dev/null; then
    pass "the recorded taskbar pid is alive"
else
    fail "the recorded taskbar pid is not alive: $tbpid"
fi

# Re-enabling (the resync path after a config reload) must not stack bars.
"$HELPER" on >/dev/null 2>&1
started="$(grep -c '^started ' "$WAYBAR_LOG" || true)"
if ((started == 1)); then
    pass "re-enabling does not stack a second taskbar"
else
    fail "re-enabling stacked bars: $started started lines"
fi

: >"$WAYBAR_LOG"
out="$("$HELPER" on --dry-run)"
if [[ $out == *'would start the float taskbar'* ]] && [[ ! -s $WAYBAR_LOG ]]; then
    pass "dry-run on only plans the taskbar"
else
    fail "dry-run on leaked a taskbar start"
fi

out="$("$HELPER" off)"
dead=0
for _ in $(seq 1 20); do
    kill -0 "$tbpid" 2>/dev/null || { dead=1; break; }
    sleep 0.1
done
if ((dead)) && [[ ! -e $TB_PIDFILE ]] && [[ $out == *'float taskbar stopped'* ]]; then
    pass "off stops the taskbar and removes the pidfile"
else
    fail "off left the taskbar running (dead=$dead out=[$out])"
fi

# A missing waybar binary is a warning, not a failure: float mode still turns
# on. Explicit PATH with only what the helper itself needs (shebang
# interpreter, the hyprctl stub, the coreutils it calls) and no waybar — the
# host's ~/.local/bin could provide the real binary and mask the guard.
for tool in bash grep sed mktemp mkdir chmod mv; do
    ln -sf "$(command -v "$tool")" "$work/nostub/$tool"
done
cp "$work/bin/hyprctl" "$work/nostub/hyprctl"
rm -f "$TB_PIDFILE"
if out="$(env -i PATH="$work/nostub" HOME="$HOME" STATE_DIR="$STATE_DIR" \
    HYPRCTL_LOG="$HYPRCTL_LOG" HYPRLAND_INSTANCE_SIGNATURE="$HYPRLAND_INSTANCE_SIGNATURE" \
    TASKBAR_CONFIG="$TASKBAR_CONFIG" TASKBAR_STYLE="$TASKBAR_STYLE" \
    "$HELPER" on 2>"$work/err-nostub")"; then
    if grep -q 'continuing without the float taskbar' "$work/err-nostub" &&
        [[ ! -e $TB_PIDFILE ]]; then
        pass "on without the waybar binary warns and continues"
    else
        fail "on without the waybar binary: $(cat "$work/err-nostub")"
    fi
else
    fail "on failed without the waybar binary"
fi

# A missing config fragment is the same graceful degradation. waybar itself
# is on PATH here (stub), only the fragment is gone.
rm -f "$TASKBAR_CONFIG"
if out="$(env -i PATH="$work/bin:$work/nostub" HOME="$HOME" STATE_DIR="$STATE_DIR" \
    HYPRCTL_LOG="$HYPRCTL_LOG" HYPRLAND_INSTANCE_SIGNATURE="$HYPRLAND_INSTANCE_SIGNATURE" \
    TASKBAR_CONFIG="$TASKBAR_CONFIG" TASKBAR_STYLE="$TASKBAR_STYLE" \
    "$HELPER" on 2>"$work/err-noconf")"; then
    if grep -q 'float taskbar files missing' "$work/err-noconf" &&
        [[ ! -e $TB_PIDFILE ]]; then
        pass "on without the config fragment warns and continues"
    else
        fail "on without the config fragment: $(cat "$work/err-noconf")"
    fi
else
    fail "on failed without the config fragment"
fi
"$HELPER" off >/dev/null 2>&1

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
