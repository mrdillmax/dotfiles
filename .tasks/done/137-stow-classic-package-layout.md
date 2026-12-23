# Stow: classic package layout (module dir = package)

Restructure modules so each module directory is itself the stow package —
the classic GNU Stow tree — replacing the `modules/<name>/home/...` layout
that 075 (commit ca477b5) implemented. The user chose the classic layout on
2026-12-13, overriding 074 D2; every other 074 decision (D1 scope, D3
safety model, D4 ignore semantics, D5 packaging) stays in force.

Target end state: per module, `stow --no-folding <ignores> -d
"$DOTFILES_DIR/modules" -t "$REAL_HOME" "$name"`; package name = module
name; no `home/` level; backups, STATE_FILE, `--dry-run`, restore and
uninstall keep their current semantics.

## Current state (verified 2026-12-13, post-075)

- `lib/install.sh`: `stow_module_files` walks `modules/<name>/home` and
  stows with `-d "$DOTFILES_DIR/modules/$name" -t "$REAL_HOME" home`;
  `STOW_IGNORE_TAILS` covers the `.in` and `@FOO@` tails; a prepass backs
  up and clears every conflict; a recording pass appends STATE_FILE rows.
  `install_module_files` keeps `link_path` for module.conf SYMLINKS and the
  split-monitor-workspaces plugin dir (early return, never stows).
- Non-dotfile files at module roots today: `module.conf` (every module),
  `uwsm/env.common` + `uwsm/env-hyprland.common`,
  `split-monitor-workspaces/plugin/`. uwsm and smw have no `home/` today;
  `install_module_files` skips them via the `[[ -d $root ]]` guard on
  `modules/<name>/home` — the restructure removes that guard's effect, so
  ignore tails must cover their files or stow would link `~/.env.common`
  and friends.
- `modules/<name>/home` references: lib/{install,restore,secrets,firefox,
  menu}.sh, scripts/{mouse-tune,audit,sync,modules-doc}.sh, ~12 test files
  (incl. tests/stow-link.sh), root AGENTS.md conventions, modules/AGENTS.md
  (git-ignored; rewritten by 078 for the current layout).
- `VERSION` is 1; `migrations/0001-managed-tsv-v2.sh` is the only
  migration; the installer applies migrations before writing config.

## Subtasks

- [ ] Inventory: list every module's non-package files and which modules
      actually have `home/`; confirm the ignore list below is complete.
- [ ] Extend `STOW_IGNORE_TAILS` so never-link files are skipped by stow,
      the prepass and the recording pass alike: `module.conf`, uwsm
      `env.common`/`env-hyprland.common`, and defensively `plugin/`. Verify
      with real stow that a package whose files are all ignored stays a
      no-op (075 verified this edge for cursor).
- [ ] Move the trees: `git mv` each `modules/<name>/home/*` up one level
      and remove the empty `home/` directories, keeping git history.
- [ ] Retarget `stow_module_files` + `install_module_files`: package root
      `modules/<name>`, stow invocation `-d "$DOTFILES_DIR/modules" -t
      "$REAL_HOME" "$name"`; keep the per-module call, prepass, recording
      pass and dry-run behavior. Update tests/stow-link.sh for the new
      invocation (stub fidelity: stow dir `modules/`, package = module
      name).
- [ ] Update every `modules/<name>/home` reference in lib, scripts and
      tests — grep for `home/` until clean; `lib/restore.sh`
      `restore_module_for_target` must map targets via the new root.
- [ ] Bump `VERSION` to 2 and add `migrations/0002-stow-classic-layout.sh`
      per migrations/AGENTS.md: rewrite the STATE_FILE `source` column
      old→new paths, idempotent, `backup_path` first. Stale symlinks into
      old paths self-heal on the next install prepass; the migration only
      fixes STATE_FILE so uninstall/restore stay correct before a reinstall.
- [ ] Update docs: root AGENTS.md conventions line (`modules/<name>/home`
      mapping), modules/AGENTS.md mechanism text (078), any other doc
      referencing `home/`.
- [ ] `make lint` + `./tests/run.sh` (green baseline: 60 files, 853
      passed); mutation check for changed test assertions (keep a copy of
      the file before mutating and restore from that copy); `code-review`;
      commit in English; move to `unverified/` with a live `check:`: after
      `./install.sh` on the live machine, module links are relative into
      `modules/<name>/...`, STATE_FILE sources carry the new paths, and
      uninstall/restore still work.

---
date: 2026-12-18
commit: `b18b000`
files: `lib/ scripts/ tests/ migrations/0002-stow-classic-layout.sh VERSION modules/ .gitignore THIRD_PARTY.md README.md README.uk.md`
check: 1. After ./install.sh on the live machine, module links carry the new layout: readlink ~/.config/hypr/hyprland.lua resolves inside modules/hypr/.config/hypr/hyprland.lua (no home/ level), and the same for a ~/.local/bin script.
  2. The STATE_FILE (managed.tsv) source column has no /modules/<name>/home/ paths left: grep -c '/modules/[^/]*/home/' ~/.local/state/dotfiles/managed.tsv answers 0 (migration 0002 ran on the first install after the update; the stored version is 2).
  3. Uninstall and restore still work: an uninstall dry-run (or the control-center uninstall page) lists module rows again, and a backup restore spot-check succeeds.
