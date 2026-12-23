# Control center: rofi workspace layout editor

Edit the per-monitor workspace distribution through rofi instead of hand-editing
hosts/<host>/monitors.conf.sh: a "Workspaces" page in dotfiles-control-center
where the user picks, for each monitor, the first workspace number and the
number of slots it owns; the layout is validated with the same rules as
render_monitors, written back to the host preset and applied live. Builds on
task 011 (validate_ws_layout + MON_WS_FIRST/MON_WS_COUNT preset path, commit
e1e6362, in unverified/).

User decisions (2026-12-11 interview):

- Full editor (per monitor: first ws number + slot count), not a simple split
  picker or fixed presets.
- rofi UI in the control center (live system), not the install.sh terminal TUI.

Constraints (from lib/monitors.sh, do not re-derive):

- WS_KEY_POOL=12 keys (1-9, 0, minus, equal); keys are assigned positionally
  by slot order in hyprland.lua, so the only pool rule is sum(MON_WS_COUNT)
  <= 12 plus disjoint ranges, one positive-integer entry per monitor.
- render_monitors already validates and falls back (warn + auto split); the
  editor must reject invalid layouts before writing, reusing those messages.
- The existing Configuration > Monitors page (monitor-profiles.sh) is about
  physical monitor profiles/DDC and is laptop-gated; workspace layout applies
  to every host with hyprctl and must not be merged into that page.

- [x] Decide placement (new "Workspaces" entry on the Configuration page vs a
      top-level page) and the reuse path: the standalone control-center script
      vs lib/monitors.sh (source $ROOT/lib/monitors.sh with HOST_NAME/
      DOTFILES_DIR/REAL_HOME set, or a small helper); confirm with the user
- [x] Implement the editor page: show the current per-monitor layout; pick a
      monitor, then first number and count from rofi lists (1..WS_KEY_POOL,
      no free-text input); validate the whole layout, show the rejection
      reason, and only write when valid
- [x] Apply: write hosts/<host>/monitors.conf.sh preserving the monitor
      name/mode/position/scale arrays, render ~/.config/hypr/monitors.lua +
      the installed copy, then reload Hyprland (hyprctl reload) or notify
- [x] Tests in tests/control-center.sh (editor happy path writes the preset
      and renders; invalid overlap/over-pool rejected with a message; existing
      Monitors-page behavior unchanged) with a mutation check per
      tests/AGENTS.md
- [x] Update user-facing docs if they enumerate control-center pages
      (docs/system.md, control-center --help text)

---
date: 2026-12-20
commit: `4559a95`
files: `modules/control-center/home/.local/bin/dotfiles-control-center tests/control-center.sh`
check: after ./install.sh on desktop (2 monitors, live Hyprland session):
      1. Configuration lists a "Workspaces" entry (after Display); opening it shows one row per monitor with its current range (e.g. "HDMI-A-1 · ws 1-6 (6)", "DP-1 · ws 7-12 (6)")
      2. valid edit: pick the second monitor, change the slot count (e.g. 6 -> 5); the notification says "Workspaces applied; Hyprland reloaded"; hosts/desktop/monitors.conf.sh shows the new MON_WS_COUNT with every other line untouched; ~/.config/hypr/monitors.lua shows ws_first/ws_count matching; SUPER+workspace keys switch within the new ranges
      3. invalid edit: pick a first number that overlaps the first monitor's range; the rofi message shows "monitors 1 and 2 share workspace numbers" and nothing changes on disk or live
      4. over-pool edit: counts adding up above 12 are rejected with "... workspace slots exceed the 12 bindable keys"
      5. preset survives reinstall: after step 2, re-run ./install.sh — the layout stays (the preset is the source of truth); on a host whose preset ships MON_COUNT=0 (no recorded arrays), one edit generates the full preset in hosts/<host>/monitors.conf.sh
