# Task files: one file per task under personal/<status>/

---
date: 2026-12-07
commit: `2937fac`
files: `scripts/task-move.sh scripts/check-task-files.sh scripts/audit.sh tests/task-move.sh docs/task-files.md docs/agents/issue-tracker.md AGENTS.md .gitignore`
check:
  1. "наступна задача" moves the first todo/ file to doing/ and the task
     proceeds with the new workflow (notes go into the `notes:` key)
  2. "перевірено: <name>" moves that file from unverified/ to done/
  3. a task waiting on an answer moves to blocked/ with `--notes`
  4. ./install.sh --doctor or scripts/audit.sh reports "task files follow
     the personal/ layout"
done: Verified: done-moves used live all session (019-024); user's live audit shows layout PASS; doing/blocked moves with --notes verified via scratch task in sandbox and tests/task-move.sh green.
notes: Old personal/{progress,unverified,done}.md deleted after a
  line-by-line migration check (47 files, ids 001..047 unique). A backup
  sat in /tmp/opencode (ephemeral). The `date` meta key updates on every
  move by design; migration kept the original dates.
