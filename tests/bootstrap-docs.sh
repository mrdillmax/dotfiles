#!/usr/bin/env bash
# bootstrap.sh installs BASE_PACKAGES; its help text and the two install
# guides list the same packages. A package added to the array but missing
# from a list ships undocumented.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

mapfile -t base < <(sed -n 's/^BASE_PACKAGES=(\(.*\))$/\1/p' "$ROOT/bootstrap.sh" | tr ' ' '\n')
if ((${#base[@]} == 0)); then
    fail "no BASE_PACKAGES line found in bootstrap.sh"
    printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
    exit 1
fi

# The bootstrap help sentence and the bootstrap paragraph of each guide.
usage="$(sed -n '/^Bootstrap installs /p' "$ROOT/bootstrap.sh")"
en_guide="$(sed -n '/bootstrap script installs/,/yay-bin/p' "$ROOT/docs/arch-install.md" | tr '\n' ' ')"
uk_guide="$(sed -n '/Bootstrap-скрипт встановлює/,/збирає/p' "$ROOT/docs/arch-install.uk.md" | tr '\n' ' ')"

check_list() {
    local label="$1" text="$2" pkg
    local -a missing=()
    for pkg in "${base[@]}"; do
        grep -qw -- "$pkg" <<<"$text" || missing+=("$pkg")
    done
    if ((${#missing[@]} == 0)); then
        pass "$label lists every bootstrap package"
    else
        fail "$label is missing: ${missing[*]}"
    fi
}

check_list "bootstrap.sh help" "$usage"
check_list "docs/arch-install.md" "$en_guide"
check_list "docs/arch-install.uk.md" "$uk_guide"

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
