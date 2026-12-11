#!/usr/bin/env bash
# refresh_waybar: never stack a second instance on a survivor.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/home/.config/waybar"
: >"$work/home/.config/waybar/config.jsonc"
: >"$work/home/.config/waybar/style.css"

# The harness sources lib/install.sh and calls refresh_waybar in isolation:
# REAL_HOME points at the fake tree and every external command is stubbed.
cat >"$work/harness.sh" <<EOF
info() { printf 'info: %s\n' "\$*"; }
warn() { printf 'warn: %s\n' "\$*"; }
REAL_HOME="$work/home"
export WAYLAND_DISPLAY=wayland-0
# shellcheck source=/dev/null
source "$ROOT/lib/install.sh"
refresh_waybar
# The restart runs in a detached subshell; give it a moment.
sleep 0.3
EOF

printf '#!/bin/sh\nexit 0\n' >"$work/bin/pkill"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/waybar-started"\n' "$work" >"$work/bin/waybar"
printf '#!/bin/sh\nexec "$@"\n' >"$work/bin/setsid"
# uwsm exists on this system and would otherwise consume the launch.
# shellcheck disable=SC2016 # placeholders are for the stub, not this shell
printf '#!/bin/sh\n[ "${1:-}" = "app" ] && shift 2\nexec "$@"\n' >"$work/bin/uwsm"
chmod +x "$work/bin"/*

# --- Case 1: waybar survives the kill: no new instance may start.
cat >"$work/bin/pgrep" <<'EOF'
#!/bin/sh
# Waybar is always alive; a real pgrep prints the pid (999999 has no /proc
# entry here, so refresh_waybar sees an empty cmdline and takes the
# legacy-path branch deterministically).
[ "${1:-}" = "-x" ] && [ "${2:-}" = "waybar" ] && { printf '999999\n'; exit 0; }
exit 1
EOF
chmod +x "$work/bin/pgrep"

out="$(WORK="$work" PATH="$work/bin:$PATH" bash "$work/harness.sh" 2>&1)"
if grep -q "leaving the running instance" <<<"$out" && [[ ! -e $work/waybar-started ]]; then
    pass "surviving waybar is not stacked with a second instance"
else
    fail "survivor case: $(tr '\n' '|' <<<"$out"); started=$(cat "$work/waybar-started" 2>/dev/null)"
fi
rm -f "$work/waybar-started"

# --- Case 2: waybar dies after the kill: a fresh instance starts.
printf '1\n' >"$work/pgcounter"
cat >"$work/bin/pgrep" <<'EOF'
#!/bin/sh
# First probe: alive with a pid (legacy path detected); later probes: dead.
[ "${1:-}" = "-x" ] && [ "${2:-}" = "waybar" ] || exit 1
n=$(cat "$PGCOUNTER")
n=$((n - 1))
printf '%s' "$n" >"$PGCOUNTER"
if [ "$n" -ge 0 ]; then
    printf '999999\n'
    exit 0
fi
exit 1
EOF
chmod +x "$work/bin/pgrep"
sed -i "2i export PGCOUNTER=\"$work/pgcounter\"" "$work/harness.sh"

out="$(WORK="$work" PATH="$work/bin:$PATH" bash "$work/harness.sh" 2>&1)"
if grep -q "Waybar restarted with the managed config" <<<"$out" &&
    grep -q -- "-c $work/home/.config/waybar/config.jsonc" "$work/waybar-started" 2>/dev/null; then
    pass "dead waybar is restarted with the managed config"
else
    fail "restart case: $(tr '\n' '|' <<<"$out"); started=$(cat "$work/waybar-started" 2>/dev/null)"
fi

printf '\nwaybar-restart.sh: %d passed, %d failed\n' "$PASS" "$FAIL"
[[ $FAIL -eq 0 ]]
