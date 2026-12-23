# CPU microcode

How Linux applies CPU microcode updates, and the state of microcode in
this repo.

Verified 2026-12-19 against wiki/Microcode (fetched) and intel-ucode
20261110-1 (installed).

## Loading methods

- Microcode updates usually ship with the motherboard firmware and are
  applied during firmware initialization; because OEM firmware updates can
  lag, the Linux kernel can also apply them during boot. Three methods:
  built-in (compiled into the kernel), early loading (before the initramfs
  stage — preferred, and mandatory for CPUs with severe hardware bugs like
  Intel Haswell/Broadwell), and late loading (after boot; may be too late
  and is documented as dangerous).
  [2026-12-19 | wiki/Microcode#Loading microcode]
- Early loading expects `/kernel/x86/microcode/GenuineIntel.bin` or
  `AuthenticAMD.bin` inside an uncompressed CPIO archive that MUST be
  placed before the main initramfs (via `initrd=` on the kernel command
  line). [same]
- "Note that because of the wide variability in users' early-boot
  configuration, microcode updates may not be triggered automatically by
  Arch's default configuration." [same]
- Packages: `intel-ucode` for Intel processors, `amd-ucode` for AMD.
  [2026-12-19 | wiki/Microcode]

## This repo and this host

- The catalog ships no ucode package (grep `ucode` in
  `packages/catalog.tsv`: no hits); kernel selection (`lib/kernel.sh`)
  never adds `intel-ucode`/`amd-ucode` either.
  [repo packages/catalog.tsv; lib/kernel.sh; grep 2026-12-19]
- The host nevertheless has `intel-ucode` 20261110-1 installed and
  `/boot/intel-ucode.img` present. [20261110-1 | 2026-12-19 | pacman -Q
  intel-ucode; ls /boot]
- Early loading is VERIFIED working on the host (2026-12-20, task 179):
  the current boot journal shows `microcode: Updated early from:
  0x0b000038` -> `Current revision: 0x0b000040`. The mechanism is a distro
  default, not repo config: `/usr/bin/grub-mkconfig` (156-157) defaults
  `GRUB_EARLY_INITRD_LINUX_STOCK` to `intel-uc.img intel-ucode.img ...`,
  and `/etc/grub.d/10_linux` (234-241) prepends any image present in the
  kernel boot dir to the menuentry `initrd` line. The current grub.cfg
  (regenerated 2026-12-20 14:09 by the grub package's pacman hook,
  `/usr/share/libalpm/hooks/grub.hook`) loads `/boot/intel-ucode.img`
  before each initramfs — proven by 10_linux's own `Found initrd image:
  /boot/intel-ucode.img /boot/initramfs-*.img` output, since the file
  itself is 0600 root and unreadable in the sandbox.
  [2026-12-20 | journalctl -k; /usr/bin/grub-mkconfig; /etc/grub.d/10_linux;
  /var/log/pacman.log]
- The repo's mkinitcpio `microcode` hook is inert on this host: under
  `autodetect` it embeds only `/usr/lib/firmware/intel-ucode/06-4f-01`
  (Broadwell-EP), which intel-ucode 20261110-1 does not ship — Intel puts
  that blob in `intel-ucode-with-caveats/` only. The blob still reaches the
  kernel via `intel-ucode.img`, which does contain it (signature 0x000406f1,
  revision 0x0b000040). On a supported CPU the hook would prepend the blob:
  a redundant second early-load path, harmless.
  [2026-12-20 | /usr/lib/initcpio/install/microcode; ls
  /usr/lib/firmware/intel-ucode; blob extracted from /boot/intel-ucode.img]
- `x86/CPU: Model not found in latest microcode list` is benign: the
  kernel's built-in latest-microcode table (cpu_has_old_microcode(),
  commit 377781ebaa7c) has no Broadwell entry, so
  `/sys/devices/system/cpu/vulnerabilities/old_microcode` reports
  "Not affected"; an upstream patch adding Broadwell-X was posted
  2026-12-09 (LKML). [2026-12-20 | journalctl -k; LKML]
- Snapshot submenu entries carry no ucode: grub-btrfsd regenerates
  `/boot/grub/grub-btrfs.cfg` standalone on snapshot changes without
  sourcing /etc/default/grub or grub.d, so `GRUB_EARLY_INITRD_LINUX_STOCK`
  is unset there and detect_microcode() finds nothing; snapshot boots run
  on the firmware revision. [2026-12-20 | /etc/grub.d/41_snapshots-btrfs;
  grub-btrfs.cfg; journalctl]
- The repo still installs no ucode package, so a fresh install gets no
  early loading; follow-up task 183 at
  .tasks/unverified/183-install-ucode-package-kernel-path.md.
