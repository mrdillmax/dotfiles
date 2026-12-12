#!/usr/bin/env bash
# brightnessctl is a panel-only tool: hosts without backlight hardware must
# neither install it (add_module_packages) nor fail on it (doctor). The gate
# is module_pkg_needs() in lib/modules.sh; the BACKLIGHT_SYSFS seam fakes the
# hardware, so the test is deterministic on every host (BAT_DIR precedent).
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/home/.config" "$work/state/dotfiles" \
    "$work/no-backlight" "$work/panel/intel_backlight"

DOTFILES_DIR="$ROOT"
# shellcheck source=lib/modules.sh
source "$ROOT/lib/modules.sh"

# --- module_pkg_needs -----------------------------------------------------------
if (BACKLIGHT_SYSFS="$work/no-backlight" module_pkg_needs brightnessctl); then
    fail "brightnessctl is required without backlight hardware"
else
    pass "brightnessctl is not required without backlight hardware"
fi

if (BACKLIGHT_SYSFS="$work/panel" module_pkg_needs brightnessctl); then
    pass "brightnessctl is required when a backlight device exists"
else
    fail "brightnessctl was dropped although a backlight device exists"
fi

if (BACKLIGHT_SYSFS="$work/no-backlight" module_pkg_needs swayosd); then
    pass "packages without a hardware gate are never dropped"
else
    fail "swayosd was dropped although it has no hardware gate"
fi

# --- add_module_packages ---------------------------------------------------------
# The harness sources the real install.sh (source-safe) so the gate runs in the
# installer's own function, not a copy of it.
cat >"$work/harness.sh" <<EOF
MODULES=(osd)
# shellcheck source=/dev/null
source "$ROOT/install.sh"
add_module_packages
printf '%s\n' "\${SELECTED_APPLICATIONS[@]}"
EOF

out="$(BACKLIGHT_SYSFS="$work/no-backlight" bash "$work/harness.sh" 2>"$work/err")"
if grep -qx 'swayosd' <<<"$out" && ! grep -qx 'brightnessctl' <<<"$out"; then
    pass "the installer queues osd's packages without brightnessctl on a backlight-less host"
else
    fail "backlight-less install queued: $(tr '\n' ' ' <<<"$out"); err: $(cat "$work/err")"
fi

out="$(BACKLIGHT_SYSFS="$work/panel" bash "$work/harness.sh" 2>>"$work/err")"
if grep -qx 'brightnessctl' <<<"$out"; then
    pass "the installer keeps brightnessctl for hosts with a backlight device"
else
    fail "backlight host lost brightnessctl: $(tr '\n' ' ' <<<"$out")"
fi

# --- doctor -----------------------------------------------------------------------
# A managed row makes doctor count osd as installed; with the seam pointing at
# an empty directory the package check must not FAIL on brightnessctl. The
# assertion holds whatever pacman reports: with the gate the pair never appears,
# without it the backlight-less host (where brightnessctl is genuinely absent)
# lists osd:brightnessctl.
ln -s "$ROOT/modules/osd/home/.config/hypr/osd.lua" "$work/home/.config/osd.lua"
printf 'link\t%s\t%s\t-\t-\n' "$work/home/.config/osd.lua" \
    "$ROOT/modules/osd/home/.config/hypr/osd.lua" >"$work/state/dotfiles/managed.tsv"

# shellcheck disable=SC2016 # the stub expands its own $FAKE_HOME
printf '#!/bin/sh\nprintf "user:x:1000:1000::%s:/bin/bash\\n" "$FAKE_HOME"\n' \
    "$work/home" >"$work/bin/getent"
chmod +x "$work/bin/getent"

PATH="$work/bin:$PATH" FAKE_HOME="$work/home" XDG_STATE_HOME="$work/state" \
    BACKLIGHT_SYSFS="$work/no-backlight" \
    bash "$ROOT/scripts/doctor.sh" --json >"$work/doc" 2>"$work/doc-err"
if grep -q 'packages for installed modules' "$work/doc"; then
    pass "doctor ran the module package check"
else
    fail "the module package check did not run: $(cat "$work/doc-err")"
fi
if ! grep -q 'osd:brightnessctl' "$work/doc"; then
    pass "doctor does not fail on osd:brightnessctl without backlight hardware"
else
    fail "doctor still fails on osd:brightnessctl without backlight hardware"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
