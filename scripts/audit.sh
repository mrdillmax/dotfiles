#!/usr/bin/env bash
# Read-only audit of the live configuration and of this repository.
# It never edits files, never restarts services and never requires root.
set -uo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export DOTFILES_DIR

# shellcheck source=lib/secrets.sh
source "$DOTFILES_DIR/lib/secrets.sh"
# shellcheck source=lib/common.sh
source "$DOTFILES_DIR/lib/common.sh"
# shellcheck source=lib/diag.sh
source "$DOTFILES_DIR/lib/diag.sh"
# shellcheck source=lib/kernel.sh
source "$DOTFILES_DIR/lib/kernel.sh"

PASS=0
WARN=0
FAIL=0

# Section headers, note lines, has() and the recording/printing core live in
# lib/diag.sh; audit prints levels unpadded and has no JSON or gum mode.
pass() { diag_record PASS "$*"; }
warn() { diag_record WARN "$*"; }
fail() { diag_record FAIL "$*"; }

# Sandbox marker (ai-box; see AGENTS.md): the sandbox hides the live $HOME.
# Unit verification is the only check that FAILs on the missing paths there
# (the other $HOME checks skip themselves; /proc, /etc and the package
# database are shared), so it alone downgrades to WARN.
IN_SANDBOX=0
[[ ${AI_BOX:-} == 1 ]] && IN_SANDBOX=1

# ---------------------------------------------------------------- repository --

section "Repository"

for path in install.sh Makefile README.md README.uk.md lib/common.sh; do
    if [[ -e $DOTFILES_DIR/$path ]]; then
        pass "present: $path"
    else
        fail "missing: $path"
    fi
done

if has git && git -C "$DOTFILES_DIR" rev-parse --git-dir >/dev/null 2>&1; then
    if git -C "$DOTFILES_DIR" check-ignore -q "$DOTFILES_DIR/pihole.toml"; then
        pass "pihole.toml is git-ignored"
    else
        fail "pihole.toml is NOT git-ignored"
    fi

    # Templates under matugen/templates/ are the source files, not generated output.
    tracked_generated="$(git -C "$DOTFILES_DIR" ls-files | grep -v '/matugen/templates/' | grep -E \
        '(^|/)(colors\.lua|colors\.css|colors\.rasi|Matugen\.conf|dunstrc)$' || true)"
    if [[ -z $tracked_generated ]]; then
        pass "no generated matugen output is tracked"
    else
        fail "generated files are tracked: $tracked_generated"
    fi
else
    warn "not a git repository; skipping ignore checks"
fi

if check_forbidden_paths "$DOTFILES_DIR"; then
    pass "no forbidden secret/config paths inside the repository"
else
    fail "forbidden paths are present (see above)"
fi

# Task file layout: NNN-slug.md names, "# <title>" headings, unique ids.
if "$DOTFILES_DIR/scripts/check-task-files.sh" >/dev/null 2>&1; then
    pass "task files follow the .tasks/ layout"
else
    fail "task files break the .tasks/ layout"
fi

section "Secrets"
if scan_secrets "$DOTFILES_DIR"; then
    pass "no high-confidence secret patterns found"
else
    fail "possible secrets found (see above)"
fi

# ---------------------------------------------------------------- Hyprland --

section "Hyprland"

if has hyprctl && hyprctl version >/dev/null 2>&1; then
    note "version: $(hyprctl version | sed -n '1p')"
    errors="$(hyprctl configerrors 2>/dev/null || true)"
    if [[ -z $errors ]]; then
        pass "no config errors reported by Hyprland"
    else
        fail "Hyprland reports config errors:"
        printf '%s\n' "$errors"
    fi

    duplicates="$(hyprctl binds -j 2>/dev/null \
        | jq -r '.[] | "\(.modmask)|\(.key)|\(.submap)"' \
        | sort | uniq -d)"
    if [[ -z $duplicates ]]; then
        pass "no duplicate key binds"
    else
        warn "duplicate key binds in the live config:"
        printf '%s\n' "$duplicates"
    fi

    note "input values:"
    for option in input:sensitivity input:accel_profile input:force_no_accel \
                  input:scroll_factor input:touchpad:natural_scroll \
                  input:touchpad:tap-to-click input:touchpad:disable_while_typing; do
        printf '  %-40s %s\n' "$option" "$(hyprctl getoption "$option" 2>/dev/null | sed -n '1p')"
    done
else
    warn "Hyprland is not running; skipping live checks"
fi

# ------------------------------------------------------- monitors / paths --

section "Monitor portability"

