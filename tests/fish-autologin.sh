#!/usr/bin/env bash
# fish autologin gate: the desktop starts from tty1 only when uwsm says the
# session may start. config.fish runs at fish startup even for `fish -c`, and
# the gate is outside the interactive block, so a non-interactive run here
# exercises exactly the autologin path.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG_FISH="$ROOT/modules/fish/home/.config/fish/config.fish"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

# Suite convention (lua-binds.sh, greeter.sh): a missing interpreter records a
# pass and skips, it does not fail the suite.
if ! command -v fish >/dev/null 2>&1; then
    pass "fish autologin checks skipped (fish is not installed)"
    printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
    exit 0
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/home" "$work/xdg/fish" "$work/bin"
cp "$CONFIG_FISH" "$work/xdg/fish/config.fish"

UWSM_LOG="$work/uwsm.log"
export UWSM_LOG
cat >"$work/bin/uwsm" <<'UWSM'
#!/bin/sh
printf '%s\n' "$*" >>"$UWSM_LOG"
case "$1:$2" in
    check:may-start) exit "${UWSM_CHECK_RC:-0}" ;;
esac
exit 0
UWSM
set_tty() {
    printf '#!/bin/sh\necho %s\nprintf "called\\n" >>"%s/tty.calls"\n' "$1" "$work" \
        >"$work/bin/tty"
    chmod +x "$work/bin/tty"
}
chmod +x "$work/bin/uwsm"

run_fish() {
    env HOME="$work/home" XDG_CONFIG_HOME="$work/xdg" \
        PATH="$work/bin:$PATH" fish -c 'true' >"$work/fish.out" 2>&1
}

# tty1 + may-start: the session starts through uwsm.
set_tty /dev/tty1
rm -f "$UWSM_LOG"
run_fish
rc=$?
log="$(cat "$UWSM_LOG" 2>/dev/null)"
if ((rc == 0)) && grep -q '^check may-start$' <<<"$log" &&
    grep -q '^start hyprland-uwsm.desktop$' <<<"$log"; then
    pass "tty1 with may-start launches the desktop via uwsm"
else
    fail "autologin did not start (rc=$rc): $log / $(cat "$work/fish.out")"
fi

# may-start fails: nothing starts, and the tty is never consulted.
rm -f "$UWSM_LOG" "$work/tty.calls"
export UWSM_CHECK_RC=1
run_fish
unset UWSM_CHECK_RC
log="$(cat "$UWSM_LOG" 2>/dev/null)"
if grep -q '^check may-start$' <<<"$log" && ! grep -q '^start ' <<<"$log" &&
    [[ ! -e $work/tty.calls ]]; then
    pass "a failing may-start blocks the desktop start without consulting tty"
else
    fail "blocked gate still started the session or asked tty: $log"
fi

# may-start passes but the tty is not tty1: nothing starts.
rm -f "$UWSM_LOG" "$work/tty.calls"
set_tty /dev/tty2
run_fish
log="$(cat "$UWSM_LOG" 2>/dev/null)"
if grep -q '^check may-start$' <<<"$log" && ! grep -q '^start ' <<<"$log" &&
    [[ -e $work/tty.calls ]]; then
    pass "a non-tty1 console does not start the desktop"
else
    fail "tty2 started the session or tty was not consulted: $log"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
