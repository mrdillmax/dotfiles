# Architecture overview and make-target reference

`docs/architecture.md`: how the pieces fit — installer (`install.sh`) →
`lib/` functions → `modules/` linked into `$HOME`; profiles (GPU) and hosts
split; matugen theming flow; migrations via VERSION; test layers. Plus a
reference for the `Makefile` targets (`make help` output is the source of
truth — document what it prints).

- [ ] `docs/architecture.md` maps installer → lib → modules → rendered
  `$HOME`, with pointers to ADRs for each significant decision
- [ ] Makefile targets documented (lint/test/check/audit/doctor/hooks per
  `Makefile` help section) — section in architecture.md or its own file,
  settle the placement here
- [ ] Every path and command referenced verified to exist

---
date: 2026-12-24
commit: `c0ce901`
files: `docs/architecture.md docs/AGENTS.md README.md`
check: Read docs/architecture.md: the lib table and Make targets section match the code (make help); links from README and docs/AGENTS.md resolve.
notes: Blocked by: 185 (glossary vocabulary). Blocks: 187.
  Blocker cleared: 185 in unverified/ (committed); GLOSSARY.md install-model terms exist. Task in doing/. make help captured: lint/test/check/audit/doctor/hooks + user-facing install.sh section.
  Find subagent report: install.sh sources 19 lib files then main() (parse flags -> init_setup [detect_host_type+detect_gpu_profile in lib/monitors.sh] -> menu or headless stages). Stow classic layout per module (stow_module_files lib/install.sh); render_template for .in; matugen via lib/theme.sh generate_theme_if_possible during install_selected_modules; migrations run_migrations lib/migrate.sh from install_config_files BEFORE file writes; VERSION=2 at repo root; 32 modules; hosts/{desktop,laptop} flat conf files; profiles/gpu/{nvidia,hybrid,amd,intel,vm,software}; tests/run.sh runs all tests/*.sh stubbed; audit/doctor read-only; ui-shot.sh gamescope capture; make hooks -> scripts/install-hooks.sh. No existing architecture.md; docs/concepts.md, system.md, modules.md, README:168 cover topics separately. Placement decision: Makefile targets = section inside docs/architecture.md (6 targets, one file wins).
  Wrote docs/architecture.md: install flow (19 lib sources verified), stow link/render split with ADR 0003/0004/0008, host+GPU split (ADR 0006), matugen flow (ADR 0005), migrations (ADR 0007), test layers (ADR 0009), Make targets section mirroring make help. Placement decision recorded above: section inside architecture.md. Added README Links entry. All doc paths verified existing; make lint ok; tests/style.sh 138/0; tests/bootstrap-docs.sh 3/0.
  code-review parallel axes: Spec 0 findings (fully satisfied, README entry justified by convention); Standards 0 hard violations + 4 judgement calls, all fixed: placeholder list completed (@OBSIDIAN_VAULT@, icon/GTK themes), theme-menu wording narrowed to matugen re-run (no SIGUSR2; verified theme-menu.sh:298, dotfiles-control-center:1130-1137), intro second person, docs/AGENTS.md pointer line added. make lint ok, check-task-files ok. Residue: task 185's move to unverified/ was left uncommitted by its session — deliberately not staged here.