# The host preset (monitors.conf.sh), documentation (READMEs, docs/), the task
# notes (.tasks/: historical records of what was done on which machine) and
# lines that only start with a comment marker (#, --, *) cannot break
# portability; the pass message below covers the preset and the docs.
# docs/ is filtered by full path rather than --exclude-dir, which would
# also skip a shipped modules/<name>/.../docs/ subtree (module trees are
# stowed wholesale). docs/ itself never ships: nothing links it into $HOME.
monitor_hits="$(grep -rnE 'HDMI-A-[0-9]|DP-[0-9]|eDP-[0-9]|HEADLESS-[0-9]' \
    "$DOTFILES_DIR" \
    --exclude-dir=.git \
    --exclude-dir=.superpowers \
    --exclude-dir=personal \
    --exclude-dir=.tasks \
    --exclude-dir=tests \
    --exclude=monitors.conf.sh \
    --exclude=README.md \
    --exclude=README.uk.md 2>/dev/null \
    | grep -v "^$DOTFILES_DIR/docs/" \
    | grep -vE '^[^:]+:[0-9]+:[[:space:]]*(#|--|\*)' || true)"
if [[ -z $monitor_hits ]]; then
    pass "no hardcoded monitor names outside the host preset and docs"
else
    fail "hardcoded monitor names found:"
    printf '%s\n' "$monitor_hits"
fi

note "monitor names still present in the live configuration:"
grep -rnE 'HDMI-A-[0-9]|DP-[0-9]|eDP-[0-9]|HEADLESS-[0-9]' \
    "$HOME/.config/hypr" "$HOME/.config/sunshine" 2>/dev/null \
    | grep -v '\.log' || true

section "Hardcoded paths"

# The lookbehind mirrors hooks/pre-commit's warn_re (task 122; the copies
# must stay in sync): repo-relative glob/placeholder paths
# (modules/*/home/, modules/{a,b}/home/, <name>/home/) stay exempt while a
# redirect into a user home directory stays flagged. The hook skips itself in
# its own scan; skip
# it here too — its comments document the regex with example paths.
home_hits="$(grep -rnP '(?<![A-Za-z0-9._/*{}-])(?<![a-z]>)/home/[A-Za-z0-9._-]+/' \
    "$DOTFILES_DIR" \
    --exclude-dir=.git \
    --exclude-dir=.superpowers \
    --exclude-dir=personal \
    --exclude-dir=.tasks \
    --exclude-dir=tests \
    --exclude='*.md' \
    --exclude=.gitignore \
    --exclude=pre-commit 2>/dev/null || true)"
if [[ -z $home_hits ]]; then
    pass "no hardcoded user home paths"
else
    fail "hardcoded home paths found:"
    printf '%s\n' "$home_hits"
fi

# --------------------------------------------------------------- systemd --

section "systemd"

# Unit verification is host-specific: a unit's ExecStart may point at a script
# that only exists where its module is installed (battery-alert.sh on a
# battery host). Verify only the units of modules this host has installed:
# managed.tsv rows whose recorded file still exists (doctor's detection plus
# a liveness check), then live symlinks into modules/ when nothing is recorded.
REAL_HOME="$(real_home)"
STATE_DIR="${XDG_STATE_HOME:-$REAL_HOME/.local/state}/dotfiles"
STATE_FILE="$STATE_DIR/managed.tsv"

