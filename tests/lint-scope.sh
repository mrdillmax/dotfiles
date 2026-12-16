#!/usr/bin/env bash
# The make lint scope: every *.sh file plus any file whose FIRST line is a
# bash/sh/zsh/ksh/dash shebang gets bash -n + shellcheck; a shebang-looking
# line buried deeper in a non-.sh file does not. Run in a throwaway git
# repository with the real Makefile copied in, so a silent narrowing of the
# file set turns this test red instead of CI alone.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

# Suite convention (fish-autologin.sh, greeter.sh): a missing tool records a
# pass and skips, it does not fail the suite. make and shellcheck are what
# `make lint` itself runs; git builds the fixture repository.
for tool in make shellcheck git; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        pass "lint scope checks skipped ($tool is not installed)"
        printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
        exit 0
    fi
done

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

REPO="$work/repo"
mkdir -p "$REPO"
git -C "$REPO" init -q
git -C "$REPO" config user.email test@example.test
git -C "$REPO" config user.name test
git -C "$REPO" commit -q --allow-empty -m initial
# The lint target is self-contained (git ls-files + bash -n + shellcheck), so
# the real Makefile copied into the throwaway repository is the script under
# test. Fixtures stay untracked: the target scans untracked files too. Every
# fixture ends with a newline; the target's trailing-newline check covers the
# *.md fixture.
cp "$ROOT/Makefile" "$REPO/Makefile"

out="" rc=0
run_lint() {
    out="$(cd "$REPO" && make lint 2>&1)"
    rc=$?
}

# $1: fixture the output must name; $2: label.
expect_red() {
    if ((rc != 0)) && [[ $out == *"$1"* ]]; then
        pass "$2"
    else
        fail "$2 (expected lint to fail naming $1; rc=$rc, out: $out)"
    fi
}

expect_green() {
    if ((rc == 0)); then
        pass "$1"
    else
        fail "$1 (rc=$rc, out: $out)"
    fi
}

FIXTURES=(tool clean-tool plain.sh notes.txt app.desktop notes.md)
clean_fixtures() {
    local f
    for f in "${FIXTURES[@]}"; do rm -f "$REPO/$f"; done
}

# --- an extensionless shebang script with a shellcheck finding turns lint red
# Valid bash syntax: bash -n passes, so only shellcheck can turn this red.
# shellcheck disable=SC2016 # the single quotes keep $undefined_var literal
printf '#!/usr/bin/env bash\necho $undefined_var\n' >"$REPO/tool"
run_lint
expect_red tool "lints an extensionless script whose first line is a shell shebang"
clean_fixtures

# --- a clean extensionless script stays green ---------------------------------
printf '#!/usr/bin/env bash\necho hello\n' >"$REPO/clean-tool"
printf '# a note\n' >"$REPO/notes.md"
run_lint
expect_green "passes a clean extensionless script"
clean_fixtures

# --- a *.sh file is linted regardless of its shebang --------------------------
# No shebang at all: only the *.sh rule can pull this into the lint set.
printf 'echo "unterminated\n' >"$REPO/plain.sh"
run_lint
expect_red plain.sh "lints a *.sh file that has no shebang"
clean_fixtures

# --- a shebang-looking line off the first line stays green --------------------
# Only the first line is examined: line 2 here looks like a shell shebang and
# line 3 carries a finding, but the file is not .sh, so it is not linted.
# shellcheck disable=SC2016 # the single quotes keep $undefined_var literal
printf 'just a note\n#!/bin/bash\necho $undefined_var\n' >"$REPO/notes.txt"
run_lint
expect_green "ignores a shebang-looking line that is not the first line"
clean_fixtures

# --- a .desktop file with an xdg-open shebang is not a shell ------------------
# The first line is a shebang, but not a shell one (the carla.desktop case):
# no shell check may run on this file.
printf '#!/usr/bin/env xdg-open\n[Desktop Entry]\nType=Application\n' >"$REPO/app.desktop"
run_lint
expect_green "does not lint a .desktop file whose shebang is xdg-open"
clean_fixtures

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
