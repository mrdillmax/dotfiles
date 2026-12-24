# README structure and link fixes

- [x] "Repository structure" lists in `README.md` and `README.uk.md` gain
  `hooks/` and `Makefile` (both missing per inventory 2026-12-23)
- [x] `docs/concepts.md` linked from the `README.md` Links section
- [x] Keep the uk pair in sync for any user-facing wording added

---
date: 2026-12-24
notes: Blocked by: none. Blocks: none.
  Edits landed: Makefile+hooks/ rows in both structure lists (aligned at col 23), Concepts link added to README.md Links and mirrored in README.uk.md as [Концепції] (docs/concepts.uk.md does not exist; uk already links English-only docs/modules.md the same way). make lint ok; scripts/check-task-files.sh ok; no README-specific tests exist. Found pre-existing gap: README.uk.md Links section lacks the Architecture and Authoring entries that README.md has (uk has 5 links, en has 7) -> new todo task 191. Pre-existing untouched: working tree has task 188 moved doing->unverified without a commit (not part of this task; do not stage it).
