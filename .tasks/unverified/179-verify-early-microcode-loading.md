# Verify early CPU microcode loading on the live host

The host has intel-ucode 20261110-1 installed and /boot/intel-ucode.img
present, but the repo ships no ucode package and never references one
(catalog grep + lib/, grep 2026-12-19). Whether the image is actually
loaded early is unverified: /boot/grub/grub.cfg is 0600 root and
unreadable in the sandbox.

ArchWiki (wiki/Microcode, fetched 2026-12-19; see
docs/agents/arch-wiki/microcode.md): early loading requires an
uncompressed CPIO containing /kernel/x86/microcode/GenuineIntel.bin placed
BEFORE the main initramfs on the kernel command line; "microcode updates
may not be triggered automatically by Arch's default configuration".
Late loading is documented as dangerous. Kernels here are linux-lts and
xanmod builds (lib/kernel.sh).

- [x] On the live host: inspect the GRUB menuentry `initrd` lines for
      intel-ucode.img — grub.cfg is 0600 root and unreadable in the sandbox,
      so verified through the generator's own output and the boot journal
      (see Findings). /etc/default/grub and the repo drop-in never reference
      ucode; Arch's grub-mkconfig default puts it there.
- [x] Not applicable: early loading is verified working (current-boot journal:
      "Updated early from: 0x0b000038" -> "Current revision: 0x0b000040");
      no GRUB or mkinitcpio fix needed.
- [x] The repo omission (no ucode package) is documented, not deliberate:
      recorded in docs/agents/arch-wiki/microcode.md and follow-up task
      personal/todo/183-install-ucode-package-kernel-path.md.

## Findings (2026-12-20)

- Early loading works: the kernel applied 0xb000038 -> 0xb000040 early on
  the current boot (firmware supplies 0x38; /boot/intel-ucode.img supplies
  0x40, which the package's image carries even though its firmware dir has
  no Broadwell-EP file).
- Mechanism is a distro default, not repo config: /usr/bin/grub-mkconfig:156-157
  defaults GRUB_EARLY_INITRD_LINUX_STOCK to include intel-ucode.img;
  /etc/grub.d/10_linux:234-241 prepends it to the menuentry `initrd` line.
  grub.cfg was regenerated 2026-12-20 14:09 by the grub package's pacman hook
  (grub.hook); its "Found initrd image: /boot/intel-ucode.img
  /boot/initramfs-*.img" output proves both current entries load ucode early.
- The repo's mkinitcpio `microcode` hook is inert on this host (no
  06-4f-01 in the package firmware dir under autodetect); harmless.
- "Model not found in latest microcode list" is benign (the kernel's
  latest-microcode table lacks Broadwell; old_microcode sysfs says
  "Not affected"); snapshot submenu entries carry no ucode (grub-btrfsd
  regenerates without the grub-mkconfig defaults). Both minor, noted.
- Full evidence and reasoning: task notes; docs/agents/arch-wiki/microcode.md.

---
date: 2026-12-20
commit: `none`
files: `none`
check: 1. sudo grep -m2 initrd /boot/grub/grub.cfg — кожен menuentry показує "initrd /boot/intel-ucode.img /boot/initramfs-*.img" (сам файл grub.cfg у санбоці нечитабельний — це єдиний прямий доказ).
  2. grep microcode /proc/cpuinfo → 0xb000040 (оновлення застосовано).
  3. Після наступного перезавантаження: journalctl -k -b | grep -i microcode → "Updated early from: 0x0b000038" і "Current revision: 0x0b000040".
notes: VERIFIED 2026-12-20: early microcode loading works on this host. Current boot journal (2026-12-17 12:27): "microcode: Updated early from: 0x0b000038" -> "microcode: Current revision: 0x0b000040" — firmware supplies 0xb000038 (Broadwell-EP Xeon E5-2690 v4), kernel applies 0xb000040 early.
  Mechanism: Arch grub-mkconfig defaults GRUB_EARLY_INITRD_LINUX_STOCK="intel-uc.img intel-ucode.img amd-uc.img amd-ucode.img early_ucode.cpio microcode.cpio" when unset (/usr/bin/grub-mkconfig:156-157); /etc/grub.d/10_linux:234-241 prepends any present in the kernel boot dir to the menuentry initrd line; GRUB loads them in order, so the kernel early loader sees the ucode cpio before the main initramfs. Nothing in /etc/default/grub, the repo drop-in, or the repo sets the variable — the distro default does it all. /boot/intel-ucode.img exists (intel-ucode 20261110-1, installed manually; the repo ships no ucode package).
  grub.cfg itself: 0600 root, unreadable in sandbox (sudo blocked). Regenerated 2026-12-20 14:09 by /usr/share/libalpm/hooks/grub.hook (trigger: vmlinuz file changes in the 14:09 kernel update). Its 10_linux output "Found initrd image: /boot/intel-ucode.img /boot/initramfs-linux-lts.img" + xanmod equivalent proves both current menuentries carry the ucode initrd (10_linux:267 message prints exactly the $initrd the menuentry uses, lines 168-174).
  The package firmware dir has NO 06-4f-01 (Intel ships the Broadwell-EP blob only in intel-ucode-with-caveats/), but intel-ucode.img DOES contain it (extracted blob: signature 0x000406f1, revision 0x0b000040 — the exact value the journal applied). Consequence: the repo mkinitcpio microcode hook (system/mkinitcpio/99-dotfiles.conf) is inert on this host — with autodetect it only embeds /usr/lib/firmware/intel-ucode/06-4f-01, absent here, so it adds nothing silently. On supported CPUs it would prepend the blob: a redundant second early-load path, harmless.
  "x86/CPU: Model not found in latest microcode list" is benign: kernel built-in latest-microcode table (cpu_has_old_microcode(), arch/x86/kernel/cpu/common.c, commit 377781ebaa7c) lacks a Broadwell entry; unknown model passes -> /sys/devices/system/cpu/vulnerabilities/old_microcode = "Not affected". Upstream patch adding Broadwell-X to the defs posted 2026-12-09 (LKML). Not a repo issue.
  Snapshot submenu entries carry NO ucode: grub-btrfsd regenerates /boot/grub/grub-btrfs.cfg standalone on snapshot changes (journal 2026-12-20 14:41:34) without sourcing /etc/default/grub or grub.d, so GRUB_EARLY_INITRD_LINUX_STOCK is unset there and 41_snapshots-btrfs detect_microcode() finds nothing (current grub-btrfs.cfg: 0 ucode refs). Snapshot/rollback boots run on firmware 0x38. Minor; a grub-mkconfig run adds it back, the next snapshot regen drops it again.
  Confirmed the repo drop-in assumption: /usr/bin/grub-mkconfig:163 sources /etc/default/grub.d/*.cfg after /etc/default/grub, so the drop-in comment "every value here wins" is correct; live drop-in rendered mitigations=off matches the 2026-12-17 boot cmdline.
  Gap (flagged in task 171 notes, now resolved): repo installs no ucode package, so a fresh install gets no /boot/*-ucode.img and NO early loading (grub-mkconfig default and mkinitcpio hook both find nothing). Actionable: created personal/todo/183-install-ucode-package-kernel-path.md.
  Testing: no tracked-code changes (only git-ignored personal/ + docs/agents/) — make lint green; no matching test suite; code-review agents skipped (empty diff), findings verified against sources: /usr/bin/grub-mkconfig, /etc/grub.d/10_linux, 41_snapshots-btrfs, /usr/lib/initcpio/install/microcode, journalctl, /var/log/pacman.log.
