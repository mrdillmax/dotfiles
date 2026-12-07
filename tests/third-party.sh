#!/usr/bin/env bash
# Vendored third-party material is recorded in THIRD_PARTY.md, and every path
# the document lists still exists in the tree.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

doc="$ROOT/THIRD_PARTY.md"

# Every tracked license file (except the repository's own root LICENSE) belongs
# to vendored material and must be recorded in THIRD_PARTY.md by its directory.
while IFS= read -r license; do
    [[ $license == LICENSE ]] && continue
    dir="$(dirname "$license")"
    if grep -qF "\`$dir/\`" "$doc" || grep -qF "\`$dir\`" "$doc"; then
        pass "$license is recorded in THIRD_PARTY.md"
    else
        fail "$license is vendored but not recorded in THIRD_PARTY.md"
    fi
done < <(git -C "$ROOT" ls-files |
    grep -iE '(^|/)(LICENSE(\.[A-Za-z0-9.+-]+)?|COPYING(\.[A-Za-z0-9.+-]+)?)$')

# Every repository path the document lists must still exist.
# shellcheck disable=SC2016 # the backticks are markdown delimiters, literal
while IFS= read -r path; do
    path="${path%/}"
    if [[ -e "$ROOT/$path" ]]; then
        pass "THIRD_PARTY.md path exists: $path"
    else
        fail "THIRD_PARTY.md lists a missing path: $path"
    fi
done < <(grep -oE '`(modules|system|assets|packages|hosts|profiles|docs|scripts|tests|migrations)/[^`]*`' \
    "$doc" | tr -d '`' | sort -u)

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
