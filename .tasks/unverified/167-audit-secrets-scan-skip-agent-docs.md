# Audit secrets scan must skip the git-ignored agent docs

`make audit`'s "Secrets" check scans the whole tree except `.git`,
`.superpowers`, `personal` and the scanner infrastructure (lib/secrets.sh
secret_files) — including the git-ignored `docs/agents/` tree.
`docs/agents/tool-docs/hypr-helpers.md:80` (a rofi config reference quoting
`allow_empty_password` set to false) matches the scanner's password pattern, so
`make check` fails on local agent tooling that is never shipped. Same class
as tasks 155/163 (the monitor check on the same tree, fixed in 6df0c0c by
excluding docs/ from that grep), but a different check. Found while running
task 164's make check (2026-12-18); pre-existing and unrelated to that diff
(the flagged file is git-ignored and untouched by it).

Goal: `make audit` green without weakening the scan of shipped files.
Unlike 163's monitor-check decision (which excluded all of docs/ because the
shipped docs were clean), the secrets scan must keep scanning the shipped
`docs/*.md` — exclude only the git-ignored `docs/agents/` tree.

- [x] Exclude `docs/agents/` from `secret_files` in lib/secrets.sh (keep
      every other exclusion as-is).
- [x] Check the scanner's other consumers (hooks/pre-commit scan_staged_secrets
      — staged files cannot be git-ignored; scripts/sync.sh pull
      scan_secret_content — writes live configs, not docs/agents/) and record
      in notes that they need no change.
- [x] Pin the scope with a test (pattern: tests/audit-monitors.sh pins the
      monitor check): docs/agents/ content is skipped, a shipped docs/ file
      with a secret pattern still fails the scan.
- [x] Mutation check per tests/AGENTS.md: scratch file with a secret pattern
      inside docs/agents/ -> make audit green; the same scratch file outside
      docs/agents/ -> make audit fails naming it; delete both -> green.
      Record the red/green result in notes.
- [x] make lint + make audit + ./tests/run.sh; code-review; commit; move to
      unverified.

---
date: 2026-12-23
commit: `3a1f0f9`
files: `lib/secrets.sh tests/audit-secrets.sh docs/agents/tool-docs/hypr-helpers.md`
check: 1. make audit: the Secrets section passes with docs/agents/ inside the scan. 2. ./tests/run.sh audit-secrets is green.
notes: Baseline reproduced: docs/agents/tool-docs/hypr-helpers.md:80 'allow_empty_password' set to false matches the password pattern (the negated [^"'] tail spans the trailing prose, so 5-char values still match). Consumers audited: hooks/pre-commit scan_staged_secrets scans only staged (git grep --cached) content - docs/agents/ is git-ignored (.gitignore:56) and cannot ride a normal commit, no change; scripts/sync.sh scan_secret_content scans live config content before a pull writes it - never touches docs/agents/, no change. Only secret_files() in lib/secrets.sh needs the docs/agents/ exclusion.
  Implemented: secret_files() in lib/secrets.sh now prunes $root/docs/agents alongside .git/.superpowers/personal (comment updated). New test tests/audit-secrets.sh (pattern: audit-monitors.sh; runtime-assembled fixture lines so the test source itself cannot trip the scan): docs/agents fixture skipped, shipped docs/system.md pattern still fails, agents fixture absent from the fail list. Green so far: shellcheck clean, make lint ok, make audit rc=0 (Secrets PASS), ./tests/run.sh 79 files 1234 passed 0 failed (audit-secrets.sh discovered). Note: scan_secrets output for a single file omits the filename (GNU grep), so the audit fail list names the matched line content, not the path.
  Mutation check (Check subagent): live-tree recipe green/red/green - scratch docs/agents/scratch-mutation.md with 'allow_empty_password = false' -> audit rc=0 Secrets PASS; same content at docs/scratch-mutation.md -> rc=1 'possible secrets found' with the matched line printed; both deleted -> rc=0. Test mutation: removed the docs/agents prune line from secret_files() -> tests/audit-secrets.sh red ('FAIL agent docs tripped the scan' + 'FAIL docs/agents/ leaked into the fail list'); restored from backup (empty diff, trailing newline ok) -> 3 passed 0 failed. Tree clean afterwards (only lib/secrets.sh modified + tests/audit-secrets.sh new).
  code-review (fixed point 63a49df, diff b9824b7): Standards - no hard violations; judgement notes: mutation check already recorded in notes, stub style matches the tests/audit-units.sh precedent. Spec - no findings. Committed as b9824b7 (pre-commit hook ok).
  2026-12-23 REVERSED by 3a1f0f9: the agent docs and the task files are tracked now, so the docs/agents/ prune in lib/secrets.sh is gone and those docs are scanned like everything else. The single hit was hypr-helpers.md:80, reworded ('allow_empty_password' set to false) instead of exempted; tests/audit-secrets.sh inverted (a benign config default passes, a planted pattern in docs/agents/ fails with its path). .tasks/logs/ joined the prune as ignored run logs. The title no longer describes the repo state; the file stays as history.
