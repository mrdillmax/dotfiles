#!/usr/bin/env bash
# audit verifies only the units of the modules this host has installed: a unit
# whose ExecStart script belongs to a hardware-skipped module (battery-alert.sh
# on a desktop) must not fail the audit, and a managed row whose recorded file
# is gone must not count as installed.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/home/.config" "$work/state/dotfiles"

# shellcheck disable=SC2016 # the stub expands its own $FAKE_HOME
printf '#!/bin/sh\nprintf "user:x:1000:1000::%s:/bin/bash\\n" "$FAKE_HOME"\n' \
    "$work/home" >"$work/bin/getent"
# Records the verified unit files; always succeeds.
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/analyze.log"\n' "$work" \
    >"$work/bin/systemd-analyze"
# Nothing is installed: the kernel checks degrade to warn/note.
printf '#!/bin/sh\nexit 1\n' >"$work/bin/pacman"
chmod +x "$work/bin"/*

# udisks is installed (its row points at an existing file); battery has only a
# stale row whose file is gone, like a unit whose module was later deselected.
printf 'link\t%s\t%s\t-\t-\n' "$work/home/udiskie.service" \
    "$ROOT/modules/udisks/.config/systemd/user/udiskie.service" \
    >"$work/state/dotfiles/managed.tsv"
printf 'link\t%s\t%s\t-\t-\n' "$work/home/removed-unit" \
    "$ROOT/modules/battery/.local/bin/battery-alert.sh" \
    >>"$work/state/dotfiles/managed.tsv"
# idle ships a rendered template; verify must see it under a stripped name.
printf 'link\t%s\t%s\t-\t-\n' "$work/home/hypridle.service" \
    "$ROOT/modules/idle/.config/systemd/user/hypridle.service.in" \
    >>"$work/state/dotfiles/managed.tsv"
: >"$work/home/udiskie.service"
: >"$work/home/hypridle.service"

run_audit() {
    AI_BOX=0 HOME="$work/home" PATH="$work/bin:$PATH" \
        FAKE_HOME="$work/home" XDG_STATE_HOME="$work/state" \
        bash "$ROOT/scripts/audit.sh" >"$1" 2>&1
}

# --- installed modules only --------------------------------------------------------
run_audit "$work/out"
analyze="$(cat "$work/analyze.log" 2>/dev/null)"
if grep -q 'udiskie.service' <<<"$analyze"; then
    pass "the unit of an installed module is verified"
else
    fail "the installed module's unit was not verified: $(tr '\n' '|' <<<"$analyze")"
fi
if [[ $analyze != *battery-alert.service* ]]; then
    pass "the unit of a module without a live install is not verified"
else
    fail "a deselected module's unit was verified: $(tr '\n' '|' <<<"$analyze")"
fi
if [[ $analyze != *swayosd-server.service* ]]; then
    pass "units of modules absent from the state are not verified"
else
    fail "an uninstalled module's unit was verified: $(tr '\n' '|' <<<"$analyze")"
fi
if grep -q 'user units and timers verify' "$work/out"; then
    pass "the filtered verification passes"
else
    fail "the filtered verification did not pass: $(tail -n 5 "$work/out")"
fi

# The rendered template is verified under a stripped name, never as *.in.
if grep -Eq 'hypridle\.service( |$)' "$work/analyze.log"; then
    pass "the rendered template is verified under a stripped name"
else
    fail "the template never reached verify: $(cat "$work/analyze.log")"
fi
if grep -q 'hypridle\.service\.in' "$work/analyze.log"; then
    fail "verify saw the raw .in name: $(cat "$work/analyze.log")"
else
    pass "verify never sees the raw .in name"
fi

# --- no install state at all --------------------------------------------------------
rm -f "$work/state/dotfiles/managed.tsv" "$work/analyze.log"
run_audit "$work/out2"
if grep -q 'no installed modules detected' "$work/out2" && [[ ! -e $work/analyze.log ]]; then
    pass "without any install state the unit check skips itself"
else
    fail "the no-state case: $(grep -c . "$work/out2") lines; analyze=$(cat "$work/analyze.log" 2>/dev/null)"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
