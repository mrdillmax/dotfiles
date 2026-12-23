#!/usr/bin/env bash
# hooks/pre-commit scenarios, in a throwaway repository; the real one is never
# touched. Coverage:
#   * a staged text file without a final newline blocks the commit — the check
#     reads the staged blob, not the working tree, so a fix on disk that is
#     not staged yet does not slip through
#   * shell-script detection: *.sh or a FIRST-line bash/sh/zsh/ksh/dash
#     shebang; shebang-looking lines elsewhere and non-shell shebangs (the
#     .desktop xdg-open case) are not shell scripts
#   * the machine-specific WARN regex: repo-relative glob and placeholder
#     paths pass; /home/<user> paths and redirects to them block off-tty
#   * the task-file layout check (scripts/check-task-files.sh) on .tasks/:
#     duplicate ids block; a valid layout and a missing .tasks/ pass
# The hook resolves the repository from its own location and sources the real
# secret scanner, so hooks/pre-commit and lib/secrets.sh are copied in.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

REPO="$work/repo"
mkdir -p "$REPO/hooks" "$REPO/lib" "$REPO/scripts"
git -C "$REPO" init -q
git -C "$REPO" config user.email test@example.test
git -C "$REPO" config user.name test
git -C "$REPO" commit -q --allow-empty -m initial
# The hook resolves the repository from its own location and sources the real
# secret scanner and task-file checker, so those files are copied into the
# throwaway repository.
cp "$ROOT/hooks/pre-commit" "$REPO/hooks/pre-commit"
cp "$ROOT/lib/secrets.sh" "$REPO/lib/secrets.sh"
cp "$ROOT/scripts/check-task-files.sh" "$REPO/scripts/check-task-files.sh"

# Suite convention (fish-autologin.sh): a missing tool records a pass and
# skips, it does not fail the suite. The block scenarios need shellcheck; the
# hook itself warns and continues without it.
HAVE_SHELLCHECK=1
command -v shellcheck >/dev/null 2>&1 || HAVE_SHELLCHECK=0

FIXTURE="$REPO/fixture.txt"
FIXTURES=(
    fixture.txt fixture.md fixture.dat
    tool clean-tool app.desktop notes.txt bad.sh
    warn-glob.txt warn-home.txt
)
out="" rc=0

run_hook() {
    out="$(cd "$REPO" && bash hooks/pre-commit 2>&1)"
    rc=$?
}

# The WARN prompt reads stdin or /dev/tty, and a suite started from a terminal
# would wait for input on either. Detach the hook into a new session with no
# controlling terminal and stdin at /dev/null, so the non-interactive branch —
# block — is the one under test. setsid may fork, so the hook's rc and output
# go to files instead of the command substitution's exit status.
run_hook_notty() {
    out="" rc=0
    local res="$work/hook-notty.out" resrc="$work/hook-notty.rc"
    rm -f "$res" "$resrc"
    # shellcheck disable=SC2016 # the wrapper expands $1-$3 at run time
    setsid -w bash -c '
        cd "$1" || exit 1
        bash hooks/pre-commit </dev/null >"$2" 2>&1
        printf "%s\n" "$?" >"$3"
    ' _ "$REPO" "$res" "$resrc" </dev/null >/dev/null 2>&1
    rc=""
    [[ -r $resrc ]] && rc="$(<"$resrc")"
    [[ -r $res ]] && out="$(<"$res")"
    [[ $rc =~ ^[0-9]+$ ]] || rc=1
}