done: Verified live 2026-12-18: module links resolve into modules/<name>/... without a home/ level, managed.tsv carries no old home/ sources, uninstall/restore list module rows.
notes: Depends on: 075-stow-migration-installer (ca477b5, in unverified/) —
  this task retargets its implementation. Overrides 074 D2 (user decision
  2026-12-13: classic layout); 074 D1/D3/D4/D5 remain in force. 078's
  modules/AGENTS.md text describes the current layout and is re-updated by
  the docs subtask above; the user's live check of 078 should happen after
  this task lands, or the text gets rewritten twice. Task 131 (todo/)
  references install.sh line numbers — re-verify at its pickup, as its own
  notes already say. Hard rules apply: `install.sh` only with `--dry-run`;
  never `git push`; no generated output or `/home/<user>` paths in commits.
  Tooling note: stow is NOT installed in the ai-box sandbox (pacman: not found) and /tmp starts empty each run, so rebuild it per session: curl -O https://ftp.gnu.org/gnu/stow/stow-2.4.1.tar.gz && tar xzf stow-2.4.1.tar.gz && cd stow-2.4.1 && ./configure --quiet && make; bin/stow exists only after configure, and the built module needs -I lib: perl -I lib bin/stow. Same recipe 074 and 075 used (their notes).
  Baseline (2026-12-17): make lint ok; ./tests/run.sh 75 files, 1150 passed, 0 failed (the task body's 60/853 figure is stale). Inventory: modules without home/: dunst, hyprtools, workspaces-split (module.conf only), uwsm (module.conf + env.common + env-hyprland.common), split-monitor-workspaces (module.conf + plugin/). All other 28 modules: module.conf + home/ only. No *.common files and no plugin* dirs under any home/ tree, so ignore tails '.common' and 'plugin' cannot over-match today; the only @FIREFOX_PROFILE_DIR@ tree is modules/apps/home/.config/mozilla/firefox/@FIREFOX_PROFILE_DIR@ (5 plain .css/.js files, linked via link_path, NOT rendered) — the second loop's else-branch link_path is live, so the render loop must skip repo-only tails explicitly, not turn the else-branch into a skip. hooks/pre-commit lookbehinds cite modules/<name>/home/ examples but their regex is layout-independent and tests/pre-commit.sh asserts those string forms pass; left unchanged. scripts/sync.sh sources only common/secrets/tui; sync_entries will source lib/install.sh (source-safe) and skip stow_repo_only files, keeping one source of truth for the tails.
  Results (2026-12-17): tests green — 75 files, 1154 passed, 0 failed with REAL stow 2.4.1 (it IS on PATH at /usr/bin/stow now; the build recipe in the original notes is obsolete), and stub mode verified separately with a PATH farm (25/25). Mutation checks: (A) removed the stow_repo_only skip from the install_module_files render loop -> stow-link.sh red (repo-only leak: module.conf/fragment.common/plugin linked, 3 state rows), restored -> green; (B) migration awk slash+6 -> slash+5 -> migrations.sh red (0002 rewrite), restored -> green (14/0). Real-stow no-op verified by hand: packages whose files are all ignored (uwsm module.conf+*.common, smw module.conf+plugin/) -> rc=0, empty target. ./install.sh --dry-run (hyprctl stubbed, HOST_NAME=desktop GPU_PROFILE=nvidia) completes: links target modules/<name>/... with no home/ level, no module.conf/.common leaks. Dev bug caught and fixed before tests: the 0002 awk rewrite initially dropped the '/' between module name and rel (modules/hypr.config/...). Module scripts with layout-bound relative paths fixed: idle-dim.sh panel fallback (../../../../hypr/home -> ../../../hypr), control-center + monitor-layout ROOT walk (5 -> 4 levels up). THIRD_PARTY.md, record.sh header comment, README(.uk), root AGENTS.md, modules/AGENTS.md, tool-docs updated; docs/modules.md regenerates byte-identical. hooks/pre-commit lookbehinds left unchanged (layout-independent, tests assert those string forms). PRE-EXISTING bug found, NOT fixed here (todo 158): tests/greeter.sh runs greeter.sh without pinning XDG_STATE_HOME/HOME, writing the live ~/.local/state/dotfiles/greeter.log (baseline run at 02:13 did it too, before any edit).
  make check (2026-12-17): lint ok, test ok, doctor ok, audit FAILED on a PRE-EXISTING issue unrelated to this task: scripts/check-task-files.sh reports duplicate ids 133 (two unverified/ task files from earlier sessions). Recorded as todo 159; audit was already failing before this change (both 133 files predate it). Also recorded todo 158 (greeter test state leak).
  Code review (2026-12-17, parallel Standards+Spec subagents): Spec — every subtask implemented, no missing requirement; only finding was the dolphinrc [Search] hunk (scope creep). Standards — one hard violation, FIXED: the 0002 awk match was not anchored to the <name>/ segment, so a new-layout source containing a home/ directory below the module (modules/<m>/.config/app/home/x) would be rewritten on the first run (corruption) — breaches migrations/AGENTS.md idempotency; now anchored to the first slash + a literal 'home/' segment check in both the detect and the rewrite pass, with a nested-home fixture row in tests/migrations.sh; mutation check (un-anchor) -> 2 failed, restored -> 14/0 green. Minor: sync.sh sourcing comment reworded (guard sets a global). Kept: hooks/pre-commit comment + fixture (layout-independent regex machinery, tests assert those string forms) and the 0001-style detect-then-rewrite awk shape. dolphinrc: the [Search] What=FileContents addition is the USER's pre-existing uncommitted change (file mtime 2026-12-15, before this task; all other content-differing renames are my path fixes) — excluded from the commit via save/HEAD-content/add/restore; it stays as an unstaged working-tree change. Final: make lint ok; ./tests/run.sh 75 files, 1154 passed, 0 failed; make check lint/test/doctor ok, audit fails only on the pre-existing duplicate-133 (todo 159).
