#!/usr/bin/env bash
# bootstrap.sh hands off to the installer with no flags and no passthrough:
# install.sh keeps only --dry-run/--help (task 111). The test runs a copy of
# bootstrap.sh inside a fake ROOT, so the real installer and the live system
# stay untouched.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

fake="$(mktemp -d)"
trap 'rm -rf "$fake"' EXIT

cp "$ROOT/bootstrap.sh" "$fake/bootstrap.sh"
mkdir -p "$fake/scripts"
# The stub installer logs its argument count: any flag forwarded through the
# handoff makes it non-zero.
# shellcheck disable=SC2016 # the stub expands $* at its own runtime
printf '#!/bin/sh\nprintf "%%s\\n" "$#" >"%s/installer-args"\n' "$fake" >"$fake/installer"
printf '#!/bin/sh\nexit 0\n' >"$fake/scripts/doctor.sh"
chmod +x "$fake/installer" "$fake/scripts/doctor.sh"
: >"$fake/arch-release"

run_bootstrap() {
    BOOTSTRAP_ARCH_RELEASE="$fake/arch-release" \
    BOOTSTRAP_INSTALLER="$fake/installer" \
        bash "$fake/bootstrap.sh" "$@"
}

# The handoff runs the installer with no arguments: no --all --yes, no
# passthrough flags.
rm -f "$fake/installer-args"
if run_bootstrap --no-packages --no-aur --skip-network --yes >"$fake/run.log" 2>&1 \
    && [[ $(cat "$fake/installer-args" 2>/dev/null) == 0 ]]; then
    pass "bootstrap hands off to the installer with no flags"
else
    fail "bootstrap handoff: args=$(cat "$fake/installer-args" 2>/dev/null) log=$(tail -1 "$fake/run.log" 2>/dev/null)"
fi

# Installer flags are no longer forwarded through "--": the option parser
# rejects them instead of dying inside install.sh.
if out="$(run_bootstrap -- --host laptop 2>&1)"; then
    fail "bootstrap accepted a -- passthrough: $out"
elif [[ $out == *"unknown option"* ]]; then
    pass "bootstrap rejects installer-flag passthrough"
else
    fail "bootstrap passthrough failed differently: $out"
fi

if out="$(run_bootstrap --help 2>&1)"; then
    if [[ $out == *"Usage: ./bootstrap.sh"* && $out != *"-- installer options"* ]]; then
        pass "bootstrap usage drops the installer-options passthrough"
    else
        fail "bootstrap usage is stale: $out"
    fi
else
    fail "bootstrap --help failed"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
