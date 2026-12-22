#!/usr/bin/env bash
# The unattended kernel install (the setup's kernel step): the level package
# plus its headers and the vendor ucode package, then initramfs and GRUB
# regeneration so the new kernel is bootable with early microcode loading.
# Nothing is removed; the never-above-CPU-level cap still holds.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# --- stubs ------------------------------------------------------------------
# Every stub logs its call and answers in the real tool's shape: pacman -Qq
# lists the installed kernel database, pacman -Si answers the official-repo
# query (xanmod lives in the AUR, so -Si fails for it), sudo logs and execs so
# the logged command really runs through the stubs, yay logs AUR installs.
mkdir -p "$work/bin"

cat >"$work/bin/pacman" <<'EOF'
#!/bin/sh
# shellcheck disable=SC2016 # the stub reads its log paths at run time
case "$1" in
    -Qq)
        if [ -n "${2:-}" ]; then
            case "$2" in
                linux) exit 0 ;;
                linux-lts)
                    # NO_FALLBACK simulates a host without the fallback kernel.
                    [ -n "${NO_FALLBACK:-}" ] && exit 1
                    exit 0
                    ;;
                *) exit 1 ;;
            esac
        else
            printf 'linux\nlinux-lts\n'
        fi
        ;;
    -Si)
        printf 'query %s\n' "$2" >>"$PACMAN_LOG"
        case "$2" in
            *xanmod*) exit 1 ;; # AUR package: not in the official repos
            *) exit 0 ;;
        esac
        ;;
    -S)
        printf 'install %s\n' "$*" >>"$PACMAN_LOG"
        # UCODE_FAIL simulates a failed ucode install (spec: the kernel
        # install must not abort over it).
        if [ -n "${UCODE_FAIL:-}" ]; then
            case "$*" in *ucode*) exit 1 ;; esac
        fi
        ;;
esac
exit 0
EOF

cat >"$work/bin/sudo" <<'EOF'
#!/bin/sh
# shellcheck disable=SC2016 # the stub reads its log path at run time
printf 'sudo %s\n' "$*" >>"$SUDO_LOG"
exec "$@"
EOF

cat >"$work/bin/yay" <<'EOF'
#!/bin/sh
# shellcheck disable=SC2016 # the stub reads its log path at run time
printf '%s\n' "$*" >>"$YAY_LOG"
exit 0
EOF

cat >"$work/bin/mkinitcpio" <<'EOF'
#!/bin/sh
# shellcheck disable=SC2016 # the stub reads its log path at run time
printf '%s\n' "$*" >>"$BOOT_LOG"
exit 0
EOF

cat >"$work/bin/grub-mkconfig" <<'EOF'
#!/bin/sh
# shellcheck disable=SC2016 # the stub reads its log path at run time
printf '%s\n' "$*" >>"$BOOT_LOG"
exit 0
EOF

