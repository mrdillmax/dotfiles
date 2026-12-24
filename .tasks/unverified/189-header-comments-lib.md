# Header comments: lib/ (full pass)

Same treatment as 188 for `lib/*.sh`: purpose, inputs/outputs, gotchas per
file. Inventory (2026-12-23) noted weak density in `lib/restore.sh`,
`lib/cursor.sh`, `lib/theme.sh`; `lib/install.sh` is already dense — verify
it, do not rewrite for its own sake.

- [ ] Header audit and rewrite for every file in `lib/`
- [ ] `make lint` passes

---
date: 2026-12-24
commit: `d6645e8`
files: `lib/desktop.sh lib/migrate.sh lib/menu.sh lib/monitors.sh lib/packages.sh lib/restore.sh lib/secrets.sh lib/services.sh lib/theme.sh lib/tui.sh .tasks/doing/189-header-comments-lib.md`
check: Comments-only change, nothing visible live. On the host: make lint passes and ./install.sh --dry-run completes (it sources every edited lib file).
notes: Blocked by: 185. Blocks: none.
  Blocker lifted: 185 in unverified/ (GLOSSARY.md present). Style reference = scripts/audit.sh + doctor.sh headers (purpose + rules inline), same treatment as 188. Inventory check: weak one-liner headers in desktop.sh, migrate.sh, menu.sh, monitors.sh, packages.sh, restore.sh, secrets.sh, services.sh, theme.sh, tui.sh; install.sh/system.sh/kernel.sh already dense — verify only.
  Header audit 2026-12-24: 15/25 files already carry purpose+rules headers (common.sh globals contract from ad4cdb6, cursor.sh already improved since the inventory — its 'weak' note is stale, install.sh/system.sh/kernel.sh dense as the task said). Rewrote 10 weak headers: desktop.sh (cache scope + dry-run skip), migrate.sh (version-precedence, subshell+replay-on-failure, dry-run lists), menu.sh (sudo re-exec exception, installer globals), monitors.sh (source of truth, auto-split fallback, outputs), packages.sh (catalog gating, non-interactive installs nothing, spicetify script), restore.sh (backup root, DO_SYSTEM+sudo gate, symlink removal, pre-restore backup, snapper offer lives here), secrets.sh (four consumers verified: audit.sh, doctor.sh, sync.sh, hooks/pre-commit; two scan modes + exclusions), services.sh (MODULES_ARG rule), theme.sh (wallpaper.path fallback to colors.lua, warn-not-abort, SIGUSR2), tui.sh (backend chain, ASSUME_YES and no-tty contracts). Verified claims: run_stage_as_root re-execs under sudo (lib/install.sh:684), detect_host_type/gpu readers (install.sh, doctor.sh, sync.sh), refresh_desktop_database caller (lib/install.sh:665).
  code-review (both axes): no hard violations. Spec: all 24 lib headers carry purpose+rules, install.sh verified-not-rewritten per spec. Standards findings fixed: secrets.sh 'lists the rest' reworded to the working-tree scan's additional exclusions; tui.sh globals list gained TUI_CHOICE_INDEX; menu.sh sudo re-exec qualified with 'unless already root or in dry-run'. Kept: header/inline duplication — the task spec requires headers to carry gotchas and AGENTS.md requires inline rules; 188 set the same pattern. Test baseline: make lint ok; tests/run.sh 84 files, 1350 passed, 0 failed. Pre-existing uncommitted state left untouched: 188 doing->unverified move on disk not in git (5930684 committed the fix, not the move).
