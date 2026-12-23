#!/usr/bin/env bash
# audit's Monitor portability check exempts the host preset (monitors.conf.sh),
# documentation prose (README*, docs/) and comment lines, but must still scan
# every shipped file: a monitor name outside the exemptions fails the audit.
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
: >"$repo/README.uk.md"

# Exempt fixtures: a monitor name in any of them must not fail the check.
# The tool-docs line is the regression: audit filters docs/ by full path, so
# the tracked agent-docs subtree is exempt too and a monitor name quoted
# there must not fail the check.
mkdir -p "$repo/docs/agents/tool-docs" "$repo/hosts/laptop"
# shellcheck disable=SC2016 # the backticks are fixture content, kept literal
printf '| `monitor` | open on monitor (`"1"`, `"DP-1"`) |\n' \
    >"$repo/docs/agents/tool-docs/hyprland.md"
printf 'The laptop panel is eDP-1.\n' >"$repo/docs/system.md"
printf 'External monitor: HDMI-A-1.\n' >"$repo/README.md"
printf 'MON_NAME=("eDP-1")\n' >"$repo/hosts/laptop/monitors.conf.sh"
mkdir -p "$repo/modules/comment/.config"
printf '  # example: DP-1\n' >"$repo/modules/comment/.config/comment.conf"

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

# --- clean tree: exempt paths do not fail the check --------------------------
run_audit "$work/out-clean"
if grep -q 'no hardcoded monitor names outside the host preset and docs' "$work/out-clean" &&
    ! grep -q 'hardcoded monitor names found:' "$work/out-clean"; then
    pass "docs, README, host preset and comments do not fail the check"
else
    fail "clean tree: $(grep -n 'monitor names' "$work/out-clean" | tr '\n' '|')"
fi

# --- shipped files still fail --------------------------------------------------
# Module trees are stowed wholesale, so a nested docs/ directory under a
# module ships too: the docs exemption must anchor to the top-level docs/.
mkdir -p "$repo/modules/guard/.config/app/docs"
printf 'monitor = "DP-1"\n' >"$repo/modules/guard/.config/guard.conf"
printf 'panel = "eDP-1"\n' >"$repo/modules/guard/.config/app/docs/panel.conf"
printf 'guard = "HDMI-A-1"\n' >"$repo/lib/guard-lib.sh"
run_audit "$work/out-hit"
hits="$(awk '/hardcoded monitor names found:/{f=1;next} f && /monitor names still present/{exit} f' \
    "$work/out-hit")"
for shipped in guard.conf 'app/docs/panel.conf' guard-lib.sh; do
    if grep -qF -- "$shipped" <<<"$hits"; then
        pass "a shipped-file hit is reported: $shipped"
    else
        fail "shipped hit not reported: $shipped: $(tr '\n' '|' <<<"$hits")"
    fi
done
for exempt in tool-docs 'docs/system.md' 'README.md' monitors.conf.sh comment.conf; do
    if grep -qF -- "$exempt" <<<"$hits"; then
        fail "exempt path leaked into the fail list: $exempt"
    else
        pass "exempt path absent from the fail list: $exempt"
    fi
done

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
