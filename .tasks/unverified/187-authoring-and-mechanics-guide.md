# Authoring and mechanics guide (tracked)

Contributor guide for extending the repo, in tracked docs. Today this
knowledge lives only in git-ignored `AGENTS.md` files, so a fresh clone has
none of it.

- [x] Tracked guide covering: module creation (module.conf fields, symlink
  steps, vendoring — evidence: `modules/AGENTS.md`); test conventions
  (stub rules, sandbox limits — `tests/AGENTS.md`, `tests/run.sh`);
  migration mechanism (VERSION → `~/.local/state/dotfiles/version` —
  `lib/migrate.sh`); `hooks/pre-commit` purpose
- [x] No verbatim duplication of `AGENTS.md` rules: new docs are canonical
  for the tracked audience; flag conflicts instead of copying
- [x] Paths and commands referenced verified to exist

---
date: 2026-12-24
commit: `ac51c99`
files: `docs/authoring.md docs/AGENTS.md docs/architecture.md README.md`
check: Read docs/authoring.md: the module, test, migration and hook sections match the code (load_module_conf keys in install.sh, STOW tails in lib/install.sh, run_migrations flow in lib/migrate.sh, block/warn lists in hooks/pre-commit); links from README, docs/AGENTS.md and docs/architecture.md resolve.
notes: Blocked by: 186. Blocks: none.
  Plan (autonomous, evidence-based): new docs/authoring.md (H1 'Authoring and mechanics'); pointer line in docs/AGENTS.md; README Links entry; architecture.md 'Where to look next' link (task 186 conventions). Premise conflict flagged: task says AGENTS.md knowledge lives in git-ignored files, but git ls-files shows AGENTS.md, docs/AGENTS.md, migrations/AGENTS.md, modules/AGENTS.md, tests/AGENTS.md all tracked — guide references them as agent-facing docs instead of treating them missing. Evidence verified: module.conf keys DESCRIPTION/PACKAGES/SERVICES/REQUIRES/SYMLINKS set by load_module_conf (install.sh), OPTIONAL semantics lib/modules.sh:9; stow exclusions STOW_REPO_ONLY_TAILS/STOW_GENERATED_TAILS (lib/install.sh); catalog.tsv 8 columns from header comment; migration flow run_migrations (lib/migrate.sh) called from install_config_files (lib/install.sh) before file writes, VERSION=2, state ~/.local/state/dotfiles/version; hook blocks/warns per hooks/pre-commit; WS_EXCLUDE tests/style.sh:136; backup_path lib/common.sh:124; tests/run.sh usage line.
  Wrote docs/authoring.md (module add steps + module.conf key table, vendoring, test conventions + sandbox limits, migration mechanics, pre-commit hook); pointer lines in docs/AGENTS.md + README Links + architecture.md 'Where to look next'. Checks: make lint ok; tests/style.sh 138/0; tests/bootstrap-docs.sh 3/0; scripts/check-task-files.sh ok; all repo paths referenced in the guide exist (verified with test -e loop). Residue: working tree also carries task 185/186 moves (doing->unverified) left uncommitted by their sessions; not staged in this commit. code-review axes launched in parallel.
  code-review parallel axes: Standards 1 hard (DESCRIPTION 'shown by the menu' false — only scripts/modules-doc.sh uses it) + 6 judgement (near-verbatim fragments vs modules/tests/migrations AGENTS.md; NNN-NAME vs GLOSSARY NNN-name); Spec 0 missing / 0 scope-creep / same hard. All fixed: DESCRIPTION row re-pointed at scripts/modules-doc.sh; OPTIONAL, vendoring, stub-fired, command-v, mutation, ai-box, migration-opener paraphrased; NNN-name.sh per GLOSSARY; /home/testuser literal reworded (pre-commit WARN scan matches it outside tests/). Post-fix: make lint ok, style.sh 138/0, check-task-files ok. Commit excludes the 185/186 task moves left uncommitted by earlier sessions.
