# make check live FAILs: stale battery-alert unit, missing brightnessctl

Live `make check` on desktop (host desktop, 2 monitors) fails two
targets even though the 022 changes (sandbox-friendly make check,
monitor comment filter) work: all four targets run, summary prints,
monitor-name check PASSes, lint/test green.

Two live FAILs remain, both state issues outside commit 218aae4:

1. **audit (systemd unit verify)**: `battery-alert.service` exists in
   `~/.config/systemd/user/` but references missing
   `~/.local/bin/battery-alert.sh`. The battery module is skipped on
   desktop (no `/sys/class/power_supply/BAT*`), so the unit is stale
   (or from an explicit `--modules` install). Decide: remove the stale
   unit live, and/or have install/uninstall clean up units of
   deselected modules so audit passes.
2. **doctor**: `missing packages for installed modules:
   osd:brightnessctl idle:brightnessctl`. The osd/idle modules are
   installed but `brightnessctl` is not; desktop has no backlight
   hardware at all. Decide: install the package, or gate
   `brightnessctl` out of osd/idle PACKAGES on backlight-less hosts.

After the fix, `make check` must exit 0 on the live machine.

- [ ] `lib/modules.sh`: add `module_pkg_needs()` — brightnessctl requires
      `/sys/class/backlight/*` (BACKLIGHT_SYSFS test seam, BAT_DIR precedent).
- [ ] `lib/install.sh` `add_module_packages` + `scripts/doctor.sh`: honour
      `module_pkg_needs` so osd/idle stop demanding brightnessctl on
      backlight-less hosts (installer and doctor agree).
- [ ] `scripts/audit.sh`: verify only the units of modules installed on this
      host (managed.tsv rows whose path still exists, doctor-style symlink
      fallback, warn-skip without state).
- [ ] `lib/install.sh`: `cleanup_deselected_module_units` — remove repo
      symlinks of deselected modules' units (backup, disable, reload);
      identical plain copies are reported, never deleted.
- [ ] Tests: `tests/audit-units.sh`, `tests/module-package-gate.sh`
      (+ doctor integration), mutation checks; `make lint` + `make check`.
- [ ] Live: user pulls, runs the installer (cleanup heals the stale unit),
      then `make check` must exit 0.

