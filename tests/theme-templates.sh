#!/usr/bin/env bash
# hyprlock and fastfetch follow the generated palette. The checks render the
# templates with stand-in colours and validate the result.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TPL="$ROOT/modules/matugen/home/.config/matugen/templates"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

render() {
    sed -E 's/\{\{colors\.[a-z0-9_]+\.default\.hex_stripped\}\}/112233/g; s/\{\{colors\.[a-z0-9_]+\.default\.hex\}\}/#112233/g' "$1"
}

for tpl in hyprlock.conf hyprtoolkit.conf fastfetch.jsonc; do
    if [[ -r $TPL/$tpl ]]; then
        pass "$tpl template exists"
    else
        fail "missing template: $tpl"
        continue
    fi

    count="$(grep -o '{{colors\.' "$TPL/$tpl" | wc -l)"
    if ((count >= 3)); then
        pass "$tpl uses the palette ($count placeholders)"
    else
        fail "$tpl has too few palette placeholders ($count)"
    fi
done

# Registration of each template in config.toml.in is checked by configs.sh
# (registry <-> templates both directions); here the templates are rendered.

if [[ -r $TPL/fastfetch.jsonc ]]; then
    rendered="$(render "$TPL/fastfetch.jsonc" | sed 's#^[[:space:]]*//.*$##')"
    if printf '%s\n' "$rendered" | jq empty >/dev/null 2>&1; then
        pass "rendered fastfetch config is valid JSON"
    else
        fail "rendered fastfetch config is not valid JSON"
    fi
fi

if [[ -r $TPL/hyprlock.conf ]]; then
    if grep -q 'rgb(112233)' <<< "$(render "$TPL/hyprlock.conf")"; then
        pass "hyprlock colours render to rgb() syntax"
    else
        fail "hyprlock colours are not in rgb() syntax"
    fi
fi

if [[ -r $TPL/hyprtoolkit.conf ]]; then
    if grep -q '0xFF112233' <<< "$(render "$TPL/hyprtoolkit.conf")"; then
        pass "hyprtoolkit colours render to 0xFF syntax"
    else
        fail "hyprtoolkit colours are not in 0xFF syntax"
    fi
    if grep -q '^icon_theme = ' "$TPL/hyprtoolkit.conf"; then
        pass "hyprtoolkit sets an icon theme"
    else
        fail "hyprtoolkit does not set an icon theme"
    fi
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
