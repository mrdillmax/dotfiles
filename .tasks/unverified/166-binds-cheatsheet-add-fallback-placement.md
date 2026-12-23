# Cheatsheet: keep the --add fallback out of loop bodies

When binds.lua is empty or missing, --add falls back to hyprland.lua and
inserts after its last hl.bind( line — which after the task 152 split is
inside the workspace bind loop (the SWITCH WORKSPACES section), so the new
bind lands in the loop body and is re-registered on every iteration. Valid
Lua, wrong place; the same quirk existed before the split (the loop was the
last bind in hyprland.lua then too).

- [x] Decide the rule: e.g. refuse --add when a section file exists but
      carries no binds (the fallback then only serves custom configs), or
      anchor the insertion outside loops some other way
- [x] Implement it and pin the behaviour in tests/binds.sh (the work4 case
      asserts the target file only, not the placement)
- [x] Mutation check; make lint and ./tests/run.sh green

Notes: from the task 152 code review, 2026-12-18; the work4 fixture (empty
       binds.lua + the repo hyprland.lua) reproduces the placement.

---
date: 2026-12-18
commit: `43c0ecb`
files: `modules/binds-cheatsheet/.local/bin/binds-cheatsheet.sh tests/binds.sh`
check: 1. Pick a free combo from 'binds-cheatsheet.sh --free-keys' (SUPER + SHIFT + list), then run 'binds-cheatsheet.sh --add "SHIFT + <key>" "notify-send binds-test"': the output must be ~/.config/hypr/binds.lua:<line>, and the hl.bind at that line must sit after the last existing bind at the same indentation, outside any loop.
  2. 'binds-cheatsheet.sh --delete "SUPER + SHIFT + <key>"' removes the bind and its Added-by comment again.
notes: from task 152 review 2026-12-18.
  Rule decided: --add never inserts into a loop body. Scan the target file with a line-based Lua block counter (openers do/if/function/repeat, closers end/until, -- comments stripped); when the last hl.bind sits inside a for/while/repeat block, move the anchor past the loop's closing end. Section-file ownership (work4 target) stays; the work4 case gains a placement assertion. The task body's 'falls back to hyprland.lua' predates 471526c: today the empty-binds.lua fallback targets workspaces.lua, whose last binds are loop-generated (lines 70-71) — same bug, same fix.
  Implemented: add_anchor_line() in binds-cheatsheet.sh scans the target with a Lua keyword stack (openers do/if/function/repeat, closers end/until; -- comments and quoted strings stripped) and moves the insertion anchor past the loop's closing end when the last hl.bind sits inside a loop; indent comes from the anchor line. work4 case now asserts placement (bind after the loop's closing end, function-body indent, only the function's end follows). Baseline: tests/binds.sh 46 passed / 0 failed; mutation check: replacing the loops==0 guard at the last-bind line with 'true' (old behaviour) turns the 3 new assertions red, restored file green again (diff + trailing newline verified). make check: lint ok, test ok, doctor ok; audit secrets FAIL is pre-existing in this sandbox (docs/agents/tool-docs/hypr-helpers.md:80, git-ignored) — reproduces with my changes stashed.
  Standards review (pre-commit): 0 hard violations; fixed its judgement calls — work4 'only end follows' assertion now requires exactly one non-blank line 'end' (was vacuous when nothing follows); loop-end guard rejects empty derivation; comment reworded (loop's own indentation; 'runs once per loop iteration' instead of the unverified Hyprland re-registration claim); add_anchor_line comment records the line-based scan limitation. Mutation re-run on the tightened tests: same mutation (loops==0 guard -> true) turns the 3 placement assertions red (43/3), restored file cmp-identical + trailing newline, 46/0 green, make lint ok.
  Spec review (pre-commit): 0 scope creep, 0 wrong implementation; partial: the missing-binds.lua variant had no test — added (work5 case: no binds.lua, --add still targets workspaces.lua after the loop; 47/0 green). Baseline count clarification: pre-change suite 43/0, post-change 47/0 (the '46/0' earlier note was the intermediate post-change state). Mutation re-run final: same mutation -> 4 FAIL lines (3 work4 + 1 work5), restored cmp-identical, 47/0 green, make lint ok. Decision: no luac -p on the work4 fixture — the placement/indent/tail assertions pin the fix more directly than validity (the original bug was 'valid Lua, wrong place').
