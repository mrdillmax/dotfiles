# Bootloader: GRUB on UEFI

GRUB/efibootmgr facts for this repo's UEFI installs, and how the repo
regenerates the boot config.

Verified 2026-12-19 against grub 2:2.16-1, efibootmgr 18-4, and wiki/GRUB
(fetched). Wiki pages `Systemd-boot` and an efibootmgr-specific page were
NOT fetched 2026-12-19 (rate limit).

## UEFI boot entries (efibootmgr)

- The installation media must be booted in UEFI mode, otherwise
  `efibootmgr` cannot add the GRUB UEFI boot entry; booting a UEFI disk
  also requires an EFI system partition.
  [2:2.16-1 | 2026-12-19 | wiki/GRUB#Installation]
- `grub` is the boot loader; `efibootmgr` is what the GRUB install script
  uses to write boot entries into NVRAM. [same]
- `grub-install` also creates a firmware boot entry (named "GRUB"); it
  fails when NVRAM entries are full or the firmware locks the boot order
  (e.g. a Thinkpad "Boot Order Lock" setting); remove stale entries with
  `efibootmgr` to make room. [2:2.16-1 | 2026-12-19 | wiki/GRUB#Installation]
- Installed on host: grub 2:2.16-1, efibootmgr 18-4. [2026-12-19 | pacman -Q]

## Generating and regenerating grub.cfg

- `grub-mkconfig -o /boot/grub/grub.cfg` regenerates the menu from
  `/etc/default/grub` plus drop-ins.
  [2:2.16-1 | 2026-12-19 | wiki/GRUB#Generate the main configuration file]
- Repo drop-in: `/etc/default/grub.d/99-dotfiles.cfg` — grub-mkconfig
  reads it after `/etc/default/grub`, so "every value here wins"; it
  carries GRUB_TIMEOUT and the kernel parameters for the nvidia/hybrid
  profiles plus the GRUB theme, and the installer copies it only for those
  two profiles. [repo lib/system.sh:72-80;
  /etc/default/grub.d/99-dotfiles.cfg header]
- Kernel changes: the unattended kernel path (`install_kernel_auto`)
  regenerates both GRUB and mkinitcpio so the new kernel stays bootable,
  warning on failure ("the new kernel may be missing from the boot menu");
  interactive kernel paths never run them automatically.
  [repo lib/kernel.sh:9-13,355-359]
- `grub-hook` (AUR, catalog `default=no`) is the pacman-hook alternative:
  update GRUB automatically after a kernel update.
  [repo packages/catalog.tsv:30; pacman -Si grub-hook: not in sync DB 2026-12-19]
- `grub-btrfs` (catalog, `default=no`) adds btrfs snapshots to the GRUB
  boot menu — see `btrfs-snapshots.md`. [repo packages/catalog.tsv:29]

## Scope

- The repo standardizes on GRUB: no `systemd-boot` reference exists in
  `lib/`, `modules/`, `install.sh`, or `packages/` (grep 2026-12-19), and
  the snapshot tooling shipped is GRUB-specific (`grub-btrfs`).
  [repo grep 2026-12-19]
