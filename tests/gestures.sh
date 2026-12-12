#!/usr/bin/env bash
# Per-host input.lua files pass through the real Hyprland binary:
# --verify-config parses the config and reports errors luac cannot see
# (invalid gesture directions, bad hl.* fields). Skips where Hyprland is
# not installed.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

if ! command -v Hyprland >/dev/null 2>&1; then
    pass "Hyprland is not installed; config verification skipped"
    printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
    exit 0
fi

work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT

mkdir -p "$work/home/.config/hypr"
# The wrapper stands in for hyprland.lua and dofile's the input file the
# same way; no pcall, so a runtime error in input.lua fails the check too.
printf 'dofile(os.getenv("HOME") .. "/.config/hypr/input.lua")\n' \
    >"$work/home/.config/hypr/hyprland.lua"

for input in "$ROOT"/hosts/*/input.lua; do
    [[ -r $input ]] || continue
    name="$(basename "$(dirname "$input")")"
    cp -- "$input" "$work/home/.config/hypr/input.lua"
    # Strip Hyprland's ANSI colors so the FAIL line stays readable.
    if out="$(HOME="$work/home" XDG_CONFIG_HOME="$work/home/.config" \
        Hyprland --verify-config 2>&1 |
        sed -r 's/\x1b\[[0-9;]*m//g')"; then
        pass "hosts/$name/input.lua passes Hyprland config parsing"
    else
        err="$(grep -m1 'input\.lua' <<<"$out" || true)"
        [[ -n $err ]] || err="$(tail -1 <<<"$out")"
        fail "hosts/$name/input.lua: $err"
    fi
done

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
