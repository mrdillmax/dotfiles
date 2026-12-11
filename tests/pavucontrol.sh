#!/usr/bin/env bash
# pavucontrol is the Sound mixer: hyprpwcenter is gone from the package
# lists and the GTK4 rice stays scoped to pavucontrol's own window class.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CSS="$ROOT/modules/theming/home/.config/gtk-4.0/gtk.css.in"
HYPR="$ROOT/modules/hypr/home/.config/hypr/hyprland.lua"
MODULE="$ROOT/modules/hyprtools/module.conf"
CATALOG="$ROOT/packages/catalog.tsv"
DOCS="$ROOT/docs/modules.md"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

# The rice needs pavucontrol's own toplevel class, otherwise it would restyle
# every GTK4 app.
if grep -q '^\.pavucontrol-window {' "$CSS" &&
    grep -q '^\.pavucontrol-window notebook > header > tabs > tab:checked' "$CSS" &&
    grep -q '^\.pavucontrol-window scale > trough > highlight' "$CSS"; then
    pass "pavucontrol rice is scoped to .pavucontrol-window"
else
    fail "pavucontrol rice lost its .pavucontrol-window scope"
fi

# Any selector that mentions a pavucontrol-only node must carry the class,
# so a bare `window scale` or `* scale` rule cannot slip through.
leaks="$(grep -E '(^|[[:space:],>+~])(notebook|scale|separator|combobox|dropdown)([[:space:]:>+~.,{]|$)' "$CSS" |
    grep -vE '^[[:space:]]*(/\*|\*)' |
    grep -vE '^[[:space:]]*\.pavucontrol-window([[:space:]:>+~.,{]|$)' || true)"
if [[ -z $leaks ]]; then
    pass "pavucontrol-only nodes stay scoped"
else
    fail "pavucontrol-only nodes are styled globally: $(head -n1 <<<"$leaks")"
fi

if awk '/^\.pavucontrol-window \{/ {inside=1; next}
    inside && /^}/ {inside=0}
    inside && /font-size:[[:space:]]*14px;/ {found=1}
    END {exit !found}' "$CSS"; then
    pass "pavucontrol uses the riced 14px font"
else
    fail "pavucontrol font size is missing or outside its block"
fi

active="$(grep -A4 '^\.pavucontrol-window notebook > header > tabs > tab:checked' "$CSS")"
if [[ $active == *'color: @window_bg_color;'* ]]; then
    pass "active tab text contrasts with the accent background"
else
    fail "active tab text does not use a contrasting foreground"
fi

trough="$(grep -A3 '^\.pavucontrol-window scale > trough {' "$CSS")"
if [[ $trough == *@accent_color* ]]; then
    pass "pavucontrol scale trough uses the accent"
else
    fail "pavucontrol scale trough does not use the accent"
fi

rule="$(grep -A4 'name = "audio-mixer-float"' "$HYPR")"
if [[ $rule == *'size = { 1000, 700 }'* && $rule == *pavucontrol* &&
    $rule != *hyprpwcenter* ]]; then
    pass "the mixer window rule matches pavucontrol at 1000x700"
else
    fail "the mixer window rule is missing pavucontrol or still lists hyprpwcenter"
fi

if ! grep -q 'hyprpwcenter' "$MODULE" "$CATALOG" "$DOCS"; then
    pass "hyprpwcenter is gone from the module, catalog and docs"
else
    fail "hyprpwcenter still appears in $(grep -l 'hyprpwcenter' "$MODULE" "$CATALOG" "$DOCS" | xargs -n1 basename | tr '\n' ' ')"
fi

# The theme's libadwaita.css and libadwaita-tweaks.css redefine the accent and
# background named colors; colors.css (matugen) must be imported after them so
# the system palette wins and GTK accents match waybar/rofi.
theme_imports="$(grep -n '^@import.*libadwaita-tweaks\.css' "$CSS")"
colors_import="$(grep -n '^@import url("colors\.css");' "$CSS")"
theme_line="${theme_imports%%:*}"
colors_line="${colors_import%%:*}"
if [[ -n $theme_line && -n $colors_line && $colors_line -gt $theme_line ]]; then
    pass "matugen colors.css is imported after the theme so its accent wins"
else
    fail "colors.css is not imported last; the theme accent would override matugen"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
