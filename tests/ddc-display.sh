#!/usr/bin/env bash
# DDC/CI monitor discovery parses the --brief report: the normal one has no
# "Monitor:" line, which hides the Display tab and breaks idle dimming.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HELPER="$ROOT/modules/hypr/home/.local/bin/ddc-display.sh"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/runtime" "$work/state"
export DDC_CALLS="$work/calls"

# Real ddcutil output: "Monitor:" appears only with --brief.
cat >"$work/bin/ddcutil" <<'STUB'
#!/bin/sh
printf '%s\n' "$*" >>"$DDC_CALLS"
case "$*" in
    "detect --brief") cat "$DDC_BRIEF" ;;
    detect)
        cat "$DDC_NORMAL"
        ;;
esac
STUB
chmod +x "$work/bin/ddcutil"

cat >"$work/normal" <<'EOF'
Display 1
   I2C bus:             /dev/i2c-7
   EDID synopsis:
      Mfg id:           ACR
      Model:            Acer X243W
   VCP version:         2.1
EOF

cat >"$work/brief" <<'EOF'
Display 1
   I2C bus:             /dev/i2c-7
   Monitor:             ACR:Acer X243W:LAG040064310

Invalid display
   I2C bus:             /dev/i2c-12
   Monitor:             AUO:B160UAN06.N:

Display 2
   I2C bus:             /dev/i2c-8
   Monitor:             DEL:DELL P2411H:F8NDP11G119U
EOF

run() {
    DDC_BRIEF="$work/brief" DDC_NORMAL="$work/normal" \
        XDG_RUNTIME_DIR="$work/runtime" XDG_STATE_HOME="$work/state" \
        PATH="$work/bin:$PATH" "$HELPER" "$@"
}

if run available; then
    pass "available with monitors in the --brief report"
else
    fail "available returned false with two valid monitors"
fi

list="$(run list)"
if [[ $list == $'1\tACR:Acer X243W:LAG040064310\n2\tDEL:DELL P2411H:F8NDP11G119U' ]]; then
    pass "list names both valid monitors and skips the invalid one"
else
    fail "list output: $(printf '%q' "$list")"
fi

if grep -qx 'detect --brief' "$DDC_CALLS"; then
    pass "detection asks for the machine-readable report"
else
    fail "detection did not call ddcutil detect --brief: $(cat "$DDC_CALLS")"
fi

# The cache must survive later runs: mkdir without -p fails once the private
# directory exists, which must not disable the cache from the second run on.
: >"$DDC_CALLS"
list2="$(run list)"
if [[ $list2 == "$list" ]] && ! grep -qx 'detect --brief' "$DDC_CALLS"; then
    pass "second run serves the cached display table"
else
    fail "cache miss on second run: calls=$(cat "$DDC_CALLS")"
fi

rm -f "$work/runtime/dotfiles-ddc.d/displays"
: >"$work/brief"
if run available; then
    fail "available with an empty brief report"
else
    pass "no monitors in the report means unavailable"
fi

# available --cached answers from the session cache only, so a cold cache
# cannot stall the control center: it misses without running detection.
: >"$DDC_CALLS"
if run available --cached; then
    fail "available --cached answered with a cold cache"
else
    pass "available --cached misses on a cold cache"
fi
if [[ -s $DDC_CALLS ]]; then
    fail "available --cached ran detection on a cold cache: $(cat "$DDC_CALLS")"
else
    pass "available --cached never runs detection"
fi

# Once the cache is warm the same call answers instantly, still without ddcutil.
cat >"$work/brief" <<'EOF'
Display 1
   I2C bus:             /dev/i2c-7
   Monitor:             ACR:Acer X243W:LAG040064310
EOF
if ! run available; then
    fail "warming available failed with one monitor"
fi
: >"$DDC_CALLS"
if run available --cached; then
    pass "available --cached serves the warm cache"
else
    fail "available --cached missed the warm cache"
fi
if [[ -s $DDC_CALLS ]]; then
    fail "available --cached ran detection on a warm cache: $(cat "$DDC_CALLS")"
else
    pass "available --cached stayed off ddcutil on a warm cache"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
