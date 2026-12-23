# HDD power management: spec

Design doc from the grill-with-docs interview (2026-12-23); implementation
splits into tasks 193-195. Facts verified against `man hdparm` (9.55,
man7) and repo recon of `lib/system.sh`, the control-center page table, and
`docs/agents/tool-docs/storage.md`.

## Problem Statement

The HDDs on this machine spin 24/7 (noise, wear, power). Today the only
spin-down settings live in hand-written udev rules with hardcoded drive model
names, and spinning a drive down by hand means a terminal plus remembering
which `/dev/sdX` is which disk.

## Solution

A root helper binary is the single privileged entry point. A udev rule hands
every rotational disk to it on add/change, and it applies a per-disk standby
timer (`hdparm -B 254 -S <S>`) read from a root-owned config; excluded disks
are skipped. A new rofi control-center page lists the rotational disks and
offers "standby now" (`hdparm -y`) and "power state" (`hdparm -C`), with
results as desktop notifications and no terminal. Configuration page rows
set, per disk, enabled/disabled and the spindown preset, plus a global
default for disks without an entry. Drive identity is the stable
`/dev/disk/by-id` name, never `/dev/sdX` and never the model string.

## User Stories

1. As a user, I want my HDDs to enter standby automatically after a period of
   inactivity, so they wear less and stay quiet.
2. As a user, I want the standby timer applied to every rotational disk
   without listing model names, so a newly added disk is covered out of the
   box.
3. As a user, I want to see the list of HDDs and their current power state in
   rofi, so I know what is asleep before acting.
4. As a user, I want to spin the disks down with one button press, so I never
   need a terminal for it.
5. As a user, I want the result of every disk action as a desktop
   notification, so nothing hides behind a terminal window.
6. As a user, I want to exclude a disk from automatic spin-down, so a disk I
   care about latency for never sleeps.
7. As a user, I want the spindown timer set per disk, so archive drives can
   sleep sooner than working drives.
8. As a user, I want a global default timer for disks without their own
   entry, so new disks get a sane setting immediately.
9. As a user, I want my settings to survive reboots, so I configure disks
   once.
10. As a user, I want disk identity by stable id, so `/dev/sdX` renaming
    between boots never breaks my settings.
11. As a user, I want the privileged path auditable (sudo allows only the
    helper), so the system gains no extra root surface.
12. As a user, I want failures (missing disk, hdparm error) as notifications
    with the message text, so I understand what happened.

## Implementation Decisions

- Privileges: sudoers grant `%wheel` NOPASSWD for the helper binary only
  (`/usr/local/sbin/dotfiles-hdd-power`, root:root 0755), checked with
  `visudo -cf` on the installer's root stage. NOT for `hdparm` directly:
  sudoers argument patterns are globs, so `hdparm -y *` would also match
  dangerous trailing flags, and device names change between boots. The
  security boundary is the helper's validation, not the sudoers pattern.
- Helper contract, subcommands: `apply [dev|all]` (read config, apply
  `hdparm -B 254 -S <S>` or skip disabled disks), `sleep <by-id>`
  (`hdparm -y`), `status [by-id|all]` (`hdparm -C`), `set <by-id> <0|1> <S>`
  (atomic config rewrite via mktemp+mv in the config dir, then apply for that
  disk).
- Helper validation before every hdparm call: config parsed as plain text
  (never `source`); `<by-id>` contains no `/`, `..` or spaces and exists in
  `/dev/disk/by-id/`; `readlink -f` resolves to a whole disk (`sd[a-z]`, not
  a partition) whose sysfs rotational flag is 1; `<S>` is an integer 0..251.
  hdparm is exec'd with a fixed argument vector, never through a shell with
  interpolation.
- Config `/etc/dotfiles/hdd-power.conf` (root:root 0644), one record per
  line: `<by-id-name> <enabled:0|1> <spindown_S:0..251>`, plus a
  `default <0|1> <S>` record for disks without their own record.
- udev rule `/etc/udev/rules.d/69-hdparm-dotfiles.rules` (root:root 0644):
  matches `ACTION=="add|change"`, block subsystem, disk devtype, `sd[a-z]`,
  and the sysfs rotational attribute == 1, then runs the helper's `apply`
  for that device. No model names, no hardcoded device list.
- All installed files (helper, config, sudoers drop-in, udev rule) ship
  through the repo's `system/` tree and the system file map in
  `lib/system.sh`, including the component-filter row and the per-destination
  validation row; no other installation mechanism exists for `/etc` and
  system files.
- rofi control-center: new Disks page lists rotational disks built from
  sysfs plus symlink resolution (no tool that could wake a spinned-down
  disk); rows for standby-now and power state call the helper via
  `sudo -n` with no terminal; results and errors, including non-zero exit
  codes, surface through the desktop notification channel the control center
  already uses. Configuration page gains per-disk enabled/disabled and
  spindown preset rows plus the global default row.
- Spindown presets in the UI: 10 min, 20 min, 30 min, 60 min, off, mapped to
  hdparm -S values 120, 240, 241, 242, 0. Note `-S 242` means 60 minutes
  (241-251 are units of 30 minutes), not 2 minutes. APM (`-B 254`) stays
  fixed and is not exposed.
- `hdparm` gets a row in the package catalog (it is absent today).
- Test seam for the helper: one env hook (`HDD_POWER_ROOT`, default `/`)
  prefixes the sysfs, by-id and config roots so tests build a fake tree;
  hdparm is stubbed on PATH.

## Testing Decisions

Tests assert external behavior only: helper subcommand outcomes and
validation rejections with a stubbed hdparm and fake sysfs tree; control-center
rows captured through the existing page-render seam with stubbed sudo and
notification tools; system file map destinations, modes and validation
through the existing map seam. Prior art: the stub-based module tests, the
control-center page test, and the system-files map test. One mutation check
per new test, red/green recorded in task notes.

## Out of Scope

SSD/NVMe handling; USB-enclosure specifics (hdparm failures on them are
harmless); a systemd system-sleep hook (ATA settings survive suspend);
polkit; exposing APM in the UI; automatic removal of the host's old
hand-written model-name rules (live verification removes them); GLOSSARY.md
entries (deferred to task 185).

## Further Notes

- On the live host the old `/etc/udev/rules.d/69-hdparm.rules` (three
  model-name rules) is superseded by the new rule; deleting it is a live
  verification step, not repo work.
- Interview record: detection by rotational flag for all whole disks
  including the system disk; values `-B 254` kept from the hand-written
  rule; per-disk timer with global default; notifications instead of
  terminal; privileges via sudoers-on-helper after the consultation brief
  confirmed option A.
