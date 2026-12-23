# Install the vendor ucode package from the kernel path

The repo ships no ucode package (grep `ucode` in packages/catalog.tsv and
lib/): a fresh install of this repo leaves no /boot/intel-ucode.img or
/boot/amd-ucode.img, so early CPU microcode loading never happens —
Arch's grub-mkconfig default (GRUB_EARLY_INITRD_LINUX_STOCK, which picks
up those images) and the mkinitcpio `microcode` hook both find nothing.
The live host only works because intel-ucode was installed manually
(verified in task 179, 2026-12-20; see docs/agents/arch-wiki/microcode.md).

Goal: when lib/kernel.sh installs a kernel (both the interactive menu and
install_kernel_auto), also install the matching ucode package —
intel-ucode for GenuineIntel, amd-ucode for AuthenticAMD — detected via
/proc/cpuinfo vendor_id, so a fresh host gets early microcode loading
with no manual step. Keep the existing rules (no auto grub-mkconfig/mkinitcpio
outside install_kernel_auto; the ucode package needs no config of its own —
grub-mkconfig and the mkinitcpio hook pick the image up on their own).

Context: task 171 notes flagged the gap; task 179 verified the live host
and documented the mechanism. Caveats worth re-checking before implementing:
the package may already be installed (use --needed), the package name differs
per vendor, and some CPU models have no blob in the package firmware dir
(e.g. Broadwell-EP 06-4f-01 — the blob then only exists inside
/boot/intel-ucode.img, which is still enough for GRUB early loading).

---
date: 2026-12-22
commit: `820639f`
files: `lib/kernel.sh tests/kernel.sh`
check: 1. ./install.sh -> kernel install menu: ucode step passes (intel-ucode already present, --needed no-op, no error). 2. ls /boot/intel-ucode.img exists; grep intel-ucode /boot/grub/grub.cfg shows early-loading reference.
notes: Implemented 2026-12-21: lib/kernel.sh gains kernel_ucode_package (vendor_id from /proc/cpuinfo, optional cpuinfo-path arg for tests) + kernel_install_ucode (warn-and-continue on unknown vendor); called in kernel_offer_menu after the kernel loop and in install_kernel_auto BEFORE mkinitcpio/grub-mkconfig (they pick the image up at generation time); --needed via kernel_install_package. tests/kernel.sh: unit mapping checks (fixture cpuinfo files), ucode-before-regeneration order check via SUDO_LOG line numbers, unknown-vendor check (UCODE_UNKNOWN stub knob in run_auto). make lint ok; ./tests/run.sh kernel: 11 passed 0 failed.
  Mutation check (Check subagent): M1 removed 'kernel_install_ucode || return 1' from install_kernel_auto -> red 'FAIL ucode check: ucode=0 ucode_line= mkinit_line=1'; M2 swapped vendor case branches -> red 'FAIL ucode mapping: intel=amd-ucode amd=intel-ucode'. Restored from backup, diff-of-diffs clean, tests 11 passed 0 failed. Both mutations killed.
  code-review: Spec axis — 'kernel_install_ucode || return 1' would abort install_kernel_auto after kernel/headers but before boot-config regeneration; fixed to warn-and-continue inside kernel_install_ucode (symmetric with the menu path and the unknown-vendor path); new UCODE_FAIL test covers the failure path. Standards axis — comment claims (GRUB_EARLY_INITRD_LINUX_STOCK, mkinitcpio microcode hook) verified against /usr/bin/grub-mkconfig:156-157 and /usr/lib/initcpio/install/microcode; duplicated call-site comment trimmed to a pointer; unit-test fail-branch re-call fixed. Mutation 3: kernel_install_ucode propagating failure -> red 'FAIL ucode failure check: rc=1', restored byte-identical (cmp), 12 passed 0 failed. Full gate: make lint ok; tests kernel 12/0.
