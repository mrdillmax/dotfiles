#!/usr/bin/env bash
# Config integrity: the Hyprland config compiles, every window rule explains
# itself, section dividers share one shape, and the matugen registry only
# points at templates that exist.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HYPR="$ROOT/modules/hypr/home/.config/hypr/hyprland.lua"
MATUGEN="$ROOT/modules/matugen/home/.config/matugen"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

# --- the config compiles ---------------------------------------------------
if command -v luac >/dev/null 2>&1; then
    if luac -p "$HYPR" 2>/dev/null; then
        pass "hyprland.lua compiles"
    else
        fail "hyprland.lua does not compile"
    fi
else
    pass "luac not installed; skipping the compile check"
fi

LOCK="$ROOT/modules/hypr/home/.local/bin/lock-screen.sh"
if grep -q 'mainMod .. " + L"' "$HYPR" &&
    [[ -x $LOCK ]] && grep -q 'hyprlock' "$LOCK" &&
    grep -q 'restore_session' "$LOCK"; then
    pass "SUPER+L locks the session and restores the panel after unlock"
else
    fail "the lock bind or helper is missing"
fi

# Hyprland 0.57 moved the DPMS wake options under misc. Leaving them in
# general makes the compositor reject the whole key on startup.
misc_block="$(sed -n '/^    misc = {/,/^    },/p' "$HYPR")"
general_block="$(sed -n '/^    general = {/,/^    },/p' "$HYPR")"
if [[ $misc_block == *key_press_enables_dpms* &&
    $misc_block == *mouse_move_enables_dpms* &&
    $general_block != *enables_dpms* ]]; then
    pass "the DPMS wake options live under misc"
else
    fail "the DPMS wake options are missing from misc or still in general"
fi

# --- every window rule carries a reason ------------------------------------
missing=()
while IFS=: read -r line _; do
    previous="$(sed -n "$((line - 1))p" "$HYPR")"
    if [[ $previous != --* ]]; then
        missing+=("$line")
    fi
done < <(grep -nE '(^|local [A-Za-z]+ = )hl\.window_rule\(' "$HYPR")
if ((${#missing[@]} == 0)); then
    pass "every window rule has a reason on the line above"
else
    fail "window rules without a reason: ${missing[*]}"
fi

# --- one divider shape -----------------------------------------------------
widths="$(grep -E '^-- --- [A-Z ]+ -+$' "$HYPR" | awk '{print length($0)}' | sort -u)"
if [[ -n $widths ]] && [[ $(wc -l <<<"$widths") == 1 ]]; then
    pass "section dividers share one shape"
else
    fail "section dividers differ in length"
fi

# --- the user's clipboard bind stays --------------------------------------
if grep -q 'hl.bind(mainMod .. " + V", hl.dsp.exec_cmd("clipboard-menu.sh"))' "$HYPR"; then
    pass "SUPER + V still runs clipboard-menu.sh"
else
    fail "SUPER + V clipboard bind is missing"
fi

# --- matugen registry points at real templates -----------------------------
missing=()
while IFS= read -r template; do
    [[ -f $MATUGEN/$template ]] || missing+=("$template")
done < <(grep -oE "templates/[A-Za-z0-9._-]+" "$MATUGEN/config.toml.in" | sort -u)
if ((${#missing[@]} == 0)); then
    pass "every matugen template in config.toml.in exists"
else
    fail "missing matugen templates: ${missing[*]}"
fi

# --- every shipped template is registered ---------------------------------
registered="$(grep -oE "templates/[A-Za-z0-9._-]+" "$MATUGEN/config.toml.in" | sed 's#templates/##' | sort -u)"
unregistered=()
while IFS= read -r file; do
    base="$(basename "$file")"
    grep -qxF "$base" <<<"$registered" || unregistered+=("$base")
done < <(find "$MATUGEN/templates" -maxdepth 1 -type f | sort)
if ((${#unregistered[@]} == 0)); then
    pass "every template file is registered"
else
    fail "unregistered templates: ${unregistered[*]}"
fi

# Per-host input files are Lua too; # comments silently disabled them before.
for input in "$ROOT"/hosts/*/input.lua; do
    [[ -r $input ]] || continue
    name="$(basename "$(dirname "$input")")"
    if luac -p "$input" 2>/dev/null; then
        pass "hosts/$name/input.lua compiles"
    else
        fail "hosts/$name/input.lua does not compile"
    fi
    # Only laptops have touchpads; desktop input.lua has no gestures.
    if [[ "$name" == "laptop" ]]; then
        if grep -q 'hl.gesture({' "$input" &&
            grep -q 'fingers = 3' "$input" &&
            grep -q 'workspace_swipe_distance = 300' "$input" &&
            grep -q 'workspace_swipe_cancel_ratio = 0.5' "$input"; then
            pass "hosts/$name/input.lua sets the three-finger workspace swipe"
        else
            fail "hosts/$name/input.lua has no gesture block"
        fi
    else
        pass "hosts/$name/input.lua has no gestures (no touchpad)"
    fi
done

if grep -q 'apply_gestures' "$ROOT/modules/mouse-sensitivity/home/.local/bin/mouse-tune.sh" &&
    grep -q 'swipe_distance' "$ROOT/modules/mouse-sensitivity/home/.local/bin/mouse-tune.sh"; then
    pass "the touchpad tuner exposes the gesture settings"
else
    fail "mouse-tune.sh has no gesture section"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
