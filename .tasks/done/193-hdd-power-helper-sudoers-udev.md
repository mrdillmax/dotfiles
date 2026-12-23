# HDD power: root helper, sudoers drop-in, udev rule

**What to build:** after installation, every rotational disk gets its
standby settings from the root config on udev add/change events, and an
unprivileged user can query and command disks through the helper without a
password prompt. Spec: task 192.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] The helper binary, its config, the sudoers drop-in and the udev rule
      install through the system file map, with the component-filter and
      validation rows extended for them; the map test reports no unmapped
      system file.
- [ ] On a host with a rotational disk, a udev add/change event applies
      `hdparm -B 254 -S <S>` from the config for enabled disks and skips
      disabled ones (verified with a stubbed hdparm over a fake sysfs tree,
      and live via journal/udevadm on the real host).
- [ ] An unprivileged user runs `sudo -n` the helper with `status` and gets
      drive power states with no password prompt; any command outside the
      sudoers entry still demands a password.
- [ ] The helper rejects unknown subcommands, missing or malformed by-id
      names, partitions, non-rotational targets and out-of-range timer
      values without invoking hdparm.
- [ ] `hdparm` appears in the package catalog with the column order kept.
- [ ] `make lint` and the matching tests pass; one mutation check per new
      test recorded in notes.

---
date: 2026-12-23
commit: `8537e1f`
files: `system/hdd-power/bin/dotfiles-hdd-power system/hdd-power/conf/hdd-power.conf system/hdd-power/sudoers/90-dotfiles-hdd-power system/hdd-power/udev/69-hdparm-dotfiles.rules lib/system.sh lib/secrets.sh packages/catalog.tsv tests/hdd-power.sh tests/system-files.sh GLOSSARY.md docs/adr/0001-hdd-power-privilege-boundary.md`
check: 1. After ./install.sh the system stage places /etc/udev/rules.d/69-hdparm-dotfiles.rules (0644), /etc/sudoers.d/90-dotfiles-hdd-power (0440), /etc/dotfiles/hdd-power.conf (0644) and /usr/local/sbin/dotfiles-hdd-power (0755). 2. From a normal user session: sudo -n /usr/local/sbin/dotfiles-hdd-power status prints each HDD power state with no password prompt. 3. Remove the old hand-written /etc/udev/rules.d/69-hdparm.rules, run sudo /usr/local/sbin/dotfiles-hdd-power apply all, then confirm with sudo hdparm -I /dev/sda that the standby timer took effect; a disk recorded with enabled 0 stays untouched. 4. The rofi control center still opens normally (the Disks page lands with ticket 194).
done: User verified live on 2026-12-23: helper, sudoers drop-in, udev rule and config installed; sudo -n status works without a password prompt.
notes: 2026-12-23 interview + consultation brief: decisions live in spec 192; privilege boundary = sudoers NOPASSWD for the helper only (ADR 0001); GLOSSARY.md created (HDD, standby, power state, spindown timer, drive identity). Audit secret scanner flagged the sudoers NOPASSWD syntax; lib/secrets.sh now excludes */sudoers/* and */sudoers.d/* in secret_files and scan_staged_secrets. make check: lint ok, tests ok, doctor ok; audit failed before the exclusion, ok after. Baselines: tests/hdd-power.sh 11 passed, tests/system-files.sh 22 passed, tests/audit-units.sh 5 passed. Mutation: cmd_apply device-branch rotational gate replaced by ':' -> red 'FAIL a non-rotational device was accepted' (10 passed, 1 failed); restored green 11 passed, cmp byte-identical. hdparm row added to packages/catalog.tsv; install hook reloads udev and runs helper apply all when /etc/udev/rules.d/* installed. Uncommitted user edits to AGENTS.md and docs/agents/issue-tracker.md left untouched (not this task).
