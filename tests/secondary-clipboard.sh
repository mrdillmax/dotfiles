#!/usr/bin/env bash
# The secondary clipboard buffer: copy stores the primary selection in a slot
# file, paste puts the slot back, types Ctrl+V, and drops the pasted item from
# the cliphist history.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HELPER="$ROOT/modules/hypr/.local/bin/secondary-clipboard.sh"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/home" "$work/state"

# Stubs log their invocations to one shared file so the test can assert order.
cat >"$work/bin/wl-paste" <<'STUB'
#!/bin/sh
# shellcheck disable=SC2016 # the stub keeps $QUEUE literal for run-time expansion.
printf 'wl-paste %s\n' "$*" >>"$CALLS"
content=''
if [ -f "$QUEUE" ]; then content="$(cat "$QUEUE")"; fi
[ -t 0 ] || cat >/dev/null
[ -n "$content" ] && printf '%s' "$content"
STUB
cat >"$work/bin/wl-copy" <<'STUB'
#!/bin/sh
# shellcheck disable=SC2016 # the stub keeps $CALLS literal for run-time expansion.
[ -t 0 ] || {
    data="$(cat)"
    printf 'wl-copy %s [%s]\n' "$*" "$data" >>"$CALLS"
}
STUB
cat >"$work/bin/wtype" <<'STUB'
#!/bin/sh
# shellcheck disable=SC2016 # the stub keeps $CALLS literal for run-time expansion.
printf 'wtype %s\n' "$*" >>"$CALLS"
STUB
cat >"$work/bin/cliphist" <<'STUB'
#!/bin/sh
# shellcheck disable=SC2016 # the stub keeps $CALLS and $DB literal for run-time expansion.
case "$1" in
    list) [ -t 0 ] || cat >/dev/null; cat "$DB" ;;
    delete)
        lines="$(cat)"
        printf 'cliphist delete [%s]\n' "$lines" >>"$CALLS"
        [ -n "$lines" ] && printf '%s\n' "$lines" >"$DB"
        ;;
esac
STUB
cat >"$work/bin/sleep" <<'STUB'
#!/bin/sh
# shellcheck disable=SC2016 # the stub keeps $CALLS literal for run-time expansion.
printf 'sleep %s\n' "$*" >>"$CALLS"
STUB
for stub in wl-paste wl-copy wtype cliphist sleep; do
    chmod +x "$work/bin/$stub"
done
export CALLS="$work/calls" QUEUE="$work/queue" DB="$work/db"

run() {
    HOME="$work/home" STATE_DIR="$work/state" PATH="$work/bin:$PATH" \
        "$HELPER" "$@"
}

slot="$work/state/slot"

printf 'selected text' >"$work/queue"
run copy
if [[ -f $slot ]] && [[ $(cat "$slot") == 'selected text' ]]; then
    pass "copy stores the primary selection in the slot file"
else
    fail "copy stored: $(cat "$slot" 2>/dev/null)"
fi
if grep -qx 'wl-paste --primary --no-newline' "$work/calls"; then
    pass "copy reads the primary selection without a trailing newline"
else
    fail "copy did not read the primary selection: $(cat "$work/calls")"
fi

: >"$work/calls"
printf '42\tprevious entry\n' >"$work/db"
run paste
copy_call="$(grep 'wl-copy' "$work/calls")"
if [[ $copy_call == 'wl-copy --type text/plain [selected text]' ]]; then
    pass "paste puts the slot into the clipboard"
else
    fail "paste clipboard call: $copy_call"
fi
if grep -qx 'wtype -M ctrl v -m ctrl' "$work/calls"; then
    pass "paste types Ctrl+V into the focused window"
else
    fail "paste did not type Ctrl+V: $(cat "$work/calls")"
fi
order="$(grep -n 'wl-copy\|wtype\|sleep\|cliphist delete' "$work/calls" | cut -d: -f1 | tr '\n' ' ')"
if [[ $order == '1 2 3 4 ' ]]; then
    pass "paste waits for the history watcher, then deletes the newest entry"
else
    fail "paste cleanup order: $(cat "$work/calls")"
fi
if grep -qx 'cliphist delete \[42	previous entry\]' "$work/calls"; then
    pass "paste drops the pasted item from the cliphist history"
else
    fail "paste cleanup: $(cat "$work/calls")"
fi

: >"$work/calls"
rm -f "$slot"
run paste
if [[ ! -s $work/calls ]]; then
    pass "paste with an empty slot does nothing"
else
    fail "paste ran with an empty slot: $(cat "$work/calls")"
fi

printf 'kept slot' >"$slot"
: >"$work/queue"
rm -f "$work/calls"
run copy
if [[ $(cat "$slot") == 'kept slot' ]]; then
    pass "copy with an empty selection keeps the previous slot"
else
    fail "copy overwrote the slot: $(cat "$slot" 2>/dev/null)"
fi

# Without cliphist on PATH the paste still works; only the history cleanup
# is skipped. Explicit PATH with only the stubs: the host's /usr/bin provides
# a real cliphist, which would read and delete the live history.
noclip="$work/bin-nocliphist"
mkdir -p "$noclip"
for stub in wl-paste wl-copy wtype sleep; do
    cp "$work/bin/$stub" "$noclip/$stub"
done
ln -s "$(command -v bash)" "$noclip/bash"
ln -s "$(command -v cat)" "$noclip/cat"
: >"$work/calls"
printf 'slot text' >"$slot"
HOME="$work/home" STATE_DIR="$work/state" PATH="$noclip" "$HELPER" paste
if grep -qx 'wl-copy --type text/plain \[slot text\]' "$work/calls" \
    && grep -qx 'wtype -M ctrl v -m ctrl' "$work/calls" \
    && ! grep -q 'cliphist' "$work/calls"; then
    pass "paste without cliphist still pastes and skips the cleanup"
else
    fail "paste without cliphist: $(cat "$work/calls" 2>/dev/null)"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
