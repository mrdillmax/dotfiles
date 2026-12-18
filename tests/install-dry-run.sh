#!/usr/bin/env bash
# install.sh --dry-run completes headlessly: the full path
# install_config_files -> install_packages_stage -> finish_install runs as
# [dry-run] plans and writes nothing. No other test runs the real installer
# end to end (menu.sh and bootstrap.sh stub it out), so installer edits had
# no suite cover for the headless path.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/home" "$work/tmp"

# Stubs answer in the format the real tool emits (tests/AGENTS.md). getent
# maps the fixture user to a home inside the temp tree, so a dry-run leak is
# visible and a broken DRY_RUN guard cannot touch the live home.
cat >"$work/bin/Hyprland" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$FAKE_ROOT/hyprland.log"
if [[ ${1:-} == --version-json ]]; then
    printf '{"version":"0.57.2"}\n'
fi
exit 0
EOF
cat >"$work/bin/hyprctl" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$FAKE_ROOT/hyprctl.log"
case "${1:-} ${2:-}" in
    "monitors -j") printf '[]\n' ;;
    "version -j") printf '{"version":"0.57.2"}\n' ;;
esac
exit 0
EOF
cat >"$work/bin/getent" <<'EOF'
#!/usr/bin/env bash
printf 'testuser:x:1000:1000:testuser:%s/home/testuser:/usr/bin/bash\n' "$FAKE_ROOT"
EOF
cat >"$work/bin/pacman" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$FAKE_ROOT/pacman.log"
[[ ${1:-} == -Qq ]] && exit 0
exit 1
EOF
chmod +x "$work/bin/"*

# env -i keeps the run hermetic: no live WAYLAND_DISPLAY, HOST_NAME or GPU
# profile leaks in; host and GPU detection read the read-only /sys.
rc=0
env -i \
    PATH="$work/bin:/usr/bin:/bin" \
    HOME="$work/home" \
    TMPDIR="$work/tmp" \
    USER=testuser \
    XDG_STATE_HOME="$work/state" \
    XDG_CONFIG_HOME="$work/config" \
    XDG_CACHE_HOME="$work/cache" \
    XDG_DATA_HOME="$work/data" \
    FAKE_ROOT="$work" \
    bash "$ROOT/install.sh" --dry-run </dev/null >"$work/run.log" 2>&1 || rc=$?
out="$(cat "$work/run.log")"

if ((rc == 0)); then
    pass "the headless dry run exits 0"
else
    fail "the headless dry run exits 0 (rc=$rc: $(tail -n 2 "$work/run.log" | tr '\n' '; '))"
fi

if [[ $out == *"[dry-run]"* ]]; then
    pass "the run prints its [dry-run] plan"
else
    fail "the run printed no [dry-run] plan: $(head -n 5 "$work/run.log")"
fi

if grep -q -- '--version-json' "$work/hyprland.log" 2>/dev/null; then
    pass "the Hyprland version gate ran"
else
    fail "the Hyprland version gate did not run"
fi

if grep -q -e '-Qq' "$work/pacman.log" 2>/dev/null; then
    pass "the package stage consulted the package database"
else
    fail "the package stage never consulted pacman"
fi

if [[ $out == *"Done."* ]]; then
    pass "the run finishes with Done."
else
    fail "the run did not finish: $(tail -n 3 "$work/run.log" | tr '\n' '; ')"
fi

log_file="$(sed -n 's/.*dry-run log: //p' "$work/run.log" | tail -n 1)"
if [[ -n $log_file && -f $log_file ]] && grep -q '\[dry-run\]' "$log_file"; then
    pass "the dry-run log file was written"
else
    fail "dry-run log missing or empty: '$log_file'"
fi

leaked="$(ls -A "$work/home" 2>/dev/null)"
if [[ -z $leaked ]]; then
    pass "dry-run wrote nothing into the fixture home"
else
    fail "dry-run leaked into the fixture home: $leaked"
fi

if [[ ! -e $work/state ]]; then
    pass "dry-run created no state directory"
else
    fail "dry-run created a state directory: $(find "$work/state" | head -n 5)"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
