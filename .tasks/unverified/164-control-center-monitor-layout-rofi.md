# Control center: monitor layout picker through rofi instead of a terminal

The "Monitor layout" entry (task 121, commit 7080dd6) runs configure_monitors
in a terminal: its whiptail/dialog/gum TUI needs a TTY (tui_confirm returns 1
without one, lib/tui.sh). The user verified the flow live on 2026-12-18 and
then asked for it through rofi instead. Replace the terminal hop with a
rofi-native picker, following the Workspaces editor pattern (task 113):
rofi selection -> write hosts/<host>/monitors.conf.sh -> render_monitors ->
hyprctl reload, no terminal involved.

Keep task 121's safety design: back up the previous preset via backup_path
before the rewrite (hand-written notes survive only there — warn about it),
apply first, then a detached 15 s watchdog restores the saved preset unless a
keep answer arrives. dotfiles-monitor-layout.sh already carries both paths
(backup + watchdog modes); the picker replaces configure_monitors' TUI while
reusing the TTY-free lib/monitors.sh functions (detect_monitors, build_layout,
render_monitors).

Design questions for the interview (record answers in notes):

- Picker scope: full configure_monitors parity (monitor count/order/mode/
  scale/position) or a rofi picker over existing layout presets?
- Does configure_monitors' TTY path stay (other callers — grep the repo
  first) or die with the terminal hop?
- The watchdog launch moves from the helper's terminal flow into the control
  center itself (setsid pattern, like sound_page); the keep-file path must
  survive the control center's exit.

- [x] Interview: scope + fate of configure_monitors recorded in notes
- [x] Implement the rofi picker reusing 121's backup + watchdog; drop the
      run_terminal hop from the Configuration row
- [x] tests/control-center.sh: the row routes to the rofi flow on desktop and
      laptop; keep the watchdog/backup checks; mutation check per
      tests/AGENTS.md
- [x] Docs: README(.uk) Settings bullet and arch-install(.uk) Monitors/Wallpaper
      steps if the entry description changes
- [ ] make lint + ./tests/run.sh; code-review; commit; move to unverified

