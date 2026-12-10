#!/usr/bin/env bash
# Mouse tuner behavior: reading live option values. The regression this guards
# against: `hyprctl getoption` answers two lines ("int: N" then "set: ...";
# Hyprland 0.57 src/ipc/s1/Commands.cpp), so the value is the FIRST line and
# the tuner must not read the "set:" metadata line.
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

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
