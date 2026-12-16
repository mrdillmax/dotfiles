#!/usr/bin/env bash
# The brightness backend picker: the internal panel wins over DDC/CI, the
# percent is clamped to 5..100 on every path, and dim/restore keep their own
# state (a marker file for the panel, ddc-display.sh for the monitors).
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HELPER="$ROOT/modules/hypr/home/.local/bin/panel-brightness.sh"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/isobin" "$work/emptybin" "$work/state"
ln -s "$(command -v bash)" "$work/isobin/bash"
ln -s "$(command -v bash)" "$work/emptybin/bash"

# Real brightnessctl -m format (print_device in brightnessctl.c):
# "id,class,curr,percent%,max" — the script reads field 4 and strips the %.
# BRIGHT_DEVICE=no emulates a missing backlight device: no output, exit 1.
cat >"$work/bin/brightnessctl" <<'STUB'
#!/bin/sh
printf '%s\n' "$*" >>"$BRIGHT_CALLS"
if [ "$1" = -m ]; then
    if [ "${BRIGHT_DEVICE:-yes}" = yes ]; then
        printf 'intel_backlight,backlight,3570,50%%,7140\n'
        exit 0
    fi
    exit 1
fi
STUB
chmod +x "$work/bin/brightnessctl"

# Delegation stub: panel-brightness.sh drives ddc-display.sh by name, so the
# test pins the subcommand and arguments, not the DDC/CI layer itself.
cat >"$work/isobin/ddc-display.sh" <<'STUB'
#!/bin/sh
printf '%s\n' "$*" >>"$DDC_CALLS"
case "$*" in
    available) exit 0 ;;
    get*) printf '42\n' ;;
esac
STUB
chmod +x "$work/isobin/ddc-display.sh"
# The DDC-only runs need a PATH without brightnessctl: isobin holds the ddc
# stub and a bash symlink for the shebang, nothing else.
cp "$work/isobin/ddc-display.sh" "$work/bin/ddc-display.sh"

export BRIGHT_CALLS="$work/bright-calls"
export DDC_CALLS="$work/ddc-calls"

# Internal-panel runs: stubs first, system tools (awk, grep, head) after.
run_internal() {
    BRIGHT_DEVICE=yes XDG_STATE_HOME="$work/state" \
        PATH="$work/bin:/usr/bin:/bin" "$HELPER" "$@"
}

# DDC-only runs: PATH holds just the ddc stub and bash.
run_ddc() {
    XDG_STATE_HOME="$work/state" PATH="$work/isobin" "$HELPER" "$@"
}

: >"$BRIGHT_CALLS"; : >"$DDC_CALLS"

out="$(run_internal get)"
if [[ $out == 50 ]] && [[ ! -s $DDC_CALLS ]]; then
    pass "get reads the internal panel and ignores DDC/CI"
else
    fail "internal get: out=$(printf '%q' "$out") ddc=$(cat "$DDC_CALLS")"
fi

run_internal set 40
run_internal set 150
run_internal set 2
if grep -qx 'set 40%' "$BRIGHT_CALLS" &&
    grep -qx 'set 100%' "$BRIGHT_CALLS" &&
    grep -qx 'set 5%' "$BRIGHT_CALLS"; then
    pass "set passes the clamped percent to brightnessctl"
else
    fail "set calls: $(tr '\n' ' ' <"$BRIGHT_CALLS")"
fi

: >"$BRIGHT_CALLS"
run_internal dim 20
if [[ -r $work/state/dotfiles/panel-brightness-internal ]] &&
    [[ $(<"$work/state/dotfiles/panel-brightness-internal") == 50 ]] &&
    grep -qx -- '-s set 20%' "$BRIGHT_CALLS"; then
    pass "dim saves the exact level and lowers the panel"
else
    fail "dim calls: $(tr '\n' ' ' <"$BRIGHT_CALLS") marker=$(cat "$work/state/dotfiles/panel-brightness-internal" 2>/dev/null)"
