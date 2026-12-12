#!/usr/bin/env bash
# Units of deselected modules are stale: their scripts are not installed, so
# the unit cannot start. install removes the repo symlinks (backup first,
# disable, reload); a byte-identical plain copy is reported, never deleted;
# anything the installer did not link is left alone.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/home/.config/systemd/user" "$work/backup"

# The harness sources the libs around lib/install.sh (the waybar-restart
# pattern): REAL_HOME points at the fake tree, MODULES at the selection.
cat >"$work/harness.sh" <<EOF
DOTFILES_DIR="$ROOT"
REAL_HOME="$work/home"
BACKUP_DIR="$work/backup"
DRY_RUN="\${DRY_RUN:-0}"
MODULES_ARG="\${MODULES_ARG:-}"
IFS=, read -r -a MODULES <<<"\${MODULES_ENV:-}"
# shellcheck source=lib/common.sh
source "$ROOT/lib/common.sh"
# shellcheck source=lib/install.sh
source "$ROOT/lib/install.sh"
cleanup_deselected_module_units
EOF

printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/systemctl.log"\n' "$work" \
    >"$work/bin/systemctl"
chmod +x "$work/bin/systemctl"

UNIT_REPO="$ROOT/modules/battery/home/.config/systemd/user/battery-alert.service"
UNIT_LINK="$work/home/.config/systemd/user/battery-alert.service"

run_cleanup() { # run_cleanup MODULES_CSV DRY_RUN [MODULES_ARG]
    : >"$work/systemctl.log"
    out="$(PATH="$work/bin:$PATH" MODULES_ENV="$1" DRY_RUN="$2" \
        MODULES_ARG="${3:-}" bash "$work/harness.sh" 2>&1)"
}

# --- stale symlink of a deselected module ------------------------------------------
ln -s "$UNIT_REPO" "$UNIT_LINK"
run_cleanup hypr 0
if [[ ! -e $UNIT_LINK && ! -L $UNIT_LINK ]]; then
    pass "the stale unit symlink of a deselected module is removed"
else
    fail "the stale unit symlink survived: $(ls -la "$UNIT_LINK" 2>&1)"
fi
if grep -q -- '--user disable --now battery-alert.service' "$work/systemctl.log" &&
    grep -q -- '--user daemon-reload' "$work/systemctl.log"; then
    pass "the removed unit is disabled and systemd is reloaded"
else
    fail "systemctl was not told about the removal: $(tr '\n' '|' <"$work/systemctl.log")"
fi
if [[ -e $work/backup/.config/systemd/user/battery-alert.service ]] &&
    grep -q 'removed stale unit of deselected module battery' <<<"$out"; then
    pass "the removal is backed up and reported"
else
    fail "no backup or report for the removal: backup=$(ls "$work/backup" 2>&1); out=$(tr '\n' '|' <<<"$out")"
fi

# --- selected module keeps its unit --------------------------------------------------
ln -s "$UNIT_REPO" "$UNIT_LINK"
run_cleanup "hypr,battery" 0
if [[ -L $UNIT_LINK ]]; then
    pass "the unit of a selected module is kept"
else
    fail "the selected module's unit was removed"
fi

# --- byte-identical plain copy: reported, never deleted ------------------------------
rm -f "$UNIT_LINK"
cp "$UNIT_REPO" "$UNIT_LINK"
run_cleanup hypr 0
if [[ -f $UNIT_LINK && ! -L $UNIT_LINK ]] &&
    grep -q 'stale copy of the deselected module battery unit' <<<"$out" &&
    ! grep -q -- 'disable --now battery-alert.service' "$work/systemctl.log"; then
    pass "a plain copy is reported for manual removal, not deleted"
else
    fail "the plain-copy case: exists=$([[ -f $UNIT_LINK ]] && echo yes || echo no); out=$(tr '\n' '|' <<<"$out")"
fi

# --- dry run changes nothing -----------------------------------------------------------
rm -f "$UNIT_LINK"
ln -s "$UNIT_REPO" "$UNIT_LINK"
run_cleanup hypr 1
if [[ -L $UNIT_LINK ]] && grep -q '\[dry-run\] rm -f' <<<"$out"; then
    pass "the dry run only prints the removal"
else
    fail "the dry run touched the unit: link=$(ls -la "$UNIT_LINK" 2>&1)"
fi

# --- a narrowed run (MODULES_ARG) prunes nothing -----------------------------------------
# The cursor menu action narrows MODULES_ARG; other modules stay installed, so
# their units must survive the run.
rm -f "$UNIT_LINK"
ln -s "$UNIT_REPO" "$UNIT_LINK"
run_cleanup cursor 0 cursor
if [[ -L $UNIT_LINK ]] && ! grep -q 'removed stale unit' <<<"$out"; then
    pass "a narrowed run leaves the other modules' units alone"
else
    fail "the narrowed run pruned a unit: link=$(ls -la "$UNIT_LINK" 2>&1); out=$(tr '\n' '|' <<<"$out")"
fi
rm -f "$UNIT_LINK"

# --- a unit the installer never linked is untouched --------------------------------------
printf '[Unit]\nDescription=my own unit\n' >"$work/home/.config/systemd/user/myown.service"
run_cleanup hypr 0
if [[ -f $work/home/.config/systemd/user/myown.service ]] &&
    ! grep -q 'myown.service' <<<"$out"; then
    pass "a user unit outside the repository is untouched"
else
    fail "the user unit was touched: $(tr '\n' '|' <<<"$out")"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
