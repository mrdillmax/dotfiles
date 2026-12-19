#!/usr/bin/env bash
# Package catalog defaults: Docker is gone, optional fonts stay opt-in,
# laptop defaults are marked, every row keeps all of its columns, and the
# AUR marker (column 8) is valid.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CATALOG="$ROOT/packages/catalog.tsv"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

if awk -F'\t' '$1 ~ /^(docker|docker-compose|lazydocker)$/ {found=1} END{exit !found}' "$CATALOG"; then
    fail "Docker packages are still in the catalog"
else
    pass "Docker packages are gone"
fi

row="$(awk -F'\t' '$1 == "openssh" {print $1"|"$4}' "$CATALOG")"
if [[ $row == 'openssh|no' ]]; then
    pass "openssh is optional"
else
    fail "openssh row is missing or defaulted on: ${row:-none}"
fi

for package in power-profiles-daemon brightnessctl; do
    row="$(awk -F'\t' -v name="$package" '$1 == name {print $4"|"$5}' "$CATALOG")"
    if [[ $row == 'yes|laptop' ]]; then
        pass "$package is a laptop default"
    else
        fail "$package is not a laptop default: ${row:-missing}"
    fi
done

for package in hyprlock hypridle; do
    row="$(awk -F'\t' -v name="$package" '$1 == name {print $4}' "$CATALOG")"
    if [[ $row == yes ]]; then
        pass "$package is a default"
    else
        fail "$package should be a default (${row:-missing})"
    fi
done

row="$(awk -F'\t' '$1 == "jq" {print $4"|"$5}' "$CATALOG")"
if [[ $row == 'yes|any' ]]; then
    pass "jq is a default any-host row"
else
    fail "jq row is missing or wrong: ${row:-none}"
fi

if awk -F'\t' '$1 ~ /^hypr(idle|lock|shutdown)$/ && $2 != "Hyprland" {bad=1} END{exit bad}' "$CATALOG"; then
    pass "the Session packages joined the Hyprland category"
else
    fail "hypridle/hyprlock/hyprshutdown are not in the Hyprland category"
fi

if awk -F'\t' 'BEGIN{ok=1} /^#/ || NF==0 {next} $5 != "any" && $5 != "laptop" {ok=0} END{exit !ok}' "$CATALOG"; then
    pass "host column only uses any/laptop"
else
    fail "host column has an unknown value"
fi

optional_fonts=(gnu-free-fonts ttf-croscore adwaita-fonts woff2-font-awesome)
for font in "${optional_fonts[@]}"; do
    row="$(awk -F'\t' -v name="$font" '$1 == name {print $4}' "$CATALOG")"
    if [[ $row == no ]]; then
        pass "$font is opt-in"
    else
        fail "$font defaults on (${row:-missing})"
    fi
done

required_fonts=(inter-font ttf-jetbrains-mono-nerd noto-fonts-emoji noto-fonts-cjk
    ttf-ms-fonts ttf-liberation ttf-dejavu ttf-roboto terminus-font hunspell-uk hyphen-uk)
for font in "${required_fonts[@]}"; do
    row="$(awk -F'\t' -v name="$font" '$1 == name {print $4}' "$CATALOG")"
    if [[ $row == yes ]]; then
        pass "$font stays default"
    else
        fail "$font should stay default (${row:-missing})"
    fi
done

if awk -F'\t' 'BEGIN{ok=1} /^#/ || NF==0 {next} $1=="" || $2=="" || $3=="" || $4=="" {ok=0} END{exit !ok}' "$CATALOG"; then
    pass "every catalog row has all required columns"
else
    fail "catalog has an empty required column"
fi

if awk -F'\t' 'BEGIN{ok=1} /^#/ || NF==0 {next} NF != 8 || ($8 != "yes" && $8 != "no") {ok=0} END{exit !ok}' "$CATALOG"; then
    pass "every catalog row has 8 columns and a valid aur marker"
else
    fail "a catalog row has a wrong column count or an invalid aur value"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
