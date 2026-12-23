# Stow migration: scope and layout decision

Decide what "move the repo onto Stow" means for this codebase before any
code changes: layout, scope, and compatibility with the current safety model.

Current state (verified in the tree):

- `install.sh` (~1170 lines) + `lib/common.sh`: `link_path()` symlinks repo
  files into `$HOME`, backs up replaced files under
  `~/.dotfiles-backup/<timestamp>/`, records state via `record_managed`
  (STATE_FILE with digest and backup path), and honors `--dry-run`.
- `copy_file()` installs rendered configs: matugen templates,
  `render_monitors` (`lib/monitors.sh`), `@IFACE@`/`@USER@` placeholders
  (`lib/system.sh`) — content is generated, so it cannot be a plain symlink.
- Layout: `modules/<name>/home/...` maps to `$HOME` (32 modules);
  `module.conf` declares `PACKAGES`/`SERVICES`/`REQUIRES`.
- `lib/uninstall.sh` and `lib/restore.sh` rely on the STATE_FILE.
- Tests run against a temporary `$HOME` with stubbed system tools.

## Goal

A recorded decision (in this task's `notes:` — the repo has no `docs/adr/`)
covering package layout, scope, and safety-model compatibility, so 075 can
start without re-deriving it.

## Subtasks

- [x] Interview at pickup: resolved autonomously (no interview possible in
      autonomous mode); the answer is forced by repo constraints — see notes
      D1/D2. The one preference item the user may override: layout (D2).
- [x] Verify Stow behavior against its docs/man (`stow --help`, `man stow`):
      done against GNU Stow 2.4.1 (source + live experiments, see notes).
- [x] Decide the package layout: keep `modules/<name>/home/...`, stow per
      module; reason in notes D2.
- [x] Decide how backups, STATE_FILE recording, restore/uninstall, and
      `--dry-run` semantics coexist with stow — notes D3.
- [x] Decide which files stay on `copy_file` (rendered) and which move to
      stow symlinks — notes D1/D4.
- [x] Record every decision in `notes:` (persistence rule).

---
date: 2026-12-13
commit: `none (decision-only)`
files: `none (task file only)`
done: Decision recorded and user-reviewed: hybrid scope (stow symlinks for plain files, copy_file for rendered content) with the classic stow layout (module dir = package root) chosen by the user, overriding D2's current layout; D1/D3/D4/D5 remain in force. Restructure implementation split out to personal/todo/137-stow-classic-package-layout.md; 075 and 078 stay as implemented under the old D2 layout.
notes: created 2026-12-08 from the user request to move the repo onto Stow.
  No existing task covers Stow (grep found none). `stow` is not yet in
  `packages/catalog.tsv`. Depends on: nothing; unblocks
  075-stow-migration-installer.
  DECISION 2026-12-13 (autonomous run). Verified against GNU Stow 2.4.1 — the
  Arch extra package `stow` 2.4.1-1 (perl-only dep) and the GNU tarball built in
  /tmp (run via `perl -I lib bin/stow`): man stow.8 / doc/stow.texi plus live
  experiments on fake repo/target trees. Findings below; 075 implements them.

  D1. Scope: hybrid, not full replacement.
    stow only creates symlinks to files inside the package tree; generated
    content cannot be stowed and stays on copy_file/render_template: the 18
    modules/**.in templates, @FIREFOX_PROFILE_DIR@/@OBSIDIAN_VAULT@ path files,
    render_monitors (monitors.lua, monitors.conf.sh), render_uwsm (uwsm env),
    hosts/$HOST_NAME/input.lua, dock conf (lib/dock.sh), wallpaper asset/state
    (lib/wallpaper.sh), /etc files (lib/system.sh @IFACE@/@USER@).
    stow replaces the per-file link_path walk in install_module_files for plain
    files under modules/<name>/home. link_path stays in the tree for the two
    cases stow cannot express: the split-monitor-workspaces plugin directory
    link, and module.conf SYMLINKS (absolute targets outside the repo, e.g.
    theming's /usr/share gtk files).

  D2. Layout: keep modules/<name>/home/...; no restructure.
    Verified working: `stow --no-folding -d modules/<name> -t "$REAL_HOME" home`
    (package name is `home` for every module).
    - Slashes are not permitted in package names (verified, rc=2), so one stow
      invocation per module; always pass -t, whose default is the stow dir's
      parent (= modules/, wrong here). Never rely on $STOW_DIR.
    - --no-folding is mandatory. Default stow folds a whole subtree into one
      symlink when the target dir is absent (verified: ~/.config/hypr became a
      single link into the repo; on a bare target even .config itself folds).
      A rendered copy_file into a folded dir would write into the repo through
      the directory symlink. --no-folding reproduces the current model: real
      parent dirs + per-file links.
    - module.conf stays outside the package root, so nothing extra needs
      ignoring.
    - Classic restructure (module dir = package root) would need ignore rules
      for module.conf/plugin/env files and would touch 32 modules + tests +
      docs for no functional gain; rejected. Revisit only if the user prefers
      it (this is the one preference item, not an architectural necessity).

  D3. Safety-model coexistence (backup / STATE_FILE / restore / uninstall / dry-run).
    - Never use --adopt: it moves existing target files INTO the repo package
      dir (manual: "intended to alter the contents of your stow directory"),
      dirtying git and violating the no-generated-files rule.
    - Pre-pass per module (new): walk the package tree with the same ignore
      rules; for each file, if the target exists and is not a symlink to it
      (plain file, foreign symlink, or real dir where a file belongs), run
      backup_path on it and remove it. Verified: stow aborts ALL operations on
      any such conflict ("All operations aborted.", rc=1, target untouched), so
      conflicts must be cleared before stow — exactly what link_path does per
      file today.
    - Then: `stow --no-folding <ignores> -d modules/<name> -t "$REAL_HOME"
      home`; die on rc!=0. No partial state: the two-phase deferred algorithm
      was verified (conflict -> nothing changes).
    - Recording pass (new): after a successful stow, walk the same tree and
      record_managed "link" dst src - <original-from-pre-pass> per file, so
      STATE_FILE v2 stays identical and lib/uninstall.sh + lib/restore.sh need
      no changes. Uninstall stays manifest-driven and restores backed-up
      originals; stow -D only removes links and restores nothing, so it is not
      used by uninstall. cleanup_deselected_module_units stays as-is.
    - --dry-run: do not call stow at all. The pre-pass walk already enumerates
      every planned link and backup; log them in the current "[dry-run]
      symlink ..." format. stow -n would report conflicts for files the
      pre-pass would clear, which misleads. (stow -n -v stays useful manually.)
    - stow creates RELATIVE symlinks; link_path created absolute ones.
      readlink -f comparisons (uninstall, cleanup_deselected_module_units) are
      unaffected; tests asserting raw link targets need updating.
    - Keep the ignore patterns in one lib array shared by the stow args, the
      pre-pass and the recording pass, so the render/link split cannot drift.

  D4. Ignore patterns (CLI --ignore semantics verified in stow source/experiments).
    - CLI --ignore is a raw Perl regex matched against the package-relative
      path, anchored at the end ((?^:(...)\z) seen in --verbose=4 debug).
      `\.in$` skips templates.
    - Placeholder dirs need escaped at-signs: --ignore='\@FIREFOX_PROFILE_DIR\@'
      (and the same for @OBSIDIAN_VAULT@, which install_module_files already
      supports though no current path uses it). Unescaped @FOO@ interpolates as
      an empty Perl array plus a literal @ (verified) and matches ANY path
      ending in @ — it works for these names only by accident.
    - An ignored dir node skips its whole subtree (verified: user.js under an
      ignored @FIREFOX_PROFILE_DIR@ was not stowed).
    - No cross-module path duplicates exist today (verified: find | uniq -d
      over modules/*/home is empty), so --override/--defer are not needed;
      re-check when adding modules that share target paths.

  D5. Packaging and tests for 075.
    - Add `stow` to bootstrap.sh BASE_PACKAGES (currently: base-devel git curl
      jq gum networkmanager) and to packages/catalog.tsv (suggest: System,
      pkg, yes, any, any; column order per repo convention).
    - install.sh must die with a clear message when stow is missing.
    - Real stow is pure perl and runs in the sandbox — prefer running it
      against the temp $HOME in tests over stubbing it; update link-target
      assertions per D3 (relative vs absolute).
    - Optional follow-ups, out of 075 scope: `stow -R` restow would prune links
      left by renamed repo files (the current installer leaves them dangling);
      chkstow could feed scripts/doctor.sh bad-link detection.
  failed rc=0, see personal/logs/074-stow-migration-decision.log
  UPDATE 2026-12-13: the user reviewed the decision and chose the classic stow layout (module dir = package root, no home/ level), overriding D2. 075 (ca477b5, unverified/) and 078 were implemented under D2's current layout; the restructure is now task personal/todo/137-stow-classic-package-layout.md. D1, D3, D4 and D5 remain in force for 137.
