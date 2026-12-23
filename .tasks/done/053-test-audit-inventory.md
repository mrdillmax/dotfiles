# Test suite audit: inventory and classification

First slice of the test suite audit (split from the old combined task).
Inventory every test before anything is removed or rewritten.

- [ ] Inventory every test in `tests/`: classify as behavior check,
      tautology (string copied verbatim from the source), or style/lint
- [ ] Write the full classification to `personal/test-audit.md`: per test —
      file, what it checks, verdict, suggested action
- [ ] Change no test in this task

Notes: part of the old test-suite-audit task (split 2026-12-07). Motivation:
       a test asserting "this script contains this exact line" checks
       nothing; two live examples (a Hyprland on-screen error the agent saw
       only in a user screenshot; a script exiting with an error while the
       suite stayed green) must not be possible after 053-055. All findings
       and progress live in `personal/test-audit.md`, not in task-file
       Notes. Order: after the bug audit (049-052); then 054, 055.

---
date: 2026-12-11
commit: `none`
files: `none`
check: No live check needed — audit changed no repo files. Review personal/test-audit.md: per-test classification of all 50 tests (behavior 38 / mixed 6 / static 6), 054 tautology removal list, 055 behavior-gap list.
done: Audit complete, user verified 2026-12-11. No repo changes (review-only). Deliverable personal/test-audit.md: all 50 tests classified (38 behavior / 6 mixed / 6 static), fresh baseline (713 passed, lint ok), 054 tautology list and 055 gap list ready for the follow-up sessions.
notes: failed rc=124, see personal/logs/053-test-audit-inventory.log
  Handoff 2026-12-11 (prior session ended by compaction; user starts a fresh session for this task):
  - Deliverable personal/test-audit.md exists with baseline + 42 of 51 per-test entries. Remaining entries: binds.sh, control-center.sh, hypr-float.sh, idle.sh, task-move.sh (all fully read previously; verdicts: all behavior except idle.sh which is mixed - static template greps partly tautological/redundant with its own rendered-config checks, SERVICES pin tautological, rest behavior), plus tests added since the 47-file baseline: install-spicetify.sh, pavucontrol.sh, waybar-restart.sh (unread). Mention run.sh is the runner, not a test, in the header. Then add summary sections: verdict counts; 054 tautology list; 055 gap list.
  - Known 054 tautology list so far: layout.sh check 5 and greeter.sh check 4 (ALREADY removed in working tree, uncommitted), theme-templates.sh checks 2-3, configs.sh checks 2/6/9/10, optional-modules.sh checks 5-6 (systemd unit directive greps; Lua bind greps redundant with lua-binds.sh which executes the Lua at runtime).
  - Known 055 gaps: gamemode runtime, autostart-greeter wiring, lock/clipboard binds, systemd unit verification (systemd-analyze verify), real matugen render, control-center rofi build path (real rofi path never exercised - see 055 Notes). Monitors validate path landed in e1e6362; the old lib/monitors.sh WIP is committed, so make lint cause is gone - rerun baseline fresh (suite grew to 51 files; old 47/684 baseline is stale).
  - Dirty tree: tests/greeter.sh + tests/layout.sh hold uncommitted partial 054 work (tautology removal; tests green per personal/logs/054 log). User said do not touch or commit them here; 054 session should adopt or redo them.
  - Workflow: 053 changes no repo files; precedent 018/047 - task-move unverified with --commit none --files none.
  Resumed 2026-12-11: continuing per handoff; baseline rerun needed (tree dirty with 054 partial work in greeter.sh/layout.sh - do not touch).
  Audit complete 2026-12-11 (resumed from blocked/ per handoff). Deliverable personal/test-audit.md (git-ignored) now covers all 50 test files: 8 new entries written this session (binds, control-center, hypr-float, idle, task-move, install-spicetify, pavucontrol, waybar-restart) + Summary section (verdict counts, 054 tautology list, 055 gap list). Fresh baseline: ./tests/run.sh 50 files 713 passed 0 failed; make lint ok (old 47/684 + lint-red baseline was stale). Dirty-tree fact kept: tests/greeter.sh + tests/layout.sh hold uncommitted partial 054 work (untouched per user instruction; baseline count includes them). monitors.sh entry updated: the manual-preset/validate gap is closed (test grew with task 011, e1e6362). New findings added to the 055 gap list: hypr-float CONVERT_LUA/re-tile payloads never executed under an hl stub (only asserted as repl strings); spicetify legacy gap partly closed by tests/install-spicetify.sh (config/apply still uncovered). No repo files changed; no diff to code-review (precedent 018/049: commit none, files none).