fi

: >"$BRIGHT_CALLS"
run_internal restore
if grep -qx -- '-r' "$BRIGHT_CALLS" &&
    grep -qx 'set 50%' "$BRIGHT_CALLS" &&
    [[ ! -e $work/state/dotfiles/panel-brightness-internal ]]; then
    pass "restore returns to the saved level and clears the marker"
else
    fail "restore calls: $(tr '\n' ' ' <"$BRIGHT_CALLS") marker-left=$(ls "$work/state/dotfiles" 2>/dev/null)"
fi

# A backlight device that answers nothing is not an internal panel: the DDC
# path must take over even with brightnessctl installed.
: >"$BRIGHT_CALLS"; : >"$DDC_CALLS"
out="$(BRIGHT_DEVICE=no XDG_STATE_HOME="$work/state" PATH="$work/bin:/usr/bin:/bin" "$HELPER" get)"
if [[ $out == 42 ]] && grep -qx 'get 10' "$DDC_CALLS" && grep -qx -- '-m' "$BRIGHT_CALLS"; then
    pass "a device-less brightnessctl falls through to DDC/CI"
else
    fail "device-less internal: out=$(printf '%q' "$out") bright=$(cat "$BRIGHT_CALLS") ddc=$(cat "$DDC_CALLS")"
fi

: >"$DDC_CALLS"
out="$(run_ddc get)"
if [[ $out == 42 ]] && grep -qx 'get 10' "$DDC_CALLS"; then
    pass "get without a panel reads VCP 10 through ddc-display.sh"
else
    fail "ddc get: out=$(printf '%q' "$out") calls=$(cat "$DDC_CALLS")"
fi

: >"$DDC_CALLS"
run_ddc set 30
if grep -qx 'set 10 30' "$DDC_CALLS"; then
    pass "set without a panel writes VCP 10 through ddc-display.sh"
else
    fail "ddc set calls: $(cat "$DDC_CALLS")"
fi

# The clamp runs before the backend dispatch, so it must hold on the DDC
# path as well as the internal one.
: >"$DDC_CALLS"
run_ddc set 150
if grep -qx 'set 10 100' "$DDC_CALLS"; then
    pass "set clamps to 100 on the DDC/CI path too"
else
    fail "ddc clamp calls: $(cat "$DDC_CALLS")"
fi

: >"$DDC_CALLS"
run_ddc dim 20
if grep -qx 'save 10' "$DDC_CALLS" && grep -qx 'set 10 20' "$DDC_CALLS"; then
    pass "dim without a panel saves the levels before lowering"
else
    fail "ddc dim calls: $(cat "$DDC_CALLS")"
fi

: >"$DDC_CALLS"
run_ddc restore
if grep -qx 'restore 10' "$DDC_CALLS"; then
    pass "restore without a panel delegates to ddc-display.sh"
else
    fail "ddc restore calls: $(cat "$DDC_CALLS")"
fi

rc=0
out="$(XDG_STATE_HOME="$work/state" PATH="$work/emptybin" "$HELPER" get 2>/dev/null)" || rc=$?
if ((rc == 1)) && [[ -z $out ]]; then
    pass "get without any backend fails"
else
    fail "backend-less get: rc=$rc out=$(printf '%q' "$out")"
fi

rc=0
XDG_STATE_HOME="$work/state" PATH="$work/emptybin" "$HELPER" set 50 >/dev/null 2>&1 || rc=$?
if ((rc == 1)); then
    pass "set without any backend fails"
else
    fail "backend-less set: rc=$rc"
fi

rc=0
err="$(XDG_STATE_HOME="$work/state" PATH="$work/bin:/usr/bin:/bin" "$HELPER" 2>&1 >/dev/null)" || rc=$?
if ((rc == 2)) && [[ $err == usage:* ]]; then
    pass "an unknown command prints usage and exits 2"
else
    fail "usage: rc=$rc err=$(printf '%q' "$err")"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