chmod +x "$work/bin"/*

export PATH="$work/bin:$PATH"
export PACMAN_LOG="$work/pacman.log" SUDO_LOG="$work/sudo.log"
export YAY_LOG="$work/yay.log" BOOT_LOG="$work/boot.log"
export DOTFILES_DIR="$ROOT"

clear_logs() {
    : >"$PACMAN_LOG"
    : >"$SUDO_LOG"
    : >"$YAY_LOG"
    : >"$BOOT_LOG"
}
clear_logs

# --- ucode package mapping (unit, fixture cpuinfo in the real format) --------
printf 'vendor_id\t: GenuineIntel\n' >"$work/cpuinfo-intel"
printf 'vendor_id\t: AuthenticAMD\n' >"$work/cpuinfo-amd"
printf 'model name\t: some other cpu\n' >"$work/cpuinfo-unknown"

# shellcheck source=/dev/null
source "$ROOT/lib/kernel.sh"
ucode_intel="$(kernel_ucode_package "$work/cpuinfo-intel")"
ucode_amd="$(kernel_ucode_package "$work/cpuinfo-amd")"
if [[ $ucode_intel == intel-ucode ]] && [[ $ucode_amd == amd-ucode ]]; then
    pass "ucode mapping: GenuineIntel -> intel-ucode, AuthenticAMD -> amd-ucode"
else
    fail "ucode mapping: intel=$ucode_intel amd=$ucode_amd"
fi
if ! kernel_ucode_package "$work/cpuinfo-unknown" >/dev/null 2>&1; then
    pass "ucode mapping: an unknown vendor returns non-zero"
else
    fail "ucode mapping: an unknown vendor should return non-zero"
fi

# install_kernel_auto with a fixed CPU level (detect_cpu_level reads the live
# CPU otherwise) and a fixed ucode vendor (kernel_ucode_package reads the
# live /proc/cpuinfo otherwise; UCODE_UNKNOWN simulates an unknown vendor).
# Args: DRY_RUN [KERNEL_LEVEL_ARG].
run_auto() {
    bash -c '
        source "$DOTFILES_DIR/install.sh"
        DRY_RUN="${1:-0}"
        KERNEL_LEVEL_ARG="${2:-}"
        detect_cpu_level() { printf "v3\n"; }
        kernel_ucode_package() {
            [[ -n ${UCODE_UNKNOWN:-} ]] && return 1
            printf "intel-ucode\n"
        }
        install_kernel_auto
    ' _ "$@" </dev/null 2>&1
}

# --- xanmod at the CPU level ------------------------------------------------
out="$(run_auto 0)"
rc=$?
yay_kernel="$(grep -c -- '-S --needed linux-xanmod-linux-bin-x64v3$' "$YAY_LOG")"
yay_headers="$(grep -c -- '-S --needed linux-xanmod-linux-headers-bin-x64v3$' "$YAY_LOG")"
mkinit="$(grep -c '^sudo mkinitcpio -P$' "$SUDO_LOG")"
grub="$(grep -c '^sudo grub-mkconfig -o /boot/grub/grub.cfg$' "$SUDO_LOG")"
if (( rc == 0 )) && (( yay_kernel == 1 )) && (( yay_headers == 1 )) &&
    (( mkinit == 1 )) && (( grub == 1 )); then
    pass "auto install: xanmod v3 + headers via the AUR helper, initramfs and GRUB regenerated"
else
    fail "auto install check: rc=$rc yay-kernel=$yay_kernel yay-headers=$yay_headers mkinitcpio=$mkinit grub=$grub"
fi
if grep -q 'kernel installation finished' <<<"$out"; then
    pass "auto install reports completion"
else
    fail "auto install completion: $out"
fi

# --- ucode: installed once, before the boot config regeneration ---------------
clear_logs
out="$(run_auto 0)"
ucode="$(grep -c -- 'install -S --needed intel-ucode$' "$PACMAN_LOG")"
ucode_line="$(grep -n -- 'sudo pacman -S --needed intel-ucode$' "$SUDO_LOG" | cut -d: -f1)"
mkinit_line="$(grep -n -- '^sudo mkinitcpio -P$' "$SUDO_LOG" | cut -d: -f1)"
if (( ucode == 1 )) && [[ -n $ucode_line ]] && [[ -n $mkinit_line ]] &&
    (( ucode_line < mkinit_line )); then
    pass "auto install: vendor ucode installed before initramfs and GRUB regeneration"
else
    fail "ucode check: ucode=$ucode ucode_line=$ucode_line mkinit_line=$mkinit_line"
fi

# --- unknown vendor: warned, no ucode package, the kernel install proceeds ----
clear_logs
export UCODE_UNKNOWN=1
out="$(run_auto 0)"
unset UCODE_UNKNOWN
if grep -q 'unknown CPU vendor' <<<"$out" &&
    ! grep -q -- 'install -S --needed.*ucode' "$PACMAN_LOG" &&
    grep -q '^sudo mkinitcpio -P$' "$SUDO_LOG"; then
    pass "unknown vendor: warned, no ucode package, kernel install proceeds"
else
    fail "unknown vendor check: $out"
fi

# --- ucode install failure: warned, the boot config still regenerates --------
clear_logs
export UCODE_FAIL=1
out="$(run_auto 0)"
rc=$?
unset UCODE_FAIL
if (( rc == 0 )) && grep -q 'microcode package did not install' <<<"$out" &&
    grep -q '^sudo mkinitcpio -P$' "$SUDO_LOG" &&
    grep -q '^sudo grub-mkconfig -o /boot/grub/grub.cfg$' "$SUDO_LOG"; then
    pass "ucode install failure: warned, kernel boot config still regenerated"
else
    fail "ucode failure check: rc=$rc out=$out"
fi

# --- v1 has no xanmod: the official linux package ---------------------------
clear_logs
out="$(run_auto 0 v1)"
pacman_kernel="$(grep -c -- 'install -S --needed linux$' "$PACMAN_LOG")"
pacman_headers="$(grep -c -- 'install -S --needed linux-headers$' "$PACMAN_LOG")"
if [[ ! -s $YAY_LOG ]] && (( pacman_kernel == 1 )) && (( pacman_headers == 1 )); then
    pass "v1 installs the official linux package plus headers, no AUR helper"
else
    fail "v1 check: yay=$(cat "$YAY_LOG") pacman-kernel=$pacman_kernel pacman-headers=$pacman_headers"
fi

# --- dry run changes nothing -------------------------------------------------
clear_logs
out="$(run_auto 1)"
if grep -q '\[dry-run\].*sudo mkinitcpio -P' <<<"$out" &&
    [[ ! -s $YAY_LOG ]] && [[ ! -s $SUDO_LOG ]]; then
    pass "dry run prints the actions and runs nothing"
else
    fail "dry run check: yay=$(cat "$YAY_LOG") sudo=$(cat "$SUDO_LOG")"
fi

# --- the cap: a level above the CPU is refused without a terminal -----------
clear_logs
out="$(run_auto 0 v4)"
rc=$?
if (( rc != 0 )) && grep -q 'refusing an above-CPU kernel level' <<<"$out" && [[ ! -s $YAY_LOG ]]; then
    pass "an above-CPU level is refused in non-interactive mode"
else
    fail "cap check: rc=$rc out=$out"
fi

# --- a missing fallback kernel is reported ------------------------------------
clear_logs
export NO_FALLBACK=1
out="$(run_auto 0)"
unset NO_FALLBACK
if grep -q 'fallback kernel missing' <<<"$out"; then
    pass "a missing fallback kernel is reported"
else
    fail "fallback warning check: $out"
fi

# --- a bogus level is rejected ------------------------------------------------
out="$(run_auto 0 v9)"
rc=$?
if (( rc != 0 )) && grep -q 'invalid kernel level' <<<"$out"; then
    pass "an invalid kernel level is rejected"
else
    fail "invalid level check: rc=$rc out=$out"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
