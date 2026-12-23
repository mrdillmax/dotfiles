# Audit monitor-name check must skip the git-ignored agent docs

`scripts/audit.sh` "Monitor portability" (scripts/audit.sh:133-142) greps the
whole repo tree for hardcoded monitor names (`HDMI-A-*`, `DP-*`, `eDP-*`,
`HEADLESS-*`), excluding `.git`, `.superpowers`, `personal`, `tests` and the
two READMEs — but not `docs/agents/`, which is git-ignored local agent
tooling. `docs/agents/tool-docs/hyprland.md` quotes upstream examples
(`"DP-1"` at line 150, `HEADLESS-2` at line 324), so `make audit` (and
therefore `make check`) currently FAILs on content that is never shipped.
Found while running task 115 (2026-12-14); pre-existing, unrelated to that
diff.

Goal: `make audit` green again without weakening the check against shipped
files. Likely fix: exclude the `docs/agents/` tree from the grep (keep every
other exclusion as-is — `docs/*.md` is clean today), matching the check's own
pass message "no hardcoded monitor names outside the host preset and docs".
Decide whether the exclusion should cover all of `docs/` or only the
git-ignored `docs/agents/`; the shipped-docs case is a judgement call to
record in notes.

- [ ] Fix the grep scope in `scripts/audit.sh`.
- [ ] Mutation check: create a scratch file inside the repo tree outside the
      exclusions containing `DP-1`, run `make audit` -> FAIL naming it;
      delete the scratch file -> green. (tests/AGENTS.md red-then-green;
      record the result in notes.)
- [ ] `make lint` + `make audit`; code-review; commit; move to unverified.

---
date: 2026-12-18
commit: `6df0c0c`
files: `scripts/audit.sh tests/audit-monitors.sh`
done: Superseded by 163 (same fix, 6df0c0c, user-verified green); closed as duplicate.
notes: Split out of task 115 (115-qt5-matugen-palette). The audit failure is
  a false positive on upstream-quoted monitor names in git-ignored tool docs;
  do not "fix" it by editing hyprland.md (stamped reference, re-stamped from
  upstream).
  2026-12-16 (from 121): hit again while running make check for task 121 — same two hits in docs/agents/tool-docs/hyprland.md, still pre-existing; task 121's own diff adds no monitor names outside the exclusions (verified by grepping its diff).
  Superseded by 163 (commit 6df0c0c, in unverified/): the check now excludes the top-level docs/ tree by full-path post-filter, pinned by tests/audit-monitors.sh (two mutation rounds recorded in 163's notes). make audit green at this note's date: 16 passed, 3 warnings, 0 failures. 163's decision covers this task's open question (all of docs/, not only docs/agents/). Close as duplicate once 163 is user-verified.
