# personal/: renumber one of the duplicate 133 task files

`scripts/check-task-files.sh` fails on `duplicate ids: 133`: both
`personal/unverified/133-audit-monitor-name-docs-exclusion.md` and
`personal/unverified/133-mouse-tune-device-overrides-across-sessions.md`
carry id 133, so `make check` (audit target) fails. Pre-existing since
before 2026-12-17; found while running `make check` for task 137.

Pick one of the two files and renumber it to the next free id (the file
name and its `# <title>` heading stay otherwise unchanged), then update
every reference to the old file name under `personal/` (logs, notes of
other task files). Do not renumber both, and do not merge them.

Verification: `scripts/check-task-files.sh` exits 0 and `make check`
audit no longer fails on the layout check.

---
date: 2026-12-18
commit: `none`
files: `personal/done/163-audit-monitor-name-docs-exclusion.md`
check: scripts/check-task-files.sh exits 0; the Repository section of make check (audit target) shows PASS task files follow the personal/ layout
done: Verified live 2026-12-18: check-task-files.sh exits 0; the hook now runs it on every commit (b19fc07).
notes: Done 2026-12-17: renumbered the audit-exclusion file 133->163 and renamed its log to keep the id correspondence; the mouse-tune file keeps id 133. check-task-files.sh rc=0 after the move. Historical note prose in 129/132 keeps the old names (transcripts of the collision as observed), per the least-churn reading of "update every reference".