done: rofi workspace layout editor on the Configuration page: per-monitor first-number/slot-count picks, whole-layout validation with the installer's messages, preset write-back (backup + in-place edit or generation) then render_monitors + hyprctl reload; tests 77 -> 85, user verified live on desktop 2026-12-20.
notes: User live finding while verifying 011 (2026-12-11): editing hosts/desktop/monitors.conf.sh only takes effect after re-running ./install.sh (the Monitors flow renders monitors.lua); a plain 'hyprctl reload' does NOT re-render, and editing ~/.config/hypr/monitors.lua by hand works until the next install regenerates it. So the rofi editor must do all three in one action: write hosts/<host>/monitors.conf.sh (source of truth, survives reinstalls), render monitors.lua via the same code path as render_monitors, then hyprctl reload. Never write monitors.lua directly only - it would be reset on the next install (user's concern, answered by writing the preset).
  2026-12-14 design decisions (autonomous run, subtask 1 resolved without user confirmation per Autonomous mode): placement = new 'Workspaces' entry on the Configuration page (not top-level: the nine-page main menu is stable and tested; the entry is hyprctl-gated like 'Focus follows mouse' and repo-gated like the Update repo rows), placed after the Display block. Reuse path = source $ROOT/lib/common.sh + $ROOT/lib/monitors.sh inside an isolated subshell of the control center with the install.sh setup globals (DOTFILES_DIR/HOST_NAME/REAL_HOME/DRY_RUN/STATE_FILE/BACKUP_DIR): common.sh defines die/log/warn that would shadow the control center's own die, so it must not be sourced into the main shell. HOST_NAME = host_is_laptop ? laptop : desktop (the focus_mouse_persist precedent). Current layout base = the installed copy ~/.config/hypr/monitors.conf.sh (render_monitors always writes the resolved arrays there), with detect_monitors + distribute_ws_keys as fallback when it is missing. Validation reuses validate_ws_layout + WS_LAYOUT_ERROR verbatim. Write = sed the two MON_WS_* lines in place when the preset already records explicit arrays (hand-written content survives, the task-121 concern); otherwise generate the whole preset in write_repo_monitors' exact format from the live arrays (the desktop host ships MON_COUNT=0, so without this the editor would be dead there; the 'No preset' comment it replaces documents exactly this action). Apply = render_monitors (regenerates monitors.lua + installed copy, records in managed.tsv like the installer) then hyprctl reload. Docs: docs/system.md and --help do not enumerate Configuration entries (checked), so no doc change needed.
  Implemented (2026-12-14): dotfiles-control-center gains ws_load_layout (installed copy as base, detect+distribute fallback, app-ws resolution copied from render_monitors), ws_pick_number (1..WS_KEY_POOL rofi lists, current marked), ws_write_preset (sed the two MON_WS_* lines in place when the preset records explicit arrays; otherwise generate the whole file in write_repo_monitors' format), ws_edit_monitor (validate via validate_ws_layout, show WS_LAYOUT_ERROR via message(), write, render_monitors, hyprctl reload, notify), ws_editor_loop + workspaces_page (isolated subshell sourcing lib/common.sh + lib/monitors.sh with the init_setup globals; HOST_NAME via host_is_laptop). Configuration page: 'Workspaces' row after Display, gated on have hyprctl && [[ -n $ROOT ]], icon f0db (same as the Features workspaces-variant row); routed without exit like Monitors/Focus. Docs: checked docs/system.md, README(.uk), --help and docs/modules.md — none enumerate Configuration entries, so no doc change (subtask 5 closed as no-op). Tests: tests/control-center.sh 77 -> 84 checks (happy path writes preset preserving hand-written lines + re-renders lua/installed copy + reloads + redrawn rows; overlap rejected with the installer's message and nothing written; generated-preset path for the shipped MON_COUNT=0 desktop preset; row gating on hyprctl/ROOT + routing). Existing Monitors-page behavior: the pre-existing Configuration rows tests (laptop list incl. Monitors, desktop hides Monitors) pass unchanged. Baseline before edits: make lint ok, control-center 77/77, monitors 20/20. Mutation check: 'if ! validate_ws_layout' -> 'if false' => FAIL 'overlap rejection' (83/1, invalid layout written); restored (diff-verified) => 84/84 green.
  make check (2026-12-14): lint ok, test ok, doctor ok; audit FAILED pre-existing and unrelated to this diff: 'Monitor portability' flags docs/agents/tool-docs/hyprland.md (git-ignored local tool-doc with 'DP-1' examples; audit excludes tests/ but not docs/agents). The diff adds monitor names only in tests/ (excluded by the check).
  Code review, Standards axis (2026-12-14): (1) hard-ish: new rofi_pick stubs answer plain numbers, never the real row format 'N (current)' that ws_pick_number emits — the strip branch ('') is untested; fix stubs to echo '6 (current)' etc. where the pick is the current value. (2) comment 'die/log/warn that would shadow' is half-true: only die is shadowed (CC defines die; log/warn/info are not defined in CC, they are merely provided by common.sh); reword. (3) Configuration-row gate comment overstated ('needs hyprctl'): the editor tolerates missing hyprctl (fallback notify); the gate is a menu choice; reword. (4) judgement: ws_write_preset writes the preset without the backup_path/write_repo_monitors do (rofi selection IS the confirmation; git covers the repo file, but add backup_path for parity with the installer). (5) judgement, accepted: duplicated detection-fallback/APP_WS/preset-header blocks mirror lib/monitors.sh — write_repo_monitors needs tui_confirm (lib/tui.sh, not sourced here); extracting shared helpers would refactor installer code beyond this task. Mutation check already recorded in notes (red 83/1 -> green 84/84).
  Code review, Spec axis (2026-12-14): no scope creep, no defects; one gap fixed — the spec's 'invalid overlap/over-pool rejected' test requirement was only half covered (overlap only). Added an over-pool test (count 12 on the second monitor -> '17 workspace slots exceed the 12 bindable keys', nothing written). Question raised and accepted as-is: if render_monitors fails after the preset write, the message shows the reason and the preset (source of truth) still applies at the next install; the stale installed copy only survives until then. Review fixes applied: rofi_pick stubs now answer the real row format incl. 'N (current)' (strip branch exercised); shadowing/gate comments reworded (only die is shadowed; the hyprctl gate is a menu choice); ws_write_preset now backs the old preset up via backup_path like write_repo_monitors. Mutation re-run on the final test set: validate stubbed -> 2 FAIL (overlap + over-pool, 83/2); restored (diff-verified) -> 85/85 green.
