#!/usr/bin/env bash
# Boot and swap settings are drop-ins, never replacements of pacman-owned
# files. Validation must reject a broken file so the installer can roll back.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

# shellcheck source=/dev/null
DOTFILES_DIR="$ROOT"
export DOTFILES_DIR
source "$ROOT/lib/system.sh"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

map_for() {
    local gpu="$1"
    DOTFILES_DIR="$ROOT" GPU_PROFILE="$gpu" DRY_RUN=1 bash -c '
        unset UNBOUND_PI_HOLE_CONF
        SYSTEM_COMPONENTS=()
        source "$DOTFILES_DIR/lib/system.sh"
        system_file_map
    ' 2>&1
}

nvidia_map="$(map_for nvidia)"
for dst in \
    /etc/default/grub.d/99-dotfiles.cfg \
    /etc/mkinitcpio.conf.d/99-dotfiles.conf \
    /etc/systemd/zram-generator.conf.d/99-dotfiles.conf; do
    if grep -q "$dst" <<<"$nvidia_map"; then
        pass "nvidia profile installs $dst"
    else
        fail "nvidia profile misses $dst"
    fi
done

if grep -Eq '/etc/default/grub[[:space:]]|/etc/mkinitcpio\.conf[[:space:]]|/etc/systemd/zram-generator\.conf[[:space:]]' <<<"$nvidia_map"; then
    fail "map still replaces a pacman-owned file"
else
    pass "map never replaces grub, mkinitcpio or zram-generator directly"
fi

amd_map="$(map_for amd)"
if grep -q '/etc/default/grub.d/' <<<"$amd_map" || grep -q '/etc/mkinitcpio.conf.d/' <<<"$amd_map"; then
    fail "non-NVIDIA profile installs NVIDIA boot settings"
else
    pass "non-NVIDIA profile skips the boot drop-ins"
fi
if grep -q '/etc/systemd/zram-generator.conf.d/99-dotfiles.conf' <<<"$amd_map"; then
    pass "zram drop-in is independent of the GPU profile"
else
    fail "zram drop-in is missing on a non-NVIDIA profile"
fi

# --- content stays minimal ------------------------------------------------
grub="$ROOT/system/grub/99-dotfiles.cfg"
if grep -q 'GRUB_CMDLINE_LINUX_DEFAULT' "$grub" && ! grep -q 'mitigations=off' "$grub"; then
    pass "GRUB drop-in sets the cmdline without the unsafe flags"
else
    fail "GRUB drop-in is missing the cmdline or enables unsafe flags"
fi
if grep -q '^MODULES=' "$ROOT/system/mkinitcpio/99-dotfiles.conf" &&
    grep -q '^HOOKS=' "$ROOT/system/mkinitcpio/99-dotfiles.conf"; then
    pass "mkinitcpio drop-in sets MODULES and HOOKS"
else
    fail "mkinitcpio drop-in is incomplete"
fi
if grep -q '^\[zram0\]' "$ROOT/system/zram/99-dotfiles.conf"; then
    pass "zram drop-in keeps the [zram0] section"
else
    fail "zram drop-in has no [zram0] section"
fi

# --- vendored GRUB theme --------------------------------------------------
# Every file of the vendored theme must be mapped for the nvidia/hybrid
# profiles (which also get the drop-in that enables it) and nowhere else.
# The licenses/ subdirectory ships in the repo only and is never installed.
theme="$ROOT/system/grub/themes/win-tux-dualboot-fullscreen"
theme_files="$(find "$theme" -type f -not -path '*/licenses/*' | wc -l)"
if (( $(grep -c '/boot/grub/themes/' <<<"$nvidia_map") == theme_files )) &&
    grep -q "$theme/theme.txt	/boot/grub/themes/win-tux-dualboot-fullscreen/theme.txt" <<<"$nvidia_map"; then
    pass "nvidia profile installs every vendored GRUB theme file"
else
    fail "nvidia profile misses a vendored GRUB theme file"
