# mouse-tune.sh keeps per-device overrides across sessions

`render_state` emits `hl.device(...)` blocks only for devices listed in the
DEV_SENS/DEV_ACCEL/DEV_SCROLL arrays, and the tuner starts every run with
those arrays empty (`declare -A DEV_SENS=()` and friends in the main section
of modules/mouse-sensitivity/home/.local/bin/mouse-tune.sh). A save that
does not touch the device menu therefore rewrites the managed block without
the `hl.device` blocks the tuner itself wrote in an earlier session, silently
dropping those per-device overrides. Hand-written `hl.device` content outside
the block is safe (preserved verbatim since task 123, commit `08ad27a`).
Goal: a save keeps per-device overrides unless the user explicitly resets
them in the tuner.

- [x] Decide the mechanism before wiring: seed DEV_* from the live session
      (per-device hyprctl option lookup — unverified that such getoption
      keys exist; the repo has no usage to copy) or carry the `hl.device`
      blocks of the existing managed block into the rewrite; the managed
      block comes from task 123 (unverified/123)
- [x] "Reset this device" in the device menu must still remove the overrides
      (the fix must not make resets impossible or silently re-add them)
- [x] tests/mouse-sensitivity.sh: a save with an untouched device menu keeps
      the hl.device blocks of a previously saved file, and a reset removes
      them; mutation check per tests/AGENTS.md, then make lint +
      ./tests/run.sh

---
date: 2026-12-18
commit: `8547a17`
files: `modules/mouse-sensitivity/home/.local/bin/mouse-tune.sh tests/mouse-sensitivity.sh`
check:
  1. ./install.sh, then run mouse-tune.sh: set Per-device settings > sensitivity for one mouse, Save (confirm), check hosts/<host>/input.lua gained the hl.device block.
  2. Quit and start mouse-tune.sh again, do NOT touch the device menu, Save: the hl.device block from step 1 is still in the file (previously it was dropped).
  3. In the device menu choose Reset this device for that mouse, Save: its hl.device block is gone; hl.device blocks of other devices (if any) stay.

done: seed_device_overrides carries hl.device blocks of the existing managed block into every rewrite; verified live: save keeps per-device overrides, reset removes them. Retro follow-ups applied to tests/AGENTS.md (stub-fired assertion, array-subscript gotcha).
notes: Source: out-of-scope finding of task 123, recorded in its notes on
  2026-12-12 (no existing task covered it; searched personal/ for
  hl.device/DEV_SENS/per-device). Pre-existing render_state behaviour, not
  introduced by 123: the device loop always rendered from the current
  session only. Same regenerate-whole-block family as 121 (monitors.conf.sh)
  but for the per-device blocks the tuner writes itself.
  Mechanism decided (2026-12-16): carry the hl.device blocks of the existing managed block into the rewrite (seed_device_overrides parses only the managed block of the target file at startup); rejected the live-session hyprctl getoption seeding — no verified per-device getoption keys exist in the repo or docs. Implementation and most tests were already in the working tree uncommitted when this session started; this session fixed two test bugs and finished verification. Test bug 1: unquoted subscript ${DEV_SCROLL[Odd "Quote" Mouse]} loses its quotes to expansion and looks up the wrong key (seed check false-negative); fixed with a quoted subscript. Test bug 2: device-menu tests fed TUNE_QUEUE array answers, but the choose() stub only consumes TUNE_QUEUE_FILE, so device_menu never ran (one check failed, the other passed vacuously); added queue_answers() writing the stub queue file. Mutation check: broke the awk pattern ^hl\.device\(\{\$ in seed_device_overrides -> 4 FAIL (red); restored from a pre-mutation copy -> 15 passed (green). Baseline: make lint ok; ./tests/run.sh 75 files, 1141 passed, 0 failed. Working tree also carries unrelated user WIP in modules/apps/home/.config/dolphinrc — excluded from this task's commit.
  Review (2026-12-16): Standards axis — no hard violations; judgement calls left as-is (duplicated lua-unescape pair and repeated reseed/grep shapes in tests; reviewer judged both defensible at this size). Spec axis — parser matches render_state format, unescape round-trips verified, --show unaffected; flagged one coverage gap: no test for the reset_live path — added a 'session reset' check (reset_live clears the arrays, next save drops every hl.device block), 16 checks in tests/mouse-sensitivity.sh. Final: make lint ok, ./tests/run.sh 75 files, 1142 passed, 0 failed. Committed 8547a17; unrelated WIP modules/apps/home/.config/dolphinrc left uncommitted.
