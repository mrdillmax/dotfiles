#!/usr/bin/env bash
# sync.sh packages: the required list follows the installer picker's
# applicability (host + gpu columns), not a host-only inline filter.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/scripts" "$work/packages" "$work/home"

# sync.sh derives DOTFILES_DIR from its own path, so stage a minimal tree
# around a fixture catalog: the real lib files, a copied sync.sh, and the
# fixture packages/catalog.tsv. DOTFILES_SYNC_HOME keeps the live home out
# of the comparison.
cp "$ROOT/scripts/sync.sh" "$work/scripts/sync.sh"
ln -s "$ROOT/lib" "$work/lib"
{
    printf '# fixture catalog: pkg\tcategory\trole\tdefault\thost\tgpu\tdescription\n'
    printf 'fx-vim\tEditors\talt\tyes\tany\tany\talways wanted\n'
    printf 'fx-nvidia\tDrivers\talt\tyes\tany\tnvidia,hybrid\tnvidia drivers\n'
    printf 'fx-amd\tDrivers\talt\tyes\tany\tamd\tamd drivers\n'
    printf 'fx-laptop\tSystem\talt\tyes\tlaptop\tany\tlaptop tool\n'
} >"$work/packages/catalog.tsv"

# pacman stub: -Qqe lists the explicit packages (fx-vim only), -Qq answers
# whether one package is installed. Invocations are logged to prove the stub
# fired.
# shellcheck disable=SC2016 # the stub expands its own $vars at run time
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/pacman.log"\ncase "$1" in\n  -Qqe) printf "fx-vim\\n" ;;\n  -Qq) case "$2" in fx-vim) exit 0 ;; *) exit 1 ;; esac ;;\n  *) exit 0 ;;\nesac\n' "$work" >"$work/bin/pacman"
chmod +x "$work/bin/pacman"

# run_sync <host> <gpu>: run the packages comparison, capture output and rc.
out=""
rc=0
run_sync() {
    out="$(env HOST_NAME="$1" GPU_PROFILE="$2" \
        DOTFILES_SYNC_HOME="$work/home" PATH="$work/bin:$PATH" \
        bash "$work/scripts/sync.sh" packages 2>&1)"
    rc=$?
}

# The package names listed under "Required ... but not installed", sorted.
required_list() {
    printf '%s\n' "$out" \
        | awk '/^Required in packages\/catalog\.tsv but not installed/{f=1;next} f && NF {sub(/^  /,""); print}' \
        | sort
}

# --- desktop + amd: the nvidia,hybrid row must not be required ------------
run_sync desktop amd

if [[ $out == *"Packages: 1 installed explicit, 4 listed (2 required, 2 optional)"* ]]; then
    pass "amd host: only the host-agnostic and amd default rows count as required"
else
    fail "amd host: wrong summary line: $(printf '%s\n' "$out" | head -1)"
fi

req="$(required_list)"
if [[ $req == "fx-amd" ]]; then
    pass "amd host: the required-but-missing list is exactly fx-amd"
else
    fail "amd host: required-but-missing list is not exactly fx-amd (gpu or host row leaked): $(printf '%s\n' "$req" | tr '\n' ' ')"
fi

if [[ $out == *"OK installed packages are all listed in packages/catalog.tsv"* ]]; then
    pass "amd host: installed packages are all listed (pacman -Qqe stub consumed)"
else
    fail "amd host: installed packages reported as unlisted: $(printf '%s\n' "$out")"
fi

if [[ $rc == 1 ]]; then
    pass "amd host: a missing required package exits non-zero"
else
    fail "amd host: expected exit 1 with a missing required package, got $rc"
fi

if grep -q -- '-Qqe' "$work/pacman.log" && grep -q -- '-Qq fx-amd' "$work/pacman.log"; then
    pass "pacman stub fired for the required list"
else
    fail "pacman stub never answered the required check: $(cat "$work/pacman.log" 2>/dev/null)"
fi

# --- desktop + nvidia: the same row must be required again -----------------
run_sync desktop nvidia

req="$(required_list)"
if [[ $req == "fx-nvidia" ]]; then
    pass "nvidia host: the nvidia,hybrid row is required when the profile matches"
else
    fail "nvidia host: required-but-missing list is not exactly fx-nvidia: $(printf '%s\n' "$req" | tr '\n' ' ')"
fi

if [[ $out == *"Packages: 1 installed explicit, 4 listed (2 required, 2 optional)"* ]]; then
    pass "nvidia host: the gpu-specific row replaces fx-amd in the counts"
else
    fail "nvidia host: wrong summary line: $(printf '%s\n' "$out" | head -1)"
fi

# --- laptop + amd: a host-specific row applies on its own host --------------
run_sync laptop amd

req="$(required_list)"
if [[ $req == "$(printf 'fx-amd\nfx-laptop' | sort)" ]]; then
    pass "laptop host: the laptop-only row joins the required list"
else
    fail "laptop host: required-but-missing list is not exactly fx-amd + fx-laptop: $(printf '%s\n' "$req" | tr '\n' ' ')"
fi

if [[ $out == *"Packages: 1 installed explicit, 4 listed (3 required, 1 optional)"* ]]; then
    pass "laptop host: the host-specific default row counts as required"
else
    fail "laptop host: wrong summary line: $(printf '%s\n' "$out" | head -1)"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
