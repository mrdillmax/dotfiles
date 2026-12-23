# Stow migration: install linking via stow

Replace the installer's symlink mechanism with GNU Stow according to the
decisions recorded in 074's `notes:`, keeping the safety model intact.

## Goal

`./install.sh` links dotfiles via stow; backups, `--dry-run`, restore, and
uninstall keep working; `make lint` and `./tests/run.sh` are green.

## Subtasks

- [ ] Read the decisions in `074-stow-migration-decision.md` `notes:` first;
      do not re-derive them.
- [ ] Add `stow` to `packages/catalog.tsv` (keep the column order).
- [ ] Rewire the install path per the decision: stow invocation(s) replacing
      or wrapping `link_path`, preserving backup, `--dry-run`, and
      `record_managed` state recording.
- [ ] Keep `copy_file` for rendered configs unless the decision says
      otherwise.
- [ ] Adapt `lib/uninstall.sh` and `lib/restore.sh` to stow-managed links.
- [ ] Update tests that assert linking behavior (`tests/configs.sh`,
      `tests/restore.sh`, and any others that go red) — keep checks genuine,
      never weaken them.
- [ ] `make lint` + `./tests/run.sh`; mutation check for any new test;
      `code-review`; commit in English; move to `unverified/`.

---
date: 2026-12-13
commit: `ca477b5`
files: `bootstrap.sh lib/install.sh packages/catalog.tsv tests/stow-link.sh docs/arch-install.md docs/arch-install.uk.md`
check: After ./install.sh (or ./bootstrap.sh) on the live machine: 1) module files link as RELATIVE symlinks into the repo, no 'stow failed' error; 2) the first stow run over an existing install does not abort — old absolute symlinks are replaced by relative ones and conflicting user files are backed up under ~/.dotfiles-backup; 3) re-running ./install.sh is idempotent: 'already linked' lines, no new backups, managed.tsv does not grow; 4) uninstall and restore still work (STATE_FILE format unchanged); 5) ./install.sh --dry-run prints the plan and changes nothing.
done: Live-verified by the user 2026-12-13: install/uninstall/restore, backups, dry-run, idempotent re-run all OK.
notes: created 2026-12-08. Depends on: 074-stow-migration-decision (its
  `notes:` carry the layout and scope decisions); do not start before 074 is
  done. Hard rules apply: `install.sh` only with `--dry-run`; never
  `git push`; no generated output or `/home/<user>` paths in commits.
  Optimization task 131 (todo/) removes the unused init lines for eight *_ARG globals from install.sh:28-46 (DO_SYSTEM/FORCE stay — test-pinned; IFACE_ARG/AUTOLOGIN_USER_ARG stay — done/112 agent seams) and their reads in lib/theme.sh, lib/cursor.sh, lib/kernel.sh, lib/packages.sh. If the stow migration restructures install.sh first, 131 re-verifies its line references at pickup.
  Baseline 2026-12-13: tests/run.sh green before changes (59 files, 836 passed, 0 failed). stow is NOT installed in the sandbox (pacman: not found) but network works; 074 verified stow 2.4.1 from a tarball. Plan: real stow downloaded to /tmp/opencode for manual verification; the new test uses real stow when on PATH, else a faithful minimal stub (tests/AGENTS.md stub convention), because sandbox runs must exercise the new path without network. Interpretation note: D1 lists @FIREFOX_PROFILE_DIR@/@OBSIDIAN_VAULT@ files as staying on copy_file/render_template, but today non-.in firefox files are link_path'ed (resolved rel); keeping current behavior (manual link_path for resolved placeholders) to avoid an unrequested behavior change — stow ignores them, manual walk handles them exactly as before. Recording pass skips already-correct symlinks (no new row), mirroring link_path's early return, so STATE_FILE does not bloat per run.
  Done 2026-12-13, commit ca477b5. Mutation checks (tests/AGENTS.md): 6 mutations, every one caught by tests/stow-link.sh — (1) stow call without --no-folding: 3 FAIL, real stow only (the stub never folds; the newdir fold assertion catches it); (2) stow_ignored never ignores: 5 FAIL both modes; (3) prepass keeps conflicts: 11 FAIL both modes; (4) keep absolute self-link: 1 FAIL (migration case) both modes; (5) no state recording: 2 FAIL both modes; (6) missing-stow guard removed: 1 FAIL both modes. Restored green after each. Code reviews run (Standards + Spec subagents): no hard violations; two judgement findings fixed — the missing-stow die fired AFTER the destructive prepass (moved before it, gated on !DRY_RUN so dry-run still works without stow; new test pins the order) and docs/arch-install.md(+uk) package lists updated to include stow. Absolute self-link handling verified against real stow 2.4.1: source lib/Stow.pm find_stowed_path ('Symlink points to an absolute path, therefore it cannot be owned by Stow') and an empirical run (rc=1, 'existing target is not owned by stow', target untouched) — without the remove/recreate branch every existing link_path-era install would abort on migration. Test environment: stow is not installed in the sandbox (pacman: not found); tests/stow-link.sh uses the real stow when on PATH, else a faithful perl stub (relative links, end-anchored --ignore qr{($regex)\z}, subtree pruning, abort-on-conflict, real dirs); stub and installer verified against real stow 2.4.1 built from the GNU tarball (configure+make) in /tmp/opencode. dry-run smoke (stubbed hyprctl, all modules): rc=0, 89 '[dry-run] symlink' lines = 86 stow-plan + 3 link_path (2 theming SYMLINKS + split-monitor plugin dir) — exact expected count; 0 errors. Baseline before: 59 files/836 passed; after: 60/853. Subtask 'adapt lib/uninstall.sh/lib/restore.sh' superseded by D3 (no changes needed — STATE_FILE rows identical); their tests green. Task 131: install.sh *_ARG globals untouched, its line references stay valid. Edge verified: a package whose files are all ignored (e.g. cursor) stows with rc=0.