clean_case() {
    git -C "$REPO" reset -q
    local f
    for f in "${FIXTURES[@]}"; do rm -f "$REPO/$f"; done
    rm -rf "$REPO/.tasks"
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

# --- shell-script detection ----------------------------------------------------
# The hook runs shellcheck -S error, so a block fixture is a parse error, not
# a mere warning. Every new fixture ends with a final newline: the hook blocks
# staged text files without one, or a pass scenario fails for the wrong reason.

# An extensionless script whose first line is a shell shebang is checked.
if ((HAVE_SHELLCHECK)); then
    printf '#!/usr/bin/env bash\necho "unterminated\n' >"$REPO/tool"
    git -C "$REPO" add tool
    run_hook
    expect_block "shellcheck errors in tool" "blocks an extensionless script with a first-line shell shebang"
    clean_case
else
    pass "extensionless shebang block skipped (shellcheck is not installed)"
fi

# A clean extensionless script with a shebang passes.
printf '#!/usr/bin/env bash\necho hello\n' >"$REPO/clean-tool"
git -C "$REPO" add clean-tool
run_hook
expect_ok "passes a clean extensionless script with a first-line shell shebang"
clean_case

# Non-shell staged files pass: a .desktop whose first line is an xdg-open
# shebang (the carla.desktop case) and a text file whose SECOND line looks
# like a shebang — only the first line is examined.
printf '#!/usr/bin/env xdg-open\n[Desktop Entry]\nType=Application\n' >"$REPO/app.desktop"
printf 'just a note\n#!/bin/bash\n' >"$REPO/notes.txt"
git -C "$REPO" add app.desktop notes.txt
run_hook
expect_ok "passes non-shell staged files (xdg-open shebang .desktop, shebang-looking second line)"
clean_case

# *.sh is still checked without a shebang (regression: the original rule);
# the parse error blocks on its own, independent of any shebang warning.
if ((HAVE_SHELLCHECK)); then
    printf 'echo "unterminated\n' >"$REPO/bad.sh"
    git -C "$REPO" add bad.sh
    run_hook
    expect_block "shellcheck errors in bad.sh" "blocks a *.sh file with a shellcheck error"
    clean_case
else
    pass "*.sh block skipped (shellcheck is not installed)"
fi

# --- machine-specific WARN regex ------------------------------------------------
# Repo-relative paths — a glob, a brace-expanded glob, a `<name>` placeholder
# and a plain relative path — are not machine-specific home directories: they
# must pass. The placeholder line guards the second lookbehind on its own:
# without it only the glob's `*` exemption would be covered. The brace line
# guards the first lookbehind's `}`: a `modules/{a,b}/home/...` expansion ends
# in `}` before the path, and without it that repo-relative path warns.
# run_hook_notty keeps both halves
# deterministic: with the old lookbehind the WARN prompt would wait for input
# on an interactive run.
printf 'cp f modules/*/home/.local/bin/x\n<name>/home/.local/bin/x\nmodules/hypr/home/x/\nmodules/{osd,lid}/home/.config/hypr/x.lua\n' \
    >"$REPO/warn-glob.txt"
git -C "$REPO" add warn-glob.txt
run_hook_notty
expect_ok "passes staged content with repo-relative glob, brace glob, placeholder and plain paths"
clean_case

# A redirect to /home/<user>/ must still WARN and, with no terminal to confirm
# on, block. The username is synthetic: real /home/<user> paths stay out of
# commits (root AGENTS.md hard rule 3).
printf 'sync >/home/testuser/x\n' >"$REPO/warn-home.txt"
git -C "$REPO" add warn-home.txt
run_hook_notty
expect_block "machine-specific" "blocks staged content with a /home/<user> redirect path off-tty"
clean_case

# --- task-file layout ----------------------------------------------------------
# The hook runs the layout checker on the working tree, so a duplicate id
# left by an earlier session blocks the next commit even when the task files
# themselves are not the staged change. Every earlier scenario ran with
# .tasks/ absent, which the checker passes.
mkdir -p "$REPO/.tasks"/{todo,doing,unverified,blocked,done}
printf '# Sample task\nDo the thing.\n' >"$REPO/.tasks/todo/001-sample.md"
printf '# Sample task\nDo the other thing.\n' >"$REPO/.tasks/done/002-other.md"
printf 'staged\n' >"$FIXTURE"
git -C "$REPO" add fixture.txt
run_hook
expect_ok "passes a valid .tasks/ task layout"
clean_case

mkdir -p "$REPO/.tasks"/{todo,doing,unverified,blocked,done}
printf '# Sample task\nDo the thing.\n' >"$REPO/.tasks/todo/001-sample.md"
printf '# Sample task\nDo the other thing.\n' >"$REPO/.tasks/done/001-duplicate.md"
printf 'staged\n' >"$FIXTURE"
git -C "$REPO" add fixture.txt
run_hook
expect_block "duplicate ids" "blocks duplicate task-file ids across .tasks/ folders"
clean_case

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
