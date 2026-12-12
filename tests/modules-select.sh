#!/usr/bin/env bash
# select_modules installs every module: OPTIONAL=1 does not exclude one,
# the workspace variants install unconditionally, and only hardware that
# cannot run a module skips it (lid on desktop, battery without BAT*).
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/repo/modules"

new_module() {
    mkdir -p "$work/repo/modules/$1"
    {
        printf 'DESCRIPTION="%s"\n' "$1"
        printf 'PACKAGES=()\nSERVICES=()\nREQUIRES=()\n'
        [[ -n ${2:-} ]] && printf '%s\n' "$2"
    } >"$work/repo/modules/$1/module.conf"
}

new_module alpha
new_module beta 'OPTIONAL=1'
new_module lid
new_module battery
new_module ram-cache
new_module workspaces-split
new_module split-monitor-workspaces

# select_modules (lib/modules.sh) reads these.
HOST_NAME=""
MODULES_ARG=""
export HOST_NAME MODULES_ARG

export DOTFILES_DIR="$work/repo"
# shellcheck source=/dev/null
source "$ROOT/lib/common.sh"
# shellcheck source=/dev/null
source "$ROOT/lib/modules.sh"

# run_select HOST_NAME [MODULES_ARG]
run_select() {
    HOST_NAME="$1"
    MODULES_ARG="${2:-}"
    MODULES=()
    select_modules >"$work/select.out" 2>&1
}

has() { [[ " ${MODULES[*]:-} " == *" $1 "* ]]; }

# expect_has MODULE yes|no MESSAGE
expect_has() {
    local name="$1" want="$2" message="$3" got=no
    if has "$name"; then
        got=yes
    fi
    if [[ $got == "$want" ]]; then
        pass "$message"
    else
        fail "$message"
    fi
}

# --- desktop --------------------------------------------------------------------
run_select desktop
expect_has alpha yes "a plain module installs"
expect_has beta yes "an OPTIONAL module installs"
expect_has ram-cache yes "ram-cache installs everywhere now"
expect_has workspaces-split yes "the native workspace variant installs unconditionally"
expect_has split-monitor-workspaces yes "the plugin workspace variant installs unconditionally"
expect_has lid no "lid skips on a desktop host"
if compgen -G '/sys/class/power_supply/BAT*' >/dev/null 2>&1; then
    expect_has battery yes "battery installs when the host has a battery"
else
    expect_has battery no "battery skips without a battery"
fi

# --- laptop ----------------------------------------------------------------------
run_select laptop
expect_has lid yes "lid installs on a laptop"
expect_has ram-cache yes "ram-cache installs on a laptop too"

# --- MODULES_ARG narrows the list ---------------------------------------------------
run_select laptop 'alpha,beta'
if [[ ${MODULES[*]:-} == "alpha beta" ]]; then
    pass "MODULES_ARG installs exactly the requested modules"
else
    fail "MODULES_ARG selection: ${MODULES[*]:-}"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