---
date: 2026-12-12
commit: `1f11895`
files: `lib/install.sh lib/modules.sh scripts/audit.sh scripts/doctor.sh tests/audit-units.sh tests/module-package-gate.sh tests/unit-cleanup.sh`
check: 1) git pull, then ./install.sh (menu → 2. Configuration files): a stale battery-alert.service symlink is removed automatically ('removed stale unit of deselected module battery'); a plain copy is only reported ('stale copy ... remove it manually') — remove it with the printed rm if so. Check its type first: ls -la ~/.config/systemd/user/battery-alert.service. 2) make check: all four targets ok, exit 0 — audit's systemd section verifies only installed modules' units, doctor no longer fails on osd/idle:brightnessctl. 3) ./scripts/doctor.sh: no 'missing packages' FAIL (brightnessctl is gated off on backlight-less hosts).
done: Verified live 2026-12-12: make check exits 0 on the desktop; both original FAILs (audit unit verify, doctor brightnessctl) are gone.
notes: Found during live verification of 022 (commit 218aae4).
  Warnings (pacnew, GTK4 symlink, waybar reload) are acceptable
  noise; only the two FAILs block. See task 022 notes for context.
  2026-12-12 diagnosed (sandbox). Audit FAIL mechanism reproduced: audit verifies the REPO unit files (find modules/ -name '*.service'); systemd-analyze verify expands %h in battery-alert.service to $HOME/.local/bin/battery-alert.sh, which does not exist on desktops (battery module is hardware-skipped), so verify exits 1. Removing the live unit alone cannot fix audit — audit must skip units of modules not installed on this host. Origin of the live unit: doctor FAILed only on osd/idle:brightnessctl, NOT on battery:power-profiles-daemon — so doctor did not count battery as installed (no managed.tsv row for it); the live unit is therefore not framework-managed (pre-framework leftover, copy or old symlink). Cannot confirm symlink vs copy from the sandbox (live $HOME hidden). Decisions: (1) audit verifies only units of modules installed on this host — managed.tsv rows whose recorded path still exists, plus doctor-style symlink fallback when nothing is recorded; no state -> warn-skip (mirrors doctor). (2) installer gains cleanup_deselected_module_units: removes repo-symlink units of deselected modules (backup, disable --now, daemon-reload); a byte-identical plain copy is only reported, never deleted (uninstall stays conservative about non-symlinks). (3) brightnessctl gated via module_pkg_needs() in lib/modules.sh (BACKLIGHT_SYSFS seam, default /sys/class/backlight, BAT_DIR precedent); applied in add_module_packages and doctor's package check; uninstall_remove_packages untouched (gated pkg is never installed on gated hosts, laptop behavior unchanged). (4) battery module itself keeps PACKAGES=(power-profiles-daemon): the module is already hardware-skipped. Tests: new tests/audit-units.sh (stubbed systemd-analyze, temp HOME+state, AI_BOX unset) and tests/module-package-gate.sh (seam-driven, deterministic on any host) + doctor integration assertion.
  2026-12-12 implemented. lib/modules.sh: BACKLIGHT_SYSFS seam + module_pkg_needs() (brightnessctl needs /sys/class/backlight/*). lib/install.sh: add_module_packages honours the gate; new cleanup_deselected_module_units (repo symlinks of deselected modules removed with backup+disable+daemon-reload; byte-identical plain copies reported only; called unconditionally from install_selected_modules). scripts/doctor.sh: sources lib/modules.sh, package check honours the gate. scripts/audit.sh: systemd section verifies only units of modules installed on this host (managed.tsv rows whose path exists, doctor-style symlink fallback, warn-skip without state). Gotcha hit: a glob modules/*/home/ in lib/install.sh tripped audit's hardcoded-home-path check (the * before /home/); reworked to a per-module loop matching the repo's modules/$name/home convention. Tests: new tests/module-package-gate.sh (seam-driven unit+installer+doctor, deterministic on any host), tests/audit-units.sh (stubbed systemd-analyze, AI_BOX=0), tests/unit-cleanup.sh (harness pattern per waybar-restart.sh); all mutation-checked red/green. Sandbox: make check all four targets ok; ./install.sh --dry-run (hyprctl stub) completes and queues no brightnessctl (gate active in the real flow).
  2026-12-12 review prep: diff = lib/modules.sh (module_pkg_needs + BACKLIGHT_SYSFS), lib/install.sh (gate in add_module_packages + cleanup_deselected_module_units), scripts/audit.sh (unit verification filtered by installed modules), scripts/doctor.sh (gate in package check), 3 new tests. Sandbox gates green: make check (lint/test/audit/doctor), install dry-run ok. Pending: code-review findings, commit, move to unverified.
  2026-12-12 code-review (Standards+Spec subagents). Standards: no hard violations; mutation-check open item answered (all three test files mutation-checked red/green, recorded above); test-scaffolding duplication overridden by tests/AGENTS.md standalone convention; audit/doctor detection duplication kept deliberately — doctor.sh and audit.sh already duplicate pacnew/kernel/DKMS sections, and the copies differ (audit adds the liveness check); a shared helper would also change doctor behaviour beyond this task. Spec: found one real bug — a narrowed run (MODULES_ARG=cursor via menu_action_cursor) would prune units of still-installed modules; fixed: cleanup_deselected_module_units returns early when MODULES_ARG is set (only a full install knows the complete intended set); new test case 'a narrowed run leaves the other modules' units alone', mutation-checked red/green. Also fixed the audit comment that overstated doctor parity ('doctor's detection plus a liveness check'). Accepted-as-is: dry-run warn wording matches the existing cleanup_split_monitor_plugin pattern; dangling unit symlinks are covered when the target's parent dir exists (GNU readlink -f resolves those; verified) — only parent-missing links are unattributable and doctor's broken-symlink check still reports them. Post-fix: make check all four targets ok; lint ok.
