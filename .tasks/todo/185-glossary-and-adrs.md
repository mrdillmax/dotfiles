# Glossary and ADRs for repo decisions

Tracked contributor documentation foundation: canonical vocabulary and the
decisions behind the current architecture. Audience: contributors/agents;
English only. Do not touch `.gitignore`, `AGENTS.md`, `docs/agents/`,
`personal/`, or `run-tasks.sh` — un-ignoring docs is a separate task.

- [ ] `GLOSSARY.md` at repo root: canonical terms used by code and docs
  (module, profile, host, catalog entry, migration, render/link, hook,
  stub); glossary only, no implementation detail
- [ ] `docs/adr/` with one ADR per decision, each citing the evidence it
  was checked against (git log/show, source comments, current behavior);
  candidates: symlink-into-`$HOME` install model (`lib/install.sh`); module
  contract (`modules/*/module.conf`); matugen templates as source of truth
  (`.gitignore` generated-colors section); hosts/profiles split
  (`docs/concepts.md`); VERSION-based migrations (`lib/migrate.sh`);
  installer safety model (`install.sh` header); stubbed-test convention
  (`tests/AGENTS.md`)
- [ ] Skip any candidate whose evidence cannot be verified against sources

---
notes: Blocked by: none. Blocks 186, 187, 188, 189 (vocabulary and decisions
  are the base). Spec source: 2026-12-23 grill-with-docs → to-spec →
  to-tickets session.
