# Btrfs snapshots (snapper, snap-pac, grub-btrfs)

How automatic snapshots work around pacman transactions, and what this
repo ships.

Verified 2026-12-19 against snapper 0.13.2-2, snap-pac 3.0.1-3,
btrfs-progs 7.3-1, and wiki/Snapper (fetched).

## Automatic snapshots around pacman

- `snap-pac` makes pacman automatically use snapper to create pre/post
  snapshots of every transaction, pacman-hook driven (openSUSE YaST
  style). [3.0.1-3 | 2026-12-19 | wiki/Snapper#Wrapping pacman transactions in snapshots]
- `grub-btrfs` ships `grub-btrfsd`, a daemon (systemctl-enabled) that
  looks for new snapshots and adds them to the GRUB menu; it needs the
  optional dependency `inotify-tools`. `snap-pac-grub` (AUR) additionally
  refreshes the GRUB entries after snap-pac made the snapshots.
  [0.13.2-2 | 2026-12-19 | wiki/Snapper same section]
- Snapper's snapshots are read-only by default; booting into one requires
  making it writable or the overlay-filesystem workaround (changes then
  live in RAM only and are lost). [same]

## This repo

- Catalog rows, all `default=no` (opt-in per host): `btrfs-progs` (:14),
  `grub-btrfs` (:29, "Include btrfs snapshots in GRUB boot options"),
  `snap-pac` (:57, "Pacman hooks that use snapper to create pre/post
  btrfs snapshots like openSUSE's YaST"), `snapper` (:58).
  [repo packages/catalog.tsv:14,29,57-58]
- Host state 2026-12-19: snapper, snap-pac, btrfs-progs installed.
  [2026-12-19 | pacman -Q]
- The installer offers a pre-install snapper snapshot when snapper exists
  and has at least one config; it never creates snapper configs itself.
  [repo lib/restore.sh:261-273]
- GRUB-side regeneration after kernel updates is independent of
  snapshots: see `bootloader-uefi.md`.
- User-facing gap recorded: no doc explains the snapshot/rollback strategy
  or when to pick it (see the user-doc task at
  .tasks/unverified/178-user-doc-gaps-arch-wiki-audit.md).
