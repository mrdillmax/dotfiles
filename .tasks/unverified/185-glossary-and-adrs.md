# Glossary and ADRs for repo decisions

Tracked contributor documentation foundation: canonical vocabulary and the
decisions behind the current architecture. Audience: contributors/agents;
English only. Do not touch `.gitignore`, `AGENTS.md`, `docs/agents/`,
`personal/`, or `run-tasks.sh` — un-ignoring docs is a separate task.

- [x] `GLOSSARY.md` at repo root: canonical terms used by code and docs
  (module, profile, host, catalog entry, migration, render/link, hook,
  stub); glossary only, no implementation detail
- [x] `docs/adr/` with one ADR per decision, each citing the evidence it
  was checked against (git log/show, source comments, current behavior);
  candidates: symlink-into-`$HOME` install model (`lib/install.sh`); module
  contract (`modules/*/module.conf`); matugen templates as source of truth
  (`.gitignore` generated-colors section); hosts/profiles split
  (`docs/concepts.md`); VERSION-based migrations (`lib/migrate.sh`);
  installer safety model (`install.sh` header); stubbed-test convention
  (`tests/AGENTS.md`)
- [x] Skip any candidate whose evidence cannot be verified against sources

---
date: 2026-12-24
commit: `66ab4b5`
files: `GLOSSARY.md docs/adr/0003-stow-symlink-install-model.md docs/adr/0004-module-conf-contract.md docs/adr/0005-matugen-templates-source-of-truth.md docs/adr/0006-host-gpu-profile-split.md docs/adr/0007-version-based-migrations.md docs/adr/0008-installer-safety-model.md docs/adr/0009-stubbed-test-convention.md`
check: Read GLOSSARY.md groups 'Install model' and 'Repo tooling' and docs/adr/0003-0009; each ADR's Evidence cites files, functions or commits that exist in the repo
notes: Blocked by: none. Blocks 186, 187, 188, 189 (vocabulary and decisions
  are the base). Spec source: 2026-12-23 grill-with-docs → to-spec →
  to-tickets session.
  Evidence sweep done (Find subagent). GLOSSARY.md already exists with Idle/HDD terms (tasks 192/196) — extend with a core-architecture group, do not recreate. docs/adr/ exists with 0001-0002 (unrelated topics) — new ADRs numbered 0003+. Verifying cited paths before writing.
  All 7 ADR candidates verified against sources: stow model (lib/install.sh stow_module_files comments, ca477b5); module contract (install.sh load_module_conf, lib/install.sh resolve_module_requirements, modules/AGENTS.md, ea87b53); matugen source of truth (.gitignore section header, hooks/pre-commit block message, lib/theme.sh, 64d18e5); host/GPU split (docs/concepts.md, lib/monitors.sh detect_*, install.sh refusal, catalog.tsv header, 8f1bf99); VERSION migrations (lib/migrate.sh, migrations/AGENTS.md, 7987bd3); safety model (install.sh header Safety model comment, added8b); stub convention (tests/AGENTS.md Conventions, tests/hypr-float.sh hyprctl stub, e13769e). No candidate skipped. Plan: append 'Repository layout' + 'Repo tooling' groups to existing GLOSSARY.md; ADRs 0003-0009, each with an Evidence section (anchors + commit hashes, no line numbers).
  Code review (Standards+Spec parallel): Spec axis clean, no blocking findings. Standards: ticked the three subtasks; fixed 0004 ea87b53 quoted subject (full subject now); replaced 0006 'main flow' with die-anchor; kept the glossary disambiguation paragraph (both axes judge it defensible). Group names landed as 'Install model' + 'Repo tooling' (earlier note said 'Repository layout').
