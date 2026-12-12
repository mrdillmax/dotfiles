#!/usr/bin/env bash
# hooks/pre-commit: a staged text file without a final newline blocks the
# commit. The check reads the staged blob, not the working tree, so a fix on
# disk that is not staged yet does not slip through. The hook runs in a
# throwaway repository; the real one is never touched.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

REPO="$work/repo"
mkdir -p "$REPO/hooks" "$REPO/lib"
git -C "$REPO" init -q
git -C "$REPO" config user.email test@example.test
git -C "$REPO" config user.name test
git -C "$REPO" commit -q --allow-empty -m initial
# The hook resolves the repository from its own location and sources the real
# secret scanner, so both files are copied into the throwaway repository.
cp "$ROOT/hooks/pre-commit" "$REPO/hooks/pre-commit"
cp "$ROOT/lib/secrets.sh" "$REPO/lib/secrets.sh"

FIXTURE="$REPO/fixture.txt"
out="" rc=0

run_hook() {
    out="$(cd "$REPO" && bash hooks/pre-commit 2>&1)"
    rc=$?
}

clean_case() {
    git -C "$REPO" reset -q
    rm -f "$FIXTURE" "$REPO/fixture.md" "$REPO/fixture.dat"
}

# $1: fragment the block message must name; $2: label.
expect_block() {
    if ((rc != 0)) && [[ $out == *"$1"* ]]; then
        pass "$2"
    else
        fail "$2 (expected a block naming $1; rc=$rc, out: $out)"
    fi
}

expect_ok() {
    if ((rc == 0)); then
        pass "$1"
    else
        fail "$1 (rc=$rc, out: $out)"
    fi
}

# --- staged text without the final newline -----------------------------------
printf 'no newline at the end' >"$FIXTURE"
git -C "$REPO" add fixture.txt
run_hook
expect_block "fixture.txt" "blocks a staged text file without the final newline"
clean_case

# --- the rule is not limited to one extension --------------------------------
printf 'no newline either' >"$REPO/fixture.md"
git -C "$REPO" add fixture.md
run_hook
expect_block "fixture.md" "blocks a staged markdown file without the final newline"
clean_case

# --- staged text with the final newline ---------------------------------------
printf 'ends with a newline\n' >"$FIXTURE"
git -C "$REPO" add fixture.txt
run_hook
expect_ok "passes a staged file that ends with a newline"
clean_case

# --- staged blob, not the working tree: staged bad, disk fixed ----------------
printf 'staged old' >"$FIXTURE"
git -C "$REPO" add fixture.txt
printf 'staged old\nfixed on disk\n' >"$FIXTURE"
run_hook
expect_block "fixture.txt" "blocks when only the working tree has the final newline"
clean_case

# --- staged blob, not the working tree: staged good, disk broken --------------
printf 'staged fine\n' >"$FIXTURE"
git -C "$REPO" add fixture.txt
printf 'staged fine' >"$FIXTURE"
run_hook
expect_ok "passes when only the working tree misses the final newline"
clean_case

# --- binary files are skipped, as in tests/style.sh ---------------------------
{ head -c 4 /dev/zero; printf 'binary tail'; } >"$REPO/fixture.dat"
git -C "$REPO" add fixture.dat
run_hook
expect_ok "passes a binary file without the final newline"
clean_case

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
