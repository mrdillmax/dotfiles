#!/usr/bin/env bash
# human_bytes formats sizes in every branch (GiB, MiB, KiB).
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$ROOT/modules/ram-cache/home/.local/bin/ramcache"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/home" "$work/config"
HOME="$work/home"
XDG_CONFIG_HOME="$work/config"
export HOME XDG_CONFIG_HOME

# shellcheck source=/dev/null
source "$SCRIPT"

check() {
    local bytes="$1" want="$2" got
    got="$(human_bytes "$bytes")"
    if [[ $got == "$want" ]]; then
        pass "human_bytes $bytes -> $want"
    else
        fail "human_bytes $bytes: want '$want', got '$got'"
    fi
}

check 5368709120 '5.0 GiB'    # 5 GiB
check 1610612736 '1.5 GiB'    # 1.5 GiB: keeps the decimal part
check 1073741824 '1.0 GiB'    # exactly the GiB boundary
check 536870912 '512.0 MiB'   # 512 MiB
check 1048576 '1.0 MiB'       # exactly the MiB boundary
check 2048 '2 KiB'
check 512 '0 KiB'

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
