# Stow migration: docs and usage text

Update everything that documents the install flow to describe the stow-based
mechanism, and prepare the live-verification checklist for the user.

## Goal

No doc or help text describes the pre-stow linking mechanism; the user gets a
short checklist to verify the migration live after `./install.sh --dry-run`.

## Subtasks

- [x] Update `modules/AGENTS.md` (still says files are installed with
      `link_path`/`copy_file`) — done: rewritten around stow (one
      `--no-folding` run per module) plus the three off-stow cases.
- [x] Update `README.md`, `README.uk.md`, and `docs/modules.md` where they
      describe installation — verified 2026-12-13: nothing stale; the
      READMEs only say "links them into your home directory" (true under
      stow) and `docs/modules.md` is generated from `module.conf` with no
      install text. No change; both languages stay in sync.
- [x] Update `install.sh` `usage()` and any control-center/menu strings that
      mention the linking mechanism — verified: none describe the old
      mechanism; the menu item "link dotfiles and enable user services" is
      still accurate under stow.
- [x] Grep for stale references (`link_path` in docs, old install
      instructions) so none survive — grep clean: `link_path`/`copy_file`
      survive only in lib code (still used per 074 D1) and tests.
- [ ] `make lint` + `./tests/run.sh`; `code-review`; commit in English; move
      to `unverified/` with a `check:` checklist for the live run — lint ok
      and 60/853 tests green; no commit and no `unverified/` move: the only
      change is in git-ignored `modules/AGENTS.md` (task-files.md: such
      tasks skip `unverified/` and close as `done` with `commit: none`
      after the user verifies). Checklist for the user: see `notes:`.

---
date: 2026-12-13
commit: `none`
files: `modules/AGENTS.md`
done: modules/AGENTS.md rewritten around the stow mechanism; README/docs/usage/menu text verified clean; no commit — the change lives in a git-ignored file.
notes: created 2026-12-08. Depends on: 075-stow-migration-installer (docs
  must describe the mechanism that actually ships).
  Survey 2026-12-13 (post-075, commit ca477b5): the only stale mechanism text in the repo is modules/AGENTS.md:8-10 ('installed with link_path (symlink) or copy_file'). Grep evidence: link_path survives only in lib code (common.sh definition; install.sh plugin-dir, placeholder-path and module.conf SYMLINKS walks — all still link_path per 074 D1), tests, and that AGENTS.md line. README.md/README.uk.md say 'the installer links them into your home directory' — still true under stow (stow creates the symlinks); no mechanism-level text, control-center Docs page opens the README on GitHub, so no change needed there. docs/modules.md is generated (scripts/modules-doc.sh from module.conf DESCRIPTIONs; docs/AGENTS.md: edit sources, not output); no module.conf mentions linking (grep) — no change. install.sh usage(), bootstrap.sh usage (stow listed, done in 075), lib/menu.sh item '2. Configuration files|link dotfiles and enable user services' and control-center strings: no stale mechanism text; wording stays accurate under stow. Mechanism facts for the AGENTS.md rewrite (lib/install.sh): stow --no-folding -d modules/<name> -t $REAL_HOME home per module, relative symlinks; STOW_IGNORE_TAILS (.in, @FIREFOX_PROFILE_DIR@, @OBSIDIAN_VAULT@) rendered/resolved by the manual walk; module.conf SYMLINKS (link:absolute-target) and the split-monitor-workspaces plugin dir stay on link_path.
  Done 2026-12-13. Result: the only stale text was modules/AGENTS.md:8-10; rewritten around the shipped mechanism (lib/install.sh stow_module_files): plain home/ files stow --no-folding per module, relative symlinks; off-stow cases .in (rendered), @FIREFOX_PROFILE_DIR@/@OBSIDIAN_VAULT@ path segments (resolved on the host), SYMLINKS=() (link:target, absolute). README/README.uk/docs/modules.md/install.sh usage/menu/control-center verified clean (evidence in the first note of this file). make lint: ok. ./tests/run.sh: 60 files, 853 passed, 0 failed — matches the 075 baseline. No commit: modules/AGENTS.md is git-ignored (.gitignore, untracked in 022d37c 'git: untrack agent instruction files'); per docs/agents/task-files.md a task whose changes live only in git-ignored files skips unverified/ and closes as done with commit: none after the user verifies. code-review: no tracked diff existed to review; the rewritten text was checked against lib/install.sh and the 074 decisions (D1 scope, D2 layout) instead. LIVE CHECKLIST for the user: 1) read modules/AGENTS.md — the install description matches what ./install.sh does (stow links home/ files; .in and @FOO@ paths render/resolve; SYMLINKS link outside the repo); 2) grep -rn 'link_path\|copy_file' README.md README.uk.md docs/ modules/AGENTS.md — no matches; 3) optional: ./install.sh --dry-run — module files appear as 'symlink' plan lines into the repo, matching the AGENTS.md description. Close with: 'перевірено: Stow migration: docs and usage text' -> scripts/task-move.sh done --commit none.
  failed rc=0, see personal/logs/078-stow-migration-docs.log
