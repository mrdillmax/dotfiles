# Optimization: decide shared helpers for module-script boilerplate

Cluster B of the 058 dedup split (personal/repo-optimization-inventory.md
§C) — the largest one. die/ok/warn/info/notify/have are redefined in
~12 module bin scripts; read_state/write_state/load_state/save_state
appear in 4-5 scripts each, require_session in 4, and json_escape/trim
also occur in modules/binds-cheatsheet. The scripts run from
~/.local/bin and cannot source the repo's lib/ — the copies are
deliberate self-containment.

- [x] Inventory the exact per-script helper set (name + body) and group
      by IDENTICAL semantics before claiming duplication — set_enabled,
      require_session and the state helpers may differ per module; a
      cluster that is not real gets dropped with a note, not merged —
      done mechanically (md5-compared bodies): die x13 (prefix-only
      difference), info x8, warn x9, ok x7, have/has x8, trim x3 and
      require_session (2 variants x2) are identical families; notify,
      the state helpers, set_enabled and json_escape are NOT real
      clusters (per-module semantics or single occurrence) — dropped
      with the breakdown in notes
- [x] Decide: an installed shared prelude (a file in ~/.local/bin sourced
      by the module scripts, installed once) vs kept per-script copies.
      Keep a copy only where merging would break module self-containment
      or add indirection for no gain — say why (058 keep-rule). This is
      the cluster where the keep-rule most likely applies; the decision
      and its rationale are the deliverable even if the outcome is "keep
      the copies" — KEEP THE COPIES (both keep-rule prongs apply); full
      rationale in notes
- [x] Reuse the mechanism decision from 127/128 if they already ran; if
      this task runs first, record the decision here for them — 127/128
      ran first (keep copies); this task closes the mechanism for
      bin-script boilerplate; pointer note added to 130
- [x] If anything merges: tests for the touched behavior exist and are
      green BEFORE the refactor (tests/menu.sh, tests/greeter.sh,
      tests/idle.sh, tests/nightlight.sh, tests/mouse-sensitivity.sh,
      tests/binds.sh cover parts of the surface) and green after it; the
      install layout change (if any) needs a module.conf/SYMLINKS update
      and a test for the new installed file — nothing merges, so no new
      tests; baseline green anyway (make lint ok, 74 files 1127/0)
- [x] make lint; code-review; commit; move to unverified — make lint ok;
      empty diff so the review agents are skipped per the empty-diff rule
      (verdict verified against sources); commit: none (verdict-only,
      task-file change only); moved to unverified

