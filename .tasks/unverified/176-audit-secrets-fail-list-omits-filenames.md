# Audit's Secrets fail list omits file paths

The audit's Secrets check prints matches without filenames: `scan_secrets()`
in lib/secrets.sh invokes grep once per file, and GNU grep omits the filename
for a single-file search. The function's comment claims it prints
"file:line:match", but a failing run shows only `80:  allow_empty_password
= false ...` and the user must guess the file. Observed twice while running
task 167 (2026-12-19): the baseline scan and the mutation run both printed
the match without a path; scripts/audit.sh's "possible secrets found (see
above)" inherits the gap. The other consumers are unaffected:
scan_staged_secrets uses `git grep` (always prints paths) and scripts/sync.sh
prints the candidate path in its own BLOCK message.

Goal: the audit Secrets fail list shows `file:line:match` as documented, so a
failed `make check` names the offending file.

- [x] Add `-H` to the grep in `scan_secrets()` in lib/secrets.sh so the
      output matches the function's comment; leave `scan_secret_content()`
      alone (sync.sh names the path itself).
- [x] Extend tests/audit-secrets.sh: the shipped-docs fail list must carry
      the fixture's path, not just the line content.
- [x] Mutation check per tests/AGENTS.md: drop `-H` -> the path assertion
      goes red; restore -> green. Record red/green in notes.
- [x] make lint + make audit + ./tests/run.sh; code-review; commit; move to
      unverified.

---
date: 2026-12-19
commit: `4969974`
files: `lib/secrets.sh tests/audit-secrets.sh`
check: make audit stays green; to see the fix, plant a secret-like line (e.g. password = "<test-value>") in any tracked shipped file and run make audit: the fail list must print file:line:match naming that file; remove the fixture afterwards.
notes: 2026-12-19: added -H to scan_secrets() grep in lib/secrets.sh (comment kept); extended tests/audit-secrets.sh shipped-docs assertion to require docs/system.md:<line>:<match> path form. Baseline before mutation: bash tests/audit-secrets.sh green (3 passed, rc=0). Mutation check (drop -H) delegated to Check subagent.
  2026-12-19: mutation check (Check subagent) — drop -H from scan_secrets grep -> tests/audit-secrets.sh RED (FAIL 'shipped docs hit not reported with its path', rc=1, 2 passed/1 failed); restore -H -> GREEN (3 passed, rc=0), clean diff vs HEAD (only -H + comment), trailing newline intact. make lint: ok.
  2026-12-19: make audit green (16 passed, 3 warnings, 0 failures; warnings are sandbox env: pacnew/unbound). ./tests/run.sh green (83 files, 1296 passed, 0 failed). Standards review: no hard violations; Duplicated Code judgement (scan_secrets vs scan_secret_content loops) left as-is per spec ('leave scan_secret_content alone'). Spec review pending.
  2026-12-19: code-review done. Standards: no hard violations; Duplicated Code judgement (scan_secrets vs scan_secret_content loop shape) intentionally left per spec. Spec: (a)(b)(c) all empty; consumers verified (scripts/audit.sh:80 prints stdout directly; sync.sh:419 rc-only). Committing and moving to unverified.