fi
if grep -q '/boot/grub/themes/' <<<"$amd_map"; then
    fail "non-NVIDIA profile installs the GRUB theme"
else
    pass "non-NVIDIA profile skips the GRUB theme"
fi
hybrid_map="$(map_for hybrid)"
if grep -q '/boot/grub/themes/win-tux-dualboot-fullscreen/theme.txt' <<<"$hybrid_map"; then
    pass "hybrid profile installs the GRUB theme"
else
    fail "hybrid profile misses the GRUB theme"
fi
if grep -q 'GRUB_THEME="/boot/grub/themes/win-tux-dualboot-fullscreen/theme.txt"' "$grub" &&
    [[ -f $theme/theme.txt ]]; then
    pass "GRUB drop-in enables the vendored theme"
else
    fail "GRUB drop-in does not enable the vendored theme"
fi

# --- install loop: files apply without per-file prompts --------------------
# A dry-run stage with a stubbed tui_confirm: the only prompt left is the
# mitigations=off choice; every mapped file (the GRUB theme included)
# installs without asking. MITIGATIONS_ANSWER: 0 accepts, 1 declines. The
# second argument sets ASSUME_YES after install.sh is sourced (its init
# resets it to 0), which must not silence the one explicit prompt.
prompt_log="$work/prompts.log"

stage_dry() {
    MITIGATIONS_ANSWER="$1" ASSUME_YES_AFTER="${2:-0}" PROMPT_LOG="$prompt_log" \
        LOG_DEST="$work/stage.log" GPU_PROFILE=nvidia DOTFILES_DIR="$ROOT" bash -c '
        source "$DOTFILES_DIR/install.sh"
        DRY_RUN=1
        ASSUME_YES="$ASSUME_YES_AFTER"
        tui_confirm() {
            # Mirror the real tui_confirm: ASSUME_YES answers yes without a
            # prompt. The automatic stage must bypass it for the one explicit
            # choice, so this stub is what pins that bypass down.
            if (( ASSUME_YES )); then
                return 0
            fi
            printf "PROMPT\t%s\n" "$1" >>"$PROMPT_LOG"
            [[ $1 == *"mitigations=off"* ]] && return "$MITIGATIONS_ANSWER"
            return 0
        }
        init_setup
        LOG_FILE="$LOG_DEST"
        SYSTEM_COMPONENTS=(grub)
        install_system_configs
    ' </dev/null 2>&1
}

: >"$prompt_log"
out="$(stage_dry 0)"
total_prompts="$(grep -c 'PROMPT' "$prompt_log")"
mitig_prompts="$(grep -c 'mitigations=off' "$prompt_log")"
per_file_prompts="$(grep -c 'Install /' "$prompt_log")"
theme_installs="$(grep -c 'install.*-> /boot/grub/themes/win-tux-dualboot-fullscreen/' <<<"$out")"
if (( total_prompts == 1 )) && (( mitig_prompts == 1 )) && (( per_file_prompts == 0 )) &&
    (( theme_installs == theme_files )); then
    pass "automatic stage: one mitigations prompt, no per-file prompts, every file installed"
else
    fail "automatic stage check: prompts=$total_prompts mitigations=$mitig_prompts per-file=$per_file_prompts theme-installs=$theme_installs (want $theme_files)"
fi

: >"$prompt_log"
out="$(stage_dry 1)"
total_prompts="$(grep -c 'PROMPT' "$prompt_log")"
theme_installs="$(grep -c 'install.*-> /boot/grub/themes/win-tux-dualboot-fullscreen/' <<<"$out")"
dropin_installs="$(grep -c 'install.*-> /etc/default/grub.d/99-dotfiles.cfg' <<<"$out")"
if (( total_prompts == 1 )) && (( theme_installs == theme_files )) && (( dropin_installs == 1 )); then
    pass "declining mitigations still installs every file"
else
    fail "mitigations decline check: prompts=$total_prompts theme-installs=$theme_installs dropin=$dropin_installs"
fi

