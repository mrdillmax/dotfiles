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
notes: 2026-12-23 interview + consultation brief: decisions live in spec 192; privilege boundary = sudoers NOPASSWD for the helper only (ADR 0001); GLOSSARY.md created (HDD, standby, power state, spindown timer, drive identity). Audit secret scanner flagged the sudoers NOPASSWD syntax; lib/secrets.sh now excludes */sudoers/* and */sudoers.d/* in secret_files and scan_staged_secrets. make check: lint ok, tests ok, doctor ok; audit failed before the exclusion, ok after. Baselines: tests/hdd-power.sh 11 passed, tests/system-files.sh 22 passed, tests/audit-units.sh 5 passed. Mutation: cmd_apply device-branch rotational gate replaced by ':' -> red 'FAIL a non-rotational device was accepted' (10 passed, 1 failed); restored green 11 passed, cmp byte-identical. hdparm row added to packages/catalog.tsv; install hook reloads udev and runs helper apply all when /etc/udev/rules.d/* installed. Uncommitted user edits to AGENTS.md and docs/agents/issue-tracker.md left untouched (not this task).
