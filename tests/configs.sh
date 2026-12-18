#!/usr/bin/env bash
# Config integrity: the Hyprland config compiles, every window rule explains
# itself, section dividers share one shape, the matugen registry only points
# at templates that exist, every rofi theme styles the box rofi -e paints, and
# input.lua gesture commands match hyprland.lua.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HYPR_DIR="$ROOT/modules/hypr/.config/hypr"
HYPR="$HYPR_DIR/hyprland.lua"
WR="$HYPR_DIR/window-rules.lua"
LOOK="$HYPR_DIR/look-and-feel.lua"
MATUGEN="$ROOT/modules/matugen/.config/matugen"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

# --- the config compiles ---------------------------------------------------
if command -v luac >/dev/null 2>&1; then
    uncompiled=()
    for file in "$HYPR_DIR"/*.lua; do
        luac -p "$file" 2>/dev/null || uncompiled+=("$(basename "$file")")
    done
    if ((${#uncompiled[@]} == 0)); then
        pass "every hypr Lua config compiles"
    else
        fail "does not compile: ${uncompiled[*]}"
    fi
else
    pass "luac not installed; skipping the compile check"
fi

# hyprland.lua is orchestration: a section file nobody loads would silently
# drop its settings, so keep every call site checked.
for section in autostart look-and-feel input-config binds workspaces window-rules; do
    if grep -q "load_section(\"$section\"" "$HYPR"; then
        pass "hyprland.lua loads $section.lua"
    else
        fail "hyprland.lua does not load $section.lua"
    fi
done

# Hyprland 0.57 moved the DPMS wake options under misc. Leaving them in
# general makes the compositor reject the whole key on startup.
misc_block="$(sed -n '/^        misc = {/,/^        },/p' "$LOOK")"
general_block="$(sed -n '/^        general = {/,/^        },/p' "$LOOK")"
if [[ $misc_block == *key_press_enables_dpms* &&
    $misc_block == *mouse_move_enables_dpms* &&
    $general_block != *enables_dpms* ]]; then
    pass "the DPMS wake options live under misc"
else
    fail "the DPMS wake options are missing from misc or still in general"
fi

# --- every window rule carries a reason ------------------------------------
# The rules live in window-rules.lua inside the section function, so the
# rule line and its reason comment may be indented.
missing=()
while IFS=: read -r line _; do
    previous="$(sed -n "$((line - 1))p" "$WR")"
    if ! [[ $previous =~ ^[[:space:]]*-- ]]; then
        missing+=("$line")
    fi
done < <(grep -nE '^[[:space:]]*(local [A-Za-z]+ = )?hl\.window_rule\(' "$WR")
if ((${#missing[@]} == 0)); then
    pass "every window rule has a reason on the line above"
else
    fail "window rules without a reason: ${missing[*]}"
fi

# --- one divider shape -----------------------------------------------------
# Every hypr config file shares one divider width, so the sections stay
# scannable across the split files.
widths="$(grep -hE '^-- --- [A-Z ]+ -+$' "$HYPR_DIR"/*.lua | awk '{print length($0)}' | sort -u)"
if [[ -n $widths ]] && [[ $(wc -l <<<"$widths") == 1 ]]; then
    pass "section dividers share one shape"
else
    fail "section dividers differ in length"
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
done

# --- gesture commands match hyprland.lua ------------------------------------
# input.lua runs via dofile, so it cannot see hyprland.lua's locals and
# repeats the terminal value for the 4-finger-up gesture; the copies must
# not drift apart.
main_val="$(sed -nE 's/^[[:space:]]*local terminal[[:space:]]*=[[:space:]]*"([^"]+)".*/\1/p' "$HYPR" | head -1)"
input_val="$(sed -nE 's/^[[:space:]]*local terminal[[:space:]]*=[[:space:]]*"([^"]+)".*/\1/p' "$ROOT/hosts/laptop/input.lua" | head -1)"
if [[ -n $main_val && $main_val == "$input_val" ]]; then
    pass "input.lua terminal matches hyprland.lua"
else
    fail "input.lua terminal drifted: hyprland.lua=$main_val input.lua=$input_val"
fi

# --- every rofi theme styles the error-message box -------------------------
# rofi 2.x fills any box without a background-color opaque white: widget_draw
# sets the source to 1,1,1 and only overrides it when the property resolves,
# and -theme drops the default theme's global `background-color: transparent`.
# A theme missing the rule therefore renders `rofi -e` dialogs as a white pill
# with washed-out text.
themes=()
while IFS= read -r theme; do
    themes+=("$theme")
done < <(find "$ROOT"/modules/*/.config/rofi -maxdepth 1 -name '*.rasi' | sort)
if ((${#themes[@]} == 0)); then
    fail "no rofi theme found under modules/*/.config/rofi"
else
    unstyled=()
    for theme in "${themes[@]}"; do
        # config.rasi only points at a theme, it styles nothing itself.
        [[ $(basename "$theme") == config.rasi ]] && continue
        block="$(sed -n '/^error-message[[:space:]]*{/,/^}/p' "$theme")"
        if [[ $block != *"background-color:"* ]]; then
            unstyled+=("$(basename "$theme")")
        fi
    done
    if ((${#unstyled[@]} == 0)); then
        pass "every rofi theme styles error-message"
    else
        fail "themes without an error-message background: ${unstyled[*]}"
    fi
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
