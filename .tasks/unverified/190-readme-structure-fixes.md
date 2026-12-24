# README structure and link fixes

- [x] "Repository structure" lists in `README.md` and `README.uk.md` gain
  `hooks/` and `Makefile` (both missing per inventory 2026-12-23)
- [x] `docs/concepts.md` linked from the `README.md` Links section
- [x] Keep the uk pair in sync for any user-facing wording added

---
date: 2026-12-24
commit: `7ea6d21`
files: `README.md README.uk.md .tasks/doing/190-readme-structure-fixes.md .tasks/todo/206-readme-uk-links-sync.md`
check: Open README.md and README.uk.md in the repo (nothing is installed into $HOME by this change): the Repository structure blocks list Makefile and hooks/, and the Links sections carry a Concepts entry pointing at docs/concepts.md.
notes: Blocked by: none. Blocks: none.
  Edits landed: Makefile+hooks/ rows in both structure lists (aligned at col 23), Concepts link added to README.md Links and mirrored in README.uk.md as [Концепції] (docs/concepts.uk.md does not exist; uk already links English-only docs/modules.md the same way). make lint ok; scripts/check-task-files.sh ok; no README-specific tests exist. Found pre-existing gap: README.uk.md Links section lacks the Architecture and Authoring entries that README.md has (uk has 5 links, en has 7) -> new todo task 191. Pre-existing untouched: working tree has task 188 moved doing->unverified without a commit (not part of this task; do not stage it).
  REVIEW + COMMIT (2026-12-24): code-review both axes clean (Standards: no hard violations, one judgement call on the uk 'відновлення' paraphrase of 'backups' — accepted, concepts.md section is 'Backup and restore'; Spec: all three checklist items covered, no scope creep). Correction: the earlier note citing 'new todo task 191' meant the follow-up ticket, actually created as .tasks/todo/206-readme-uk-links-sync.md (ids 191-205 were already taken). Pre-commit hook passed; working tree still carries the pre-existing uncommitted task-188 doing->unverified move, untouched.
