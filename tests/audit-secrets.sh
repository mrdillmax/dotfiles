#!/usr/bin/env bash
# audit's Secrets check must skip the git-ignored docs/agents/ tree (local
# agent tooling that never ships; its config references quote password-like
# defaults) but keep scanning shipped docs/: a secret pattern in a shipped
# file fails the audit.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# audit.sh resolves DOTFILES_DIR from its own location, so the test audits a
# copy under $work instead of the live repository.
repo="$work/repo"
mkdir -p "$repo/scripts" "$repo/lib" "$work/bin" "$work/home/.config" "$work/state/dotfiles"
cp "$ROOT/scripts/audit.sh" "$ROOT/scripts/check-task-files.sh" "$repo/scripts/"
cp "$ROOT/lib/common.sh" "$ROOT/lib/diag.sh" "$ROOT/lib/kernel.sh" "$ROOT/lib/secrets.sh" \
    "$repo/lib/"
: >"$repo/install.sh"
: >"$repo/Makefile"
: >"$repo/README.md"
: >"$repo/README.uk.md"

# Fixture lines are assembled at runtime: a literal secret pattern written
# here would trip the repository's own scan (tests/ is scanned). The agents
# fixture is the regression: git-ignored agent docs quoting a config default
# (docs/agents/ never ships).
mkdir -p "$repo/docs/agents/tool-docs"
printf 'Defaults: %s_%s = %s (set true when PAM falls through)\n' \
    allow_empty password false >"$repo/docs/agents/tool-docs/hypr-helpers.md"

# Stubs: nothing installed, no live Hyprland, fake passwd entry for real_home.
# shellcheck disable=SC2016 # the stub expands its own $FAKE_HOME at run time
printf '#!/bin/sh\nprintf "user:x:1000:1000::%s:/bin/bash\\n" "$FAKE_HOME"\n' \
    "$work/home" >"$work/bin/getent"
printf '#!/bin/sh\nexit 1\n' >"$work/bin/pacman"
printf '#!/bin/sh\nexit 1\n' >"$work/bin/hyprctl"
chmod +x "$work/bin"/*

run_audit() {
    AI_BOX=0 HOME="$work/home" PATH="$work/bin:$PATH" \
        FAKE_HOME="$work/home" XDG_STATE_HOME="$work/state" \
        bash "$repo/scripts/audit.sh" >"$1" 2>&1
}

# --- agent docs are skipped --------------------------------------------------
run_audit "$work/out-agents"
if grep -q 'no high-confidence secret patterns found' "$work/out-agents" &&
    ! grep -q 'possible secrets found' "$work/out-agents"; then
    pass "secret patterns in docs/agents/ do not fail the scan"
else
    fail "agent docs tripped the scan: $(grep -n 'secret' "$work/out-agents" | tr '\n' '|')"
fi

# --- shipped docs still fail --------------------------------------------------
# docs/ itself is documentation that ships in the tree; only the
# git-ignored docs/agents/ subtree is exempt.
printf '%s = "%s"\n' password 'correct-horse-battery-staple' >"$repo/docs/system.md"
run_audit "$work/out-shipped"
# The fail list must name the offending file: scan_secrets() prints
# "file:line:match", so the match carries the fixture's path.
if grep -q 'possible secrets found' "$work/out-shipped" &&
    grep -Eq 'docs/system\.md:[0-9]+:.*correct-horse-battery-staple' "$work/out-shipped"; then
    pass "a secret pattern in a shipped docs/ file fails the scan with its path"
else
    fail "shipped docs hit not reported with its path: $(grep -n 'secret' "$work/out-shipped" | tr '\n' '|')"
fi
if ! grep -q 'allow_empty_password' "$work/out-shipped"; then
    pass "the agent-docs fixture stays out of the fail list"
else
    fail "docs/agents/ leaked into the fail list"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