Notes: split from 058 on 2026-12-12 after the user confirmed the scope.
Run AFTER 127/128 (smallest cross-module instances first; they settle
the mechanism this task generalizes). Depends on nothing else. If a
merge adds an installed file, check task 063's lint-extension scope
before naming it (extensionless bins are 063's concern).

---
date: 2026-12-18
commit: `none`
files: `none`
check: No live check needed — verdict-only task, no repo files changed (commit: none); every module bin script is untouched (the only dirty file in the working tree is the user's pre-existing modules/apps/home/.config/dolphinrc WIP). Review the keep-copies verdict and the per-helper rationale in this file's notes; the dropped sub-clusters (notify, state helpers, set_enabled, json_escape) and the pointer to 130 are recorded there.
done: User verified on 2026-12-18 (read the keep-copies verdict and per-helper rationale in notes); verdict-only task, no repo files changed, so commit/files stay none.
notes: 2026-12-16: 127 settled the mechanism question for small clusters: keep copies (keep-rule — per-module stow/uninstall coupling dangles a shared sourced file; indirection exceeds ~20 lines of stable duplication; rationale in 127's notes). For this cluster the installed-prelude option must resolve: module ownership of the prelude file, per-module uninstall dangling (lib/uninstall.sh restores per selected module), missing-file handling in every consumer, and a test for the new installed file. 127's keep-rule verdict is the precedent at small size, not a blanket ban — decide on the full inventory.
  2026-12-16: 128 ran after 127 and extended the keep-copies verdict to the larger gamemode/hypr-float cluster (~60 shared lines: trim/require_session/read_option/read_state/capture_originals byte-identical; raw_to_lua/apply_option/write_state diverge deliberately — css-gap case, apply_lua, state wording; full rationale in 128's notes). 128's pre-set condition applies here too: an installed shared prelude stays a valid option only if this task's full inventory justifies the install-layout change (a new owned installed file with an uninstall story + missing-file guards in every consumer). Mechanism facts re-verified for both clusters: lib/install.sh:588 (REQUIRES adds at install only) and lib/uninstall.sh:89-113 (per-module removal).
  2026-12-16 pickup (autonomous): full cluster-B inventory, mechanically verified (extracted every helper body from all module bin scripts, md5-compared within each family). IDENTICAL families: die — 13 scripts byte-identical except the curated program-name prefix (autostart, binds-cheatsheet, control-center, gamemode, hypr-float, hypr-float-window, idle-tune, lid-handler, monitor-profiles, nightlight, ramcache, record, theme-menu); mouse-tune's colored 'error:' variant differs. info x8 identical; warn x9 identical; ok x7 identical (binds-cheatsheet's ok writes to stderr and mouse-tune's is colored — both excluded from the family); have/has — 8 scripts, one semantic (5 one-line have, control-center+ramcache multi-line, theme-menu names it has); trim x3 byte-identical (binds-cheatsheet, gamemode, hypr-float); require_session — 4 scripts in 2 byte-identical variants x2 (gamemode/hypr-float 5 lines; lid/monitor-profiles 6 lines adding a jq check). NOT real clusters (dropped per the first checklist item's rule): notify — 7 definitions (+autostart notify_msg) all semantically different (app title, $1 vs $* vs $@, dunstify vs notify-send, stdout vs stderr fallback, monitor-profiles DRY_RUN echo); state helpers read_state x4 / write_state x5 / load_state x3 / save_state x2 — every body a per-module state format (TSV kv; TSV 4-column monitor rows; KEY=VALUE with validation/CLI-override; PID file; managed Lua block); the only identical pair is gamemode/hypr-float read_state + write_state (wording diff) = 128's cluster, keep-copies already decided; set_enabled x3 (entry list vs hypridle service vs nightlight apply) all different; json_escape occurs once (binds-cheatsheet only) — not duplication; usage x11 is module-specific help text, out of scope. Mergeable surface: ~60-70 lines of stable one-liner-ish plumbing across 18 scripts in 14 modules.
  Mechanism analysis (re-verified from source this run): a prelude has no safe home. install_module_files (lib/install.sh:152-232) installs only selected modules' home/ trees (per-module stow); install_selected_modules (lib/install.sh:495-571) iterates MODULES with special-cased functions — there is no module-independent home-file path. The prelude would therefore live in one of the 14 consumer modules' trees; lib/uninstall.sh:89-113 routes manifest rows per SELECTED module (restore_module_for_target + modules_csv), so removing the owner dangles it for the other 13 modules' scripts; REQUIRES only adds at install time (lib/install.sh:588-599) and cannot prevent later removal, and hypr-float/nightlight/recorder/ram-cache/greeter are OPTIONAL=1 (control-center can switch them off). Every consumer would need a missing-file guard — either inlining the helpers back (dedup undone) or turning working tools dead. A new pseudo-module owner has the same dangling plus a feature-less user-facing entry. A module-independent install path changes the install layout itself (install.sh + manifest routing + uninstall + tests) — beyond this task. The repo-discovery option (dotfiles-control-center:18-23, dotfiles-monitor-layout.sh:28-58 source lib/ via readlink of the stow link) does not fit either: lib/common.sh's log helpers are the colored installer semantics (lib/common.sh:31-35) while the bin helpers are deliberately plain (waybar/daemon/rofi/lock contexts), so it would need a new lib file plus discovery+guard in 18 scripts — the indirection 127 already rejected at smaller size. Cost side adds: die's prefix is a curated string not derivable from $0 (record.sh -> 'record', dotfiles-control-center -> 'control-center'); mouse-tune's colored quartet and binds-cheatsheet's stderr ok cannot share a plain prelude; tests for the new installed file + guards; a new failure mode (missing/stale prelude) for scripts that today have zero runtime dependencies beyond system tools. Benefit side: ~60-70 lines of one-liner plumbing that never drifted (126-128 found none) and is already pinned behaviorally by the existing suites (tests/menu.sh, greeter, idle, nightlight, mouse-sensitivity, binds + 127's lid-handler/monitor-profiles exercise the scripts end-to-end).
  VERDICT (058 keep-rule): KEEP THE COPIES — both prongs apply: (a) merging breaks module self-containment (no owner survives per-module uninstall without dangling 13 other modules' scripts); (b) indirection exceeds the gain (owner + uninstall story + 18 guards + tests + prefix/variant parameterization > the ~60 lines of stable one-liners removed). 128's pre-set condition resolved: this full inventory does NOT justify the install-layout change. 063 check (done, 15c16ec): no file is added, so the extensionless-bin naming concern is moot; its lint (tracked *.sh + first-line-shebang files) would have covered a shebangless prelude named *.sh anyway. Mechanism decision for reuse (third checklist item): 127/128 ran first (keep copies); this task closes the mechanism for bin-script boilerplate — keep copies; recorded here, pointer added to 130. Baseline: make lint ok; ./tests/run.sh 74 files 1127 passed 0 failed (pre-work; no refactor landed, so nothing changed after). Empty repo diff (verdict lives in git-ignored task files only): code-review agents skipped per the empty-diff rule; the verdict was verified directly against sources (all 18 consumer scripts, lib/install.sh, lib/uninstall.sh, lib/common.sh, module.confs, inventory section C, 127/128 notes). Cross-task: nothing moved/renamed/removed — 121/123/113/115 need no note; 130 got a pointer (its 'share a format helper' option would be a new mechanism: no shared state-format helper exists). User WIP modules/apps/home/.config/dolphinrc left untouched and unstaged.
  Pre-existing finding (NOT this task, needs a user decision): scripts/check-task-files.sh (not wired into make lint/hooks/CI) fails on duplicate id 133 — todo/ has both 133-audit-monitor-name-docs-exclusion.md (no meta) and 133-mouse-tune-device-overrides-across-sessions.md (date 2026-12-12). Renaming a task file is forbidden by docs/agents/task-files.md after creation, so resolving the collision (renumber one at creation-time collision) is the user's call; flagged in the report, no todo task created for it.
  2026-12-18: fact for a reopened sibling-resolution design, from task 126 (empirically verified): ${BASH_SOURCE[0]} is the full path even when the script is invoked through a bare PATH lookup (~/.local/bin), so a sibling prelude sourced as $(dirname "${BASH_SOURCE[0]}")/prelude.sh resolves regardless of invocation style. Recorded here because the notes of 126 are git-ignored and this task owns the prelude mechanism decision.