: >"$prompt_log"
out="$(stage_dry 0 1)"
total_prompts="$(grep -c 'PROMPT' "$prompt_log")"
mitig_prompts="$(grep -c 'mitigations=off' "$prompt_log")"
if (( total_prompts == 1 )) && (( mitig_prompts == 1 )); then
    pass "ASSUME_YES does not silence the mitigations question"
else
    fail "ASSUME_YES mitigations check: prompts=$total_prompts mitigations=$mitig_prompts"
fi

# --- mitigations rendering --------------------------------------------------
# The repo drop-in stays flag-free; the rendered copy appends mitigations=off
# inside the quoted command line, keeps the original line otherwise and stays
# valid shell syntax.
rendered="$(render_system_grub_mitigations "$grub")"
rendered_content="$(cat -- "$rendered")"
repo_line="$(grep '^GRUB_CMDLINE_LINUX_DEFAULT=' "$grub")"
rendered_line="$(grep '^GRUB_CMDLINE_LINUX_DEFAULT=' <<<"$rendered_content")"
expected_line="${repo_line%\"} mitigations=off\""
if [[ $rendered_line == "$expected_line" ]] && bash -n "$rendered"; then
    pass "mitigations render appends the flag inside the cmdline and validates"
else
    fail "mitigations render check: $rendered_line"
fi
rm -f -- "$rendered"

# --- validation rejects broken files -------------------------------------
printf 'if then\n' >"$work/bad.sh"
if system_conf_validate "$work/bad.sh"; then
    fail "broken script passed validation"
else
    pass "broken script is rejected"
fi
printf 'echo ok\n' >"$work/good.sh"
if system_conf_validate "$work/good.sh"; then
    pass "valid script passes validation"
else
    fail "valid script was rejected"
fi

printf '#!/bin/sh\nexit 1\n' >"$work/unbound-checkconf"
chmod +x "$work/unbound-checkconf"
mkdir -p "$work/etc/unbound"
printf 'server:\n    port: 5335\n' >"$work/etc/unbound/pi-hole.conf"
PATH="$work:$PATH"
if system_conf_validate "$work/etc/unbound/pi-hole.conf"; then
    fail "unbound-checkconf failure was ignored"
else
    pass "unbound-checkconf failure is reported"
fi

# --- HDD power drop-ins -----------------------------------------------------
# Helper, config, sudoers drop-in and udev rule ship through the map with
# their modes, and follow the hdd component filter like every other area.
hdd_rows=(
    "/usr/local/sbin/dotfiles-hdd-power	0755"
    "/etc/dotfiles/hdd-power.conf	0644"
    "/etc/sudoers.d/90-dotfiles-hdd-power	0440"
    "/etc/udev/rules.d/69-hdparm-dotfiles.rules	0644"
)
missing=0
for row in "${hdd_rows[@]}"; do
    grep -qF "	${row%	*}	${row##*	}" <<<"$nvidia_map" || {
        fail "map misses $row"
        missing=1
    }
done
((missing == 0)) && pass "map installs the HDD power helper, config, sudoers and udev rule with modes"

hdd_map="$(GPU_PROFILE=nvidia DOTFILES_DIR="$ROOT" DRY_RUN=1 bash -c '
    SYSTEM_COMPONENTS=(hdd)
    source "$DOTFILES_DIR/lib/system.sh"
    system_file_map
' 2>&1)"
dns_map="$(GPU_PROFILE=nvidia DOTFILES_DIR="$ROOT" DRY_RUN=1 bash -c '
    SYSTEM_COMPONENTS=(dns)
    source "$DOTFILES_DIR/lib/system.sh"
    system_file_map
' 2>&1)"
filtered=1
for row in "${hdd_rows[@]}"; do
    grep -qF "	${row%	*}	${row##*	}" <<<"$hdd_map" || filtered=0
    grep -qF "	${row%	*}	${row##*	}" <<<"$dns_map" && filtered=0
done
if (( filtered )); then
    pass "HDD power files follow the hdd component filter"
else
    fail "hdd component filter check"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
