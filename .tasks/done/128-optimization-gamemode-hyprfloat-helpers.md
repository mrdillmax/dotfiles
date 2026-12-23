# Optimization: dedup the gamemode/hypr-float option-toggle helpers

Cluster C of the 058 dedup split (personal/repo-optimization-inventory.md
§C). read_option, raw_to_lua, apply_option, capture_originals (and trim)
are duplicated between modules/gamemode/.../gamemode.sh and
modules/hypr-float/.../hypr-float.sh — two Hyprland-option toggles with
near-identical plumbing (different modules).

- [x] Test baseline first (058 scope rule): tests/gamemode.sh and
      tests/hypr-float.sh exist (055 added a runtime section to
      gamemode) and are green BEFORE the refactor; mutation-check them
      per tests/AGENTS.md if new tests are added — 25/25 and 33/33
      green, no refactor landed (keep-copies verdict), no new tests,
      so no mutation check
- [x] Decide the mechanism (shared file installed next to the scripts vs
      kept copies). Keep a copy only where merging would break module
      self-containment or add indirection for no gain — say why in the
      notes and commit message (058 keep-rule) — KEEP THE COPIES,
      rationale in notes (no commit to carry it: verdict-only task)
- [x] Reuse the mechanism decision from 127 if it already ran (recorded
      in 127's notes); if this task runs first, record the decision here
      for 127/129 — 127 ran first (keep copies); same verdict applied
      to this cluster, verdict recorded in notes, pointer added to 129
- [x] Tests green after the refactor; make lint; code-review; commit;
      move to unverified — no refactor so tests stay green; make lint
      ok; empty diff, review agents skipped per the empty-diff rule;
      commit: none (task-file-only change), moved to unverified

Notes: split from 058 on 2026-12-12 after the user confirmed the scope.
No other task builds on gamemode.sh/hypr-float.sh internals (121 is
monitor layout, 123 is mouse-tune), so no cross-task notes expected; if
a rename removes something a test greps, update the test in the same
commit.

---
date: 2026-12-20
commit: `none`
files: `none`
check: No live check needed — verdict-only task, no repo files changed (commit: none); gamemode.sh and hypr-float.sh are untouched (git diff empty). Review the keep-copies verdict and its rationale in this file's notes; the open install-layout question for 129 is recorded there and in 129's notes.
done: Verdict-only task: KEEP THE COPIES for gamemode/hypr-float helper dedup (cross-module prelude would dangle on per-module uninstall; ~60 shared stable lines already pinned by both test suites). User verified the rationale in notes.
notes: 2026-12-16: 127 ran first and settled the cross-module mechanism question at its cluster size: KEEP THE COPIES (058 keep-rule — per-module stow plus per-module uninstall in lib/uninstall.sh dangle a cross-module sourced file; ~20 lines of stable helpers with one warn-message difference is indirection for no gain; rationale in 127's notes). Apply the same keep-rule analysis to gamemode/hypr-float's larger helper set (read_option, raw_to_lua, apply_option, capture_originals, trim) and record the verdict in this task's notes; an installed shared prelude stays a valid option only if 129's full inventory justifies the install-layout change.
  2026-12-16 pickup (autonomous): baseline green BEFORE any change (058 scope rule): tests/gamemode.sh 25/25, tests/hypr-float.sh 33/33; make lint ok. Exact duplication surface (function bodies extracted from both scripts and diffed): IDENTICAL — trim (6 lines), require_session (5), read_option (11), read_state (9), capture_originals (10), 41 lines total. DIFFERS — raw_to_lua: 29 lines common, hypr-float adds a 15-line 'css gap data' case (0.57 CCssGapData; upstream #14510/#16182); gamemode's six options are bool/int/float and never report that type, so the case is legitimately absent there. apply_option: same nesting algorithm, but gamemode inlines dry-run+eval (warn 'failed to apply $key=$literal') while hypr-float delegates to apply_lua (warn 'failed to apply: $lua'), which it also uses for CONVERT_LUA and the rule-toggle Lua. write_state: identical except two wording lines ('gamemode' vs 'float mode'). The arg-parsing loop and die/info/ok/warn are also near-duplicates but belong to cluster B (129, ~12 scripts), out of this cluster's scope. VERDICT (058 keep-rule): KEEP THE COPIES. (a) Self-containment: the same dangling mechanism as 127, re-verified from source this run — lib/uninstall.sh routes manifest rows per selected module (modules_csv filter + restore_module_for_target, lib/uninstall.sh:89-113) and removes that module's stow files, so a prelude owned by gamemode dangles for hypr-float when gamemode is removed (and vice versa); both module.conf carry REQUIRES=(hypr) only, and resolve_module_requirements (lib/install.sh:588) adds requirements at install time without preventing later per-module removal; hypr-float is OPTIONAL=1, so a control-center switch-off is another removal path. A third owner module just moves the dangling; lib/ is not sourceable at runtime from ~/.local/bin (inventory §C-2: a shared prelude 'changes the install layout', deferred to 129). (b) Indirection for no gain: unifying the ~60 shared lines would add a new installed file with an owner/uninstall story, missing-file guards in both scripts, tests for those guards, and parameterization of the deliberate divergences (state-file wording, warn message, hypr-float-only css-gap case, apply_lua indirection). The duplicated code is stable plumbing (two-line hyprctl getoption parsing, nested hl.config building) already pinned behaviourally by both suites: gamemode pins capture-once via a varying opacity stub, exact hl.config strings, corrupt-value abort, dry-run and session guards; hypr-float pins int and css-gap capture, named-table restore, exact eval strings and the same guards. Pre-set condition check: this task's pickup notes allowed an installed shared prelude only if 129's full inventory justifies the install-layout change — 129 has not run (todo/), so the condition is unmet and the keep-copies verdict stands; revisit only if 129 justifies the layout change. Pointer note added to 129. Existing coverage verified: every helper in the cluster is exercised through on/off/toggle/status paths, so no new tests were added (task requires mutation checks only for new tests). Empty repo diff (verdict lives in git-ignored task files only): code-review agents skipped per the empty-diff rule; the verdict was verified directly against sources (both scripts, both test files, lib/uninstall.sh, lib/install.sh, both module.conf, inventory §C, 127's notes). Cross-task: nothing moved, renamed or removed, so 121/123 need no note. User WIP modules/apps/home/.config/dolphinrc left untouched and unstaged (same as noted in 114/127).