declare -A installed_modules=()
if [[ -r $STATE_FILE ]]; then
    while IFS=$'\t' read -r kind path source _; do
        [[ -n ${kind:-} ]] || continue
        [[ -e $path ]] || continue
        case "$source" in
            "$DOTFILES_DIR"/modules/*)
                rel="${source#"$DOTFILES_DIR"/modules/}"
                installed_modules["${rel%%/*}"]=1
                ;;
        esac
    done <"$STATE_FILE"
fi
if ((${#installed_modules[@]} == 0)); then
    for base in "$REAL_HOME/.config" "$REAL_HOME/.local/bin"; do
        [[ -d $base ]] || continue
        while IFS= read -r link; do
            target="$(readlink -f -- "$link" 2>/dev/null || true)"
            case "$target" in
                "$DOTFILES_DIR"/modules/*)
                    rel="${target#"$DOTFILES_DIR"/modules/}"
                    installed_modules["${rel%%/*}"]=1
                    ;;
            esac
        done < <(find "$base" -type l 2>/dev/null)
    done
fi

unit_files=()
while IFS= read -r unit; do
    rel="${unit#"$DOTFILES_DIR"/modules/}"
    [[ -n ${installed_modules[${rel%%/*}]:-} ]] && unit_files+=("$unit")
done < <(find "$DOTFILES_DIR/modules" -type f \
    \( -name '*.service' -o -name '*.timer' \
       -o -name '*.service.in' -o -name '*.timer.in' \) | sort)

if ((${#installed_modules[@]} == 0)); then
    warn "no installed modules detected; unit verification skipped"
elif ((${#unit_files[@]} == 0)); then
    note "no installed module has unit files; nothing to verify"
elif ((IN_SANDBOX)); then
    warn "sandbox: systemd-analyze verify skipped (live machine paths are not fully visible; re-check the units there)"
elif ! has systemd-analyze; then
    warn "systemd-analyze not available; skipping unit verification"
else
    # verify infers the unit type from the file name, so a template checks as
    # a stripped copy in a temp tree (host 262.3-1: the .in name itself is
    # rejected with "Failed to prepare filename").
    verify_dir="$(mktemp -d)"
    verify_files=()
    for unit in "${unit_files[@]}"; do
        if [[ $unit == *.in ]]; then
            rel="${unit#"$DOTFILES_DIR"/modules/}"
            mkdir -p -- "$verify_dir/$(dirname "$rel")"
            cp -- "$unit" "$verify_dir/${rel%.in}"
            unit="$verify_dir/${rel%.in}"
        fi
        verify_files+=("$unit")
    done
    if output="$(systemd-analyze verify "${verify_files[@]}" 2>&1)"; then
        pass "user units and timers verify"
    else
        fail "systemd-analyze verify failed:"
        printf '%s\n' "$output"
    fi
    rm -rf -- "$verify_dir"
fi

# ------------------------------------------------------------ system files --

section "System configuration"

unbound_conf=/etc/unbound/unbound.conf
[[ -r /etc/unbound/unbound.conf.d/pi-hole.conf ]] && \
    unbound_conf=/etc/unbound/unbound.conf.d/pi-hole.conf
if has unbound-checkconf && [[ -r $unbound_conf ]]; then
    if output="$(unbound-checkconf "$unbound_conf" 2>&1)"; then
        pass "unbound-checkconf: $output"
    else
        fail "unbound-checkconf failed:"
        printf '%s\n' "$output"
    fi
else
    warn "unbound config not readable or unbound-checkconf missing"
fi

pacnew="$(find /etc -maxdepth 3 -name '*.pacnew' 2>/dev/null || true)"
if [[ -z $pacnew ]]; then
    pass "no .pacnew files in /etc"
else
    warn "unmerged .pacnew files:"
    printf '%s\n' "$pacnew"
fi

if [[ -r /etc/pihole/dnsmasq.conf ]]; then
    iface="$(sed -n 's/^[[:space:]]*interface=//p' /etc/pihole/dnsmasq.conf | head -n1)"
    if [[ -n $iface ]]; then
        note "Pi-hole dnsmasq is bound to interface: $iface (installer does not rewrite it)"
    fi
fi

if [[ -e $HOME/.config/gtk-4.0/gtk.css ]]; then
    if [[ -L $HOME/.config/gtk-4.0/gtk.css && -e $HOME/.config/gtk-4.0/gtk.css ]]; then
        pass "GTK4 theme symlinks resolve (adw-gtk3-dark)"
    else
        warn "GTK4 gtk.css is not a valid symlink"
    fi
fi

section "Kernel and CPU"
cpu_level="$(detect_cpu_level)"
note "CPU supports x86-64-$cpu_level"

installed_level=""
mapfile -t audit_kernels < <(installed_kernel_packages)
for pkg in "${audit_kernels[@]}"; do
    pkg_level="$(kernel_package_level "$pkg")"
    if [[ $pkg_level != generic ]]; then
        if [[ -z $installed_level ]] || (( $(kernel_level_rank "$pkg_level") > $(kernel_level_rank "$installed_level") )); then
            installed_level="$pkg_level"
        fi
    fi
done

if [[ -z $installed_level ]]; then
    note "no level-aware kernel installed; the generic kernel is supported"
elif (( $(kernel_level_rank "$installed_level") > $(kernel_level_rank "$cpu_level") )); then
    fail "installed kernel level x86-64-$installed_level is above CPU level x86-64-$cpu_level"
elif (( $(kernel_level_rank "$installed_level") < $(kernel_level_rank "$cpu_level") )); then
    warn "installed kernel level x86-64-$installed_level is below CPU level x86-64-$cpu_level"
else
    pass "installed kernel level matches CPU level (x86-64-$cpu_level)"
fi

if pacman -Qq "$FALLBACK_KERNEL_PACKAGE" >/dev/null 2>&1; then
    pass "fallback kernel present: $FALLBACK_KERNEL_PACKAGE"
else
    warn "fallback kernel missing: $FALLBACK_KERNEL_PACKAGE"
fi

if any_dkms_installed; then
    dkms_missing=0
    for pkg in "${audit_kernels[@]}"; do
        case "$pkg" in
            linux)     hdr="linux-headers" ;;
            linux-lts) hdr="linux-lts-headers" ;;
            linux-zen) hdr="linux-zen-headers" ;;
            *-x64v*)   hdr="${pkg/-linux-bin-/-linux-headers-bin-}" ;;
            *)         hdr="" ;;
        esac
        if [[ -n $hdr ]] && ! pacman -Qq "$hdr" >/dev/null 2>&1; then
            warn "DKMS headers missing for $pkg: $hdr"
            dkms_missing=1
        fi
    done
    ((dkms_missing)) || pass "NVIDIA DKMS has matching headers for every kernel"
else
    note "NVIDIA DKMS not installed; header pairing is not required"
fi

printf '\n%sSummary:%s %d passed, %d warnings, %d failures\n' \
    "$C_BOLD" "$C_RESET" "$PASS" "$WARN" "$FAIL"

((FAIL == 0)) || exit 1