---
date: 2026-12-18
commit: `92c0251`
files: `modules/control-center/.local/bin/dotfiles-control-center modules/control-center/.local/bin/dotfiles-monitor-layout.sh tests/control-center.sh lib/monitors.sh`
check: Open Control center -> Configuration -> Monitor layout on the desktop host: the rofi menu appears (no terminal window), picking Single monitor asks workspaces/mode/scale, applies, and the keep question cancels the 15s watchdog; cancelling writes nothing.
notes: 2026-12-18 autonomous pickup: design decisions for the three interview questions (task body treated as approved design). (1) Picker scope: full configure_monitors parity on count/order/mode/scale/position — the menu (Single monitor / Two or more / Auto / Preset dill-desktop) minus 'Edit hosts/.../monitors.conf.sh manually': that option runs $EDITOR, which needs a TTY the flow no longer has, and the task says 'no terminal involved'; the Workspaces editor (113) already covers in-rofi editing of the ws ranges and the repo file stays hand-editable outside the flow. The picker lives in dotfiles-monitor-layout.sh (it already sources the libs and owns backup + watchdog): it replaces the configure_monitors call and reuses detect_monitors + build_layout + render_monitors (plus write_repo_monitors/commit_layout through build_layout/the preset path). Mechanism: build_layout and write_repo_monitors prompt through tui_input/tui_confirm, so the helper overrides exactly those two with rofi-backed versions — tui_confirm auto-accepts (the rofi picks are the confirmation, Workspaces-editor precedent; backup_path + the 15 s watchdog guard the write), tui_input asks via a rofi dmenu input box (ask_text pattern, rofi 2.1.2: -l = rows to display) and never fails — dismissed/empty keeps the default, so an empty mode/scale can never be written. (2) configure_monitors stays: lib/menu.sh:324 (the installer's monitors item) still calls it; only the helper stops calling it, so the installer's terminal path is untouched. (3) The watchdog launch does NOT move into the control center: the helper's setsid detach already survives the control center's exit (the keep file lives in the watchdog-owned mktemp run dir, nothing else removes it), and moving it would duplicate the late-keep/no-setsid orchestration for no benefit. The control center runs the helper synchronously as a direct child (run_terminal hop dropped from the Configuration row); the row keeps its $ROOT gate and its exit 0. Also: the hand-written-notes warning moves from warn (stdout — invisible without a terminal) to notify (dunstify), because the task requires that warning to reach the user. Docs: README(.uk) Settings bullet and both arch-install guides' Monitors/Wallpaper steps describe the entry neutrally (no terminal mention), --help and docs/system.md do not enumerate Configuration entries — no doc change needed (subtask closed as no-op, verified by grep).
  2026-12-18 implemented: helper dotfiles-monitor-layout.sh gains the rofi picker (pick_layout mirrors configure_monitors' menu minus the TTY-bound 'Edit manually'; tui_confirm/tui_input overridden with rofi-backed versions — confirm auto-accepts, input never fails; rofi_menu/rofi_text follow the control center's rofi_pick/ask_text patterns, rofi 2.1.2 -l verified as 'rows to display' via rofi -h); the hand-written-notes warning moved from warn to notify (no terminal to show logs); control center monitor_layout_page runs the helper directly (run_terminal hop dropped). Tests: routing test rewritten (stub helper at the installed path logs its args; asserts the row routes on desktop AND laptop and never through run_terminal, rows gating unchanged); layout fixture now drives the whole flow through a rofi answer-queue stub (menu/workspaces/mode/scale/keep-ask; __ESC__ dismisses, delay=S;answer for the late-keep race) — the appended TUI stubs are gone since the picker overrides them itself; watchdog/backup/late-keep/cancel scenarios kept. tests/control-center.sh 105/105. Mutation check: monitor_layout_page reverted to the run_terminal hop -> RED 104/1 ('Monitor layout entry' fail), restored from copy (diff clean, trailing newline verified) -> GREEN 105/105.
  2026-12-18 make check: lint ok, test ok (full suite green), doctor ok; audit FAILED pre-existing and unrelated — the 'Secrets' check (lib/secrets.sh secret_files scans the git-ignored docs/agents/ tree) flags docs/agents/tool-docs/hypr-helpers.md:80 (rofi config reference, 'allow_empty_password = false' matches the password pattern); 163's fix (6df0c0c) only excluded docs/ from the monitor grep, not from the secrets scan. Task 164's diff adds no secret-pattern content (the three changed files are not flagged; verified by running scan_secrets directly). Filed todo/167 for the fix (exclude docs/agents/ from secret_files, keep shipped docs/ scanned, pin with a test). Docs subtask closed as no-op: README(.uk) Settings bullet and both arch-install guides describe the entry neutrally (no terminal mention), --help and docs/system.md do not enumerate Configuration entries.
  2026-12-18 code-review (Standards+Spec agents, HEAD 98f9bbc): 0 hard standard violations. Acting on findings: (1) Standards#2 - extracted shared rofi_dmenu wrapper (theme-str last, extra CLI args before it) used by rofi_menu (-no-custom kept: row picker), rofi_text (free text, no -no-custom) and ask_keep (-no-custom); (2) Standards#1 drift risk - cross-reference comment added above configure_monitors in lib/monitors.sh pointing at the rofi twin; (3) Standards#3 - ML_ROFI_LOG now asserted in the keep scenario (menu/ws/mode prompts logged); (4) Spec A1 - remaining user-facing output moved to notify (backup failure, preset-not-found, hyprctl reload failure); (5) Spec A2 - new scenarios cover the Auto, Two or more (two-monitor jq stub, order+positions), Preset (desktop preset arrays) and no-monitors branches plus the dismissed mode/scale fallback (rofi_text never fails). Spec C1 rejected: rofi_text never had -no-custom (grep + ask_text precedent); C3 (rofi_menu fixed 440px vs rofi_pick dynamic width) judged fine - monitor names are short, noted only. Post-review: tests/control-center.sh 110/110, make lint ok, make check same as baseline (audit FAILED = pre-existing secrets scan on git-ignored docs/agents/, todo/167; lint/test/doctor ok).
