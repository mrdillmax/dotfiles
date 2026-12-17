#!/usr/bin/env bash
# The optional greeter module locks at startup and always clears its marker.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$ROOT/modules/greeter/.local/bin/greeter.sh"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

if [[ -r $ROOT/modules/greeter/module.conf ]] && grep -qx 'OPTIONAL=1' "$ROOT/modules/greeter/module.conf"; then
    pass "greeter is an optional module"
else
    fail "greeter/module.conf missing or not optional"
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/config/dotfiles" "$work/run"
printf '#!/bin/sh\necho locked >"%s/locked"\nexit 0\n' "$work" >"$work/bin/hyprlock"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/notify"\n' "$work" >"$work/bin/notify-send"
chmod +x "$work/bin"/*
PATH="$work/bin:$PATH"
XDG_CONFIG_HOME="$work/config"
XDG_RUNTIME_DIR="$work/run"
# XDG_STATE_HOME must not leak from the host session: greeter.sh logs there
# and greeter.lua reads a live greeter.conf (ENABLED=0 would skip the lock).
XDG_STATE_HOME="$work/state"
export PATH XDG_CONFIG_HOME XDG_RUNTIME_DIR XDG_STATE_HOME
marker="$work/run/dotfiles-greeter.lock"

: >"$marker"
"$SCRIPT" >/dev/null 2>&1
if [[ -e $work/locked && ! -e $marker ]]; then
    pass "greeter locks and clears the marker after unlock"
else
    fail "greeter: locked=$([[ -e $work/locked ]] && echo yes) marker=$([[ -e $marker ]] && echo yes)"
fi

printf '#!/bin/sh\nexit 1\n' >"$work/bin/hyprlock"
chmod +x "$work/bin/hyprlock"
: >"$marker"
"$SCRIPT" >/dev/null 2>&1
if [[ ! -e $marker ]] && grep -q 'hyprlock failed' "$work/notify" 2>/dev/null; then
    pass "a failing hyprlock clears the marker and notifies"
else
    fail "failing hyprlock left the session blocked or silent"
fi

# The Lua include registers the start handler and creates the marker before
# autostart can race it.
if command -v lua >/dev/null 2>&1; then
    out="$(HOME="$work" XDG_CONFIG_HOME="$work/config" XDG_RUNTIME_DIR="$work/run" \
        GREETER_LUA="$ROOT/modules/greeter/.config/hypr/greeter.lua" lua - <<'LUA'
HOME = os.getenv("HOME")
local starts = 0
hl = {
    on = function(event) if event == "hyprland.start" then starts = starts + 1 end end,
    exec_cmd = function(cmd) print("EXEC\t" .. cmd) end,
}
dofile(os.getenv("GREETER_LUA"))
print("STARTS\t" .. starts)
LUA
)"
    if [[ $out == *$'STARTS\t1'* && -e $marker ]]; then
        pass "greeter.lua registers the start handler and writes the marker"
    else
        fail "greeter.lua: $out marker=$([[ -e $marker ]] && echo yes)"
    fi
fi

# autostart must wait for the greeter: while the marker is up, no entry may
# start; removing the marker releases the queue.
AUTOSTART="$ROOT/modules/autostart/.local/bin/autostart.sh"
autostart_home="$work/autostart-home"
mkdir -p "$autostart_home/.local/state/dotfiles" "$work/config/hypr"
cp "$ROOT/modules/greeter/.config/hypr/greeter.lua" "$work/config/hypr/greeter.lua"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/uwsm.args"\n' "$work" >"$work/bin/uwsm"
printf '#!/bin/sh\nexit 0\n' >"$work/bin/waybar"
chmod +x "$work/bin/uwsm" "$work/bin/waybar"
printf '1\twaybar\tuwsm app -- waybar\n' >"$autostart_home/.local/state/dotfiles/autostart.tsv"

rm -f "$work/uwsm.args"
: >"$marker"
timeout 15 env HOME="$autostart_home" XDG_STATE_HOME="$autostart_home/.local/state" \
    "$AUTOSTART" run >"$work/autostart.out" 2>&1 &
autostart_pid=$!
sleep 1
if [[ ! -e $work/uwsm.args ]] && kill -0 "$autostart_pid" 2>/dev/null; then
    pass "autostart waits while the greeter marker is up"
else
    fail "autostart started entries behind the greeter marker"
fi
rm -f "$marker"
released=""
for _ in {1..50}; do
    [[ -e $work/uwsm.args ]] && { released=1; break; }
    sleep 0.1
done
if [[ -n $released ]] && grep -q 'waybar' "$work/uwsm.args"; then
    pass "removing the marker releases autostart"
else
    fail "autostart stayed blocked after unlock: $(cat "$work/uwsm.args" 2>/dev/null)"
fi
wait "$autostart_pid" 2>/dev/null

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
