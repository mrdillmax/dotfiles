#!/usr/bin/env bash
# Repository style: generated docs stay current, modules keep the documented
# key order, hand-written configs carry a title, scripts are kebab-case, and
# rofi picker rows keep their Nerd Font span wrapper and -markup-rows.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

# True when the first argument names one of the remaining arguments.
is_excluded() {
    local rel="$1" target
    shift
    for target in "$@"; do
        [[ $rel == "$target" ]] && return 0
    done
    return 1
}

# Files edited by hand. Generated output and third-party copies are excluded.
CONFIGS=(
    modules/hypr/.config/hypr/autostart.lua
    modules/hypr/.config/hypr/binds.lua
    modules/hypr/.config/hypr/hyprland.lua
    modules/hypr/.config/hypr/input-config.lua
    modules/hypr/.config/hypr/look-and-feel.lua
    modules/hypr/.config/hypr/window-rules.lua
    modules/hypr/.config/hypr/workspaces.lua
    modules/waybar/.config/waybar/config.jsonc
    modules/waybar/.config/waybar/style.css
    modules/hypr-float/.config/waybar/float.jsonc
    modules/rofi/.config/rofi/config.rasi
    modules/rofi/.config/rofi/launcher.rasi
    modules/rofi/.config/rofi/powermenu.rasi
    modules/idle/.config/hypr/hypridle.conf.in
    modules/idle/.config/hypr/hyprlock.conf.in
    modules/idle/.config/systemd/user/hypridle.service.in
    modules/fish/.config/fish/config.fish
    modules/matugen/.config/matugen/config.toml.in
    modules/matugen/.config/matugen/templates/hyprlock.conf
    modules/matugen/.config/matugen/templates/fastfetch.jsonc
    modules/theming/.config/gtk-3.0/gtk.css
    modules/theming/.config/gtk-4.0/gtk.css.in
    system/grub/99-dotfiles.cfg
    system/mkinitcpio/99-dotfiles.conf
    system/unbound/pi-hole.conf
    system/pihole/dotfiles-dnsmasq.conf
    system/zram/99-dotfiles.conf
)

# --- generated module table -----------------------------------------------
if "$ROOT/scripts/modules-doc.sh" --check >/dev/null 2>&1; then
    pass "docs/modules.md matches module.conf"
else
    fail "docs/modules.md is stale; run scripts/modules-doc.sh"
fi

