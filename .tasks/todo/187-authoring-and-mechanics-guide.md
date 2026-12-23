# Authoring and mechanics guide (tracked)

Contributor guide for extending the repo, in tracked docs. Today this
knowledge lives only in git-ignored `AGENTS.md` files, so a fresh clone has
none of it.

- [ ] Tracked guide covering: module creation (module.conf fields, symlink
  steps, vendoring — evidence: `modules/AGENTS.md`); test conventions
  (stub rules, sandbox limits — `tests/AGENTS.md`, `tests/run.sh`);
  migration mechanism (VERSION → `~/.local/state/dotfiles/version` —
  `lib/migrate.sh`); `hooks/pre-commit` purpose
- [ ] No verbatim duplication of `AGENTS.md` rules: new docs are canonical
  for the tracked audience; flag conflicts instead of copying
- [ ] Paths and commands referenced verified to exist

---
notes: Blocked by: 186. Blocks: none.
