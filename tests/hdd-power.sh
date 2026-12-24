#!/usr/bin/env bash
# HDD power helper: every hdparm call sits behind validation, config records
# pick the timer, and a spinned-down disk is never probed by accident.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HELPER="$ROOT/system/hdd-power/bin/dotfiles-hdd-power"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# Fake root tree: sda rotational with a by-id link, sdb not rotational.
mkdir -p "$work/root/sys/block/sda/queue" "$work/root/sys/block/sdb/queue" \
    "$work/root/dev/disk/by-id" "$work/root/etc/dotfiles" "$work/bin"
printf '1\n' >"$work/root/sys/block/sda/queue/rotational"
printf '0\n' >"$work/root/sys/block/sdb/queue/rotational"
: >"$work/root/dev/sda"
: >"$work/root/dev/sdb"
ln -s "$work/root/dev/sda" "$work/root/dev/disk/by-id/ata_TEST_123"
cp "$ROOT/system/hdd-power/conf/hdd-power.conf" "$work/root/etc/dotfiles/hdd-power.conf"

# hdparm stub answering in the real tool's format: -C prints "<dev>: standby".
cat >"$work/bin/hdparm" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$HDPARM_LOG"
prev=""
for a in "$@"; do
    if [[ $prev == -C ]]; then printf '%s: standby\n' "$a"; fi
    prev="$a"
done
STUB
chmod +x "$work/bin/hdparm"

log="$work/hdparm.log"
helper() {
    HDD_POWER_ROOT="$work/root" HDPARM_LOG="$log" PATH="$work/bin:$PATH" \
        bash "$HELPER" "$@"
}
# A rejected call must not reach hdparm: clear the log, assert it stays empty.
expect_reject() {
    local what="$1"
    shift
    : >"$log"
    if helper "$@" >"$work/out" 2>&1; then
        fail "$what was accepted"
    elif [[ -s $log ]]; then
        fail "$what reached hdparm"
    else
        pass "$what is rejected without touching hdparm"
    fi
}

# --- apply: default record, rotational only --------------------------------
helper apply all >"$work/out" 2>&1
if grep -q -- "-B 254 -S 242 $work/root/dev/sda" "$log" && ! grep -q "sdb" "$log"; then
    pass "apply all sets the default timer on the rotational disk only"
else
    fail "apply all check: $(cat "$log")"
fi
: >"$log"

printf 'default 1 242\nata_TEST_123 0 120\n' >"$work/root/etc/dotfiles/hdd-power.conf"
helper apply all >"$work/out" 2>&1
if [[ ! -s $log ]]; then
    pass "a disabled disk is skipped by apply all"
else
    fail "disabled disk reached hdparm: $(cat "$log")"
fi

printf 'default 1 240\n' >"$work/root/etc/dotfiles/hdd-power.conf"
helper apply all >"$work/out" 2>&1
if grep -q -- "-B 254 -S 240 $work/root/dev/sda" "$log"; then
    pass "apply all follows the default record"
else
    fail "default record check: $(cat "$log")"
fi
: >"$log"

# --- status: passthrough of the stubbed state -------------------------------
out="$(helper status all 2>&1)"
if grep -q -- "-C $work/root/dev/sda" "$log" && [[ $out == *": standby"* ]]; then
    pass "status all prints the drive power state"
else
    fail "status all check: out=$out log=$(cat "$log")"
fi
: >"$log"

# --- set: atomic rewrite plus immediate apply --------------------------------
out="$(helper set ata_TEST_123 1 240 2>&1)"
if grep -q '^ata_TEST_123 1 240$' "$work/root/etc/dotfiles/hdd-power.conf" &&
    grep -q '^default 1 240$' "$work/root/etc/dotfiles/hdd-power.conf" &&
    grep -q -- "-B 254 -S 240 $work/root/dev/sda" "$log" &&
    [[ $(stat -c %a "$work/root/etc/dotfiles/hdd-power.conf") == 644 ]]; then
    pass "set rewrites the record atomically and applies it"
else
    fail "set check: conf=$(cat "$work/root/etc/dotfiles/hdd-power.conf") log=$(cat "$log")"
fi
: >"$log"

# --- set default: the global record ------------------------------------------
# sda has no record of its own, so the new default applies to it at once.
printf 'default 1 242\n' >"$work/root/etc/dotfiles/hdd-power.conf"
helper set default 1 240 >"$work/out" 2>&1
if grep -q '^default 1 240$' "$work/root/etc/dotfiles/hdd-power.conf" &&
    grep -q -- "-B 254 -S 240 $work/root/dev/sda" "$log"; then
    pass "set default rewrites the record and applies it to disks without their own entry"
else
    fail "set default check: out=$(cat "$work/out") conf=$(cat "$work/root/etc/dotfiles/hdd-power.conf") log=$(cat "$log")"
fi

# A disk with its own record keeps it and stays untouched.
printf 'default 1 242\nata_TEST_123 0 120\n' >"$work/root/etc/dotfiles/hdd-power.conf"
: >"$log"
helper set default 1 240 >"$work/out" 2>&1
if grep -q '^default 1 240$' "$work/root/etc/dotfiles/hdd-power.conf" &&
    grep -q '^ata_TEST_123 0 120$' "$work/root/etc/dotfiles/hdd-power.conf" &&
    [[ ! -s $log ]]; then
    pass "set default leaves disks with their own record untouched"
else
    fail "set default own-record check: out=$(cat "$work/out") conf=$(cat "$work/root/etc/dotfiles/hdd-power.conf") log=$(cat "$log")"
fi

# --- validation gates --------------------------------------------------------
expect_reject "an unknown subcommand" bogus
expect_reject "a by-id with a path separator" sleep ../../etc/passwd
expect_reject "a missing by-id" sleep ata_MISSING
expect_reject "an out-of-range timer" set ata_TEST_123 1 300
expect_reject "an out-of-range default timer" set default 1 300
expect_reject "a bad default enabled value" set default 2 120
expect_reject "a non-rotational device" apply /dev/sdb
expect_reject "a partition device" apply /dev/sda1

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
