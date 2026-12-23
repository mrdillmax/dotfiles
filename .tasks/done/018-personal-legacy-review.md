# personal/legacy: review for anything worth keeping

Go through every file in `personal/legacy/` (old scripts and old audit /
progress notes) against the current repo; useful findings become new tasks,
and if nothing is worth keeping, report that the folder can be deleted.

- [x] Inventory the contents: scripts in `personal/legacy/legacy/` and the
       notes files (audit-findings, audit-progress, code-progress,
       code-style, docs-plan, docs-progress, optimize-progress)
- [x] For each script: check whether its functionality already exists in
       the repo (modules/, scripts/); note what is genuinely new or not
       yet implemented
- [x] For each notes file: check whether the information is already
       reflected in the repo docs or tasks; note what is still relevant
- [x] Valuable findings: add a task per finding to progress.md (or extend
       an existing task when it fits)
- [x] Nothing valuable: report to the user that personal/legacy can be
       deleted; delete nothing without the user's confirmation

## Questions

- Delete `personal/legacy/`? The review is done: the only unique value
  (test coverage gaps and still-present old audit findings) is recorded in
  the Notes of tasks 050 and 055; everything else in the folder is stale
  history superseded by git and the done/ tasks.

Notes: user request (2026-12-06), rewritten as a concrete goal. The folder
       is ~268K: old scripts from before the module structure plus old
       progress notes. personal/ is git-ignored, so the deletion is the
       user's call; the agent only reports.

---
date: 2026-12-10
commit: `none`
files: `none`
done: personal/legacy/ deleted after user confirmation (2026-12-10); review findings recorded in the Notes of tasks 050 and 055; review-only task, no repo changes.
notes: Review done 2026-12-10. Inventory: personal/legacy/legacy/*.sh = the retired grep-only test suite (30 files, removed from tests/ in 710ebe8, 2026-11-20, plan docs/superpowers/plans/2026-11-20-dotfiles-reliability.md); *.md = November progress logs (audit, refactor, docs redesign, optimization), superseded by git history and done/ tasks. Findings recorded: coverage gaps -> Notes of 055; still-present old audit findings F005-F015 -> Notes of 050 (F006/F013 resolved, F009 partially improved). code-style.md: repo policy derives style from code + make lint + tests/style.sh, no action. No repo code changed; git tree clean; lint/tests not applicable. Waiting for the user's decision: delete personal/legacy/ or keep it (## Questions in the task body).
  User confirmed deletion in chat (2026-12-10): personal/legacy/ deleted. Verified before deleting: no task depends on it — 050/055 Notes are self-contained, and the old test suite stays recoverable from git history (git show 710ebe8^:tests/<name>.sh). No repo changes; no external references to personal/legacy.