# --- module.conf key order ------------------------------------------------
expected=(DESCRIPTION PACKAGES SERVICES REQUIRES OPTIONAL)
for conf in "$ROOT"/modules/*/module.conf; do
    name="$(basename "$(dirname "$conf")")"
    mapfile -t keys < <(sed -n 's/^\([A-Z_]*\)=.*/\1/p' "$conf")
    position=0
    order_ok=1
    for key in "${keys[@]}"; do
        [[ $key == SYMLINKS ]] && continue
        index=-1
        for i in "${!expected[@]}"; do
            [[ ${expected[$i]} == "$key" ]] && index=$i
        done
        if ((index < position)); then
            order_ok=0
            break
        fi
        position=$index
    done
    if ((order_ok)) && ((${#keys[@]} >= 4)); then
        pass "$name/module.conf keeps the documented key order"
    else
        fail "$name/module.conf keys are missing or out of order"
    fi
done

# --- headers --------------------------------------------------------------
for rel in "${CONFIGS[@]}"; do
    file="$ROOT/$rel"
    if [[ ! -r $file ]]; then
        fail "missing config: $rel"
        continue
    fi

    # fastfetch rejects comments in its JSON config, so it has no title line.
    if [[ $rel == *fastfetch.jsonc ]]; then
        pass "fastfetch.jsonc stays valid JSON (no comment header)"
    else
        first="$(head -n1 "$file")"
        if [[ $first =~ ^(\#|//|/\*|--) ]]; then
            pass "$(basename "$rel") starts with a comment"
        else
            fail "$(basename "$rel") does not start with a comment"
        fi

        if grep -q '—' <<< "$(head -n5 "$file")"; then
            pass "$(basename "$rel") title names the file"
        else
            fail "$(basename "$rel") title has no em dash"
        fi
    fi
done

# --- final newline, every text file ----------------------------------------
# Untracked files are included (the enumeration matches the Makefile lint):
# a new file must not escape the check until its first commit.
found=0
while IFS= read -r rel; do
    file="$ROOT/$rel"
    [[ -f $file ]] || continue
    # -I skips binary files; a missing newline in a binary file is not a
    # style issue.
    grep -qI . "$file" || continue
    if [[ -n $(tail -c1 "$file") ]]; then
        fail "$rel has no final newline"
        found=1
    fi
done < <(git -C "$ROOT" ls-files --cached --others --exclude-standard)
((found)) || pass "every text file ends with a newline"

# --- trailing whitespace, every text file ---------------------------------
# Vendored copies are excluded: the repo does not own them, so a cleanup
# would be lost on the next refresh from upstream (Sleek user.css is a
# third-party spicetify theme; the pihole.toml.example header states it is
# managed by pihole-FTL).
WS_EXCLUDE=(
    modules/apps/.config/spicetify/Themes/Sleek/user.css
    system/pihole/pihole.toml.example
    system/grub/themes/win-tux-dualboot-fullscreen/licenses/terminus/COPYING
)
found=0
while IFS= read -r rel; do
    file="$ROOT/$rel"
    [[ -f $file ]] || continue
    # -I skips binary files; trailing whitespace in a binary file is not a
    # style issue.
    grep -qI . "$file" || continue
    is_excluded "$rel" "${WS_EXCLUDE[@]}" && continue
    if grep -qE '[[:space:]]+$' "$file"; then
        fail "$rel has trailing whitespace"
        found=1
    fi
done < <(git -C "$ROOT" ls-files --cached --others --exclude-standard)
((found)) || pass "every text file has no trailing whitespace (vendored copies excluded)"

# --- one script per word in Ukrainian docs ---------------------------------
# A Cyrillic letter directly adjacent to an ASCII letter inside one token is
# a typo: a Latin letter typed inside a Ukrainian word (центрi). Words are
# separated by spaces, hyphens or punctuation, so the in-token adjacency is
# the signal; English terms in their own words ("Super + Space") do not match.
mixed_script_re='[\p{Cyrillic}][A-Za-z]|[A-Za-z][\p{Cyrillic}]'
found=0
while IFS= read -r rel; do
    file="$ROOT/$rel"
    [[ -f $file ]] || continue
    if hits="$(grep -nP "$mixed_script_re" "$file")"; then
        fail "$rel mixes Cyrillic and Latin letters in one word: $(head -n1 <<<"$hits")"
        found=1
    fi
done < <(git -C "$ROOT" ls-files --cached --others --exclude-standard -- '*.uk.md')
((found)) || pass "Ukrainian docs keep one script per word"

# --- script names ---------------------------------------------------------
kebab='^[a-z0-9]+(-[a-z0-9]+)*(\.[a-z0-9]+)?$'
for dir in "$ROOT"/modules/*/.local/bin "$ROOT/scripts"; do
    [[ -d $dir ]] || continue
    while IFS= read -r file; do
        base="$(basename "$file")"
        if [[ $base =~ $kebab ]]; then
            pass "$base is kebab-case"
        else
            fail "$base is not kebab-case (${file#"$ROOT"/})"
        fi
    done < <(find "$dir" -maxdepth 1 -type f | sort)
done

# --- no executables under .config ----------------------------------------
found=0
while IFS= read -r file; do
    [[ -x $file ]] || continue
    fail "executable under .config: ${file#"$ROOT"/}"
    found=1
done < <(find "$ROOT/modules" -path '*/.config/*' -type f)
((found)) || pass "no executables under .config"

# --- no redirect inside $(<file) ---------------------------------------------
# `$(<file)` reads the file directly, but only in that exact form: an extra
# word ($(<file 2>/dev/null)) drops the fast path, the substitution becomes
# an empty command with no output, and the content is lost silently. The
# check below contains the pattern it searches for, so style.sh is excluded.
# The lint enumeration's shebang rule, via a variable like
# hooks/pre-commit: an unquoted regex word loses its backslashes
# (\b becomes b), which would silently skip every extensionless script.
shell_shebang_re='^#!.*\b(bash|sh|zsh|ksh|dash)\b'
found=0
while IFS= read -r rel; do
    file="$ROOT/$rel"
    [[ -f $file ]] || continue
    [[ $rel == tests/style.sh ]] && continue
    grep -qI . "$file" || continue
    case $rel in
        *.sh) ;;
        *)
            first_line="$(head -n1 "$file" 2>/dev/null)"
            [[ $first_line =~ $shell_shebang_re ]] || continue
            ;;
    esac
    if hits="$(grep -nE '\$\(<[^)]*>' "$file")"; then
        fail "$rel redirects inside \$(<file): $(head -n1 <<<"$hits")"
        found=1
    fi
done < <(git -C "$ROOT" ls-files --cached --others --exclude-standard)
((found)) || pass "no redirect inside \$(<file) command substitutions"

# --- rofi picker rows: Nerd Font span wrapper --------------------------------
# Rofi renders Pango markup only when invoked with -markup-rows, and picker
# rows wrap key icons in a Nerd Font span so the glyphs render. Both are
# mechanical and easy to drop when a picker is written or copied, so check
# them statically (the sandbox has no rofi to run). The checks below contain
# the patterns they search for, so style.sh itself is excluded.
ROFI_STYLE_EXCLUDE=(tests/style.sh)
wrapped_icon="<span font='JetBrainsMono Nerd Font 13'>\${icon}</span>"
wrapped_call="<span font='JetBrainsMono Nerd Font 13'>\$(rofi_icon_for_key"
while IFS= read -r rel; do
    file="$ROOT/$rel"
    [[ -f $file ]] || continue
    is_excluded "$rel" "${ROFI_STYLE_EXCLUDE[@]}" && continue
    grep -q 'rofi_icon_for_key' "$file" || continue
    bad=0
    while IFS= read -r line; do
        # The assignment that fills the icon variable is not a row.
        # shellcheck disable=SC2016 # the fragments are literal source text
        [[ $line == *'icon="$(rofi_icon_for_key'* ]] && continue
        # shellcheck disable=SC2016 # the fragments are literal source text
        [[ $line == *'${icon}'* || $line == *'$(rofi_icon_for_key'* ]] || continue
        [[ $line == *"$wrapped_icon"* || $line == *"$wrapped_call"* ]] || bad=1
    done <"$file"
    if ((bad)); then
        fail "rofi icon outside the Nerd Font span: $rel"
    else
        pass "rofi picker rows keep the Nerd Font span wrapper ($rel)"
    fi
done < <(git -C "$ROOT" ls-files)

# --- rofi calls fed markup rows pass -markup-rows ---------------------------
# Only scripts that build markup rows (a <span in the source) are in scope:
# plain-text pickers do not need the flag. Join backslash continuations so a
# multi-line rofi call is one logical line; an array expansion before the
# pipe feeds the command, and without -markup-rows the spans render as
# literal text.
while IFS= read -r rel; do
    file="$ROOT/$rel"
    [[ -f $file ]] || continue
    is_excluded "$rel" "${ROFI_STYLE_EXCLUDE[@]}" && continue
    grep -q '<span' "$file" || continue
    grep -q '| rofi ' "$file" || continue
    logical=""
    checked=0
    bad=0
    while IFS= read -r line; do
        if [[ $line == *\\ ]]; then
            logical+="${line%?} "
            continue
        fi
        logical+="$line"
        # An array expansion before the pipe feeds the rofi command.
        if [[ $logical == *'[@]}"'*'| rofi '* ]]; then
            checked=$((checked + 1))
            [[ $logical == *'-markup-rows'* ]] || bad=1
        fi
        logical=""
    done <"$file"
    ((checked)) || continue
    if ((bad)); then
        fail "rofi call fed markup rows without -markup-rows: $rel"
    else
        pass "rofi calls fed markup rows pass -markup-rows ($rel)"
    fi
done < <(git -C "$ROOT" ls-files)

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
