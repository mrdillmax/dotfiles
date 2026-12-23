# Hyprland float mode: Control Center entry and full-flow check

Expose the float-mode toggle in the Control Center Menu page and verify the
whole float mode end to end.

Depends on 005 (toggle script), 081 (minimize), 082 (titlebar), 083 (taskbar).

- [x] `dotfiles-control-center` Menu page: `float_label()` (state-file check
      like `gamemode_label()`), row after the gamemode one gated by
      `have hypr-float.sh`, icon f2d2; dispatch via
      `run_and_notify "Float mode toggled" hypr-float.sh toggle`
- [x] Extend `tests/control-center.sh`: entry appears with the helper stubbed,
      hidden without it (minimal explicit PATH), label follows the state file,
      selecting the row calls `hypr-float.sh toggle`; mutation check
- [ ] Live check (full flow): install hypr-float → enable via Control Center →
      open a window (floats, 600×400 centered, no border/gaps) → titlebar
      controls → minimize → restore → close → switch workspaces → disable
      (windows re-tile, gaps/border restored)

---
date: 2026-12-13
commit: `ee244de`
files: `modules/control-center/home/.local/bin/dotfiles-control-center tests/control-center.sh`
check:
  1. After ./install.sh: Control Center -> Menu shows 'Enable float mode' (icon f2d2) below the game mode row
  2. Select it: gaps/borders go to 0, existing windows float, titlebar and float taskbar appear
  3. Open a new window: floats 600x400 centered, no border, no gaps
  4. Titlebar buttons (minimize/maximize-restore/close) act on the window; SUPER+X minimizes the focused window and restores it on the next press (081)
  5. Minimized windows stay out of the float taskbar until restored; taskbar window chips update on open/close and right-click menu works (083)
  6. Switch workspaces with floated windows open; float taskbar follows
  7. Select 'Disable float mode': floated windows re-tile, gaps/border restored from the captured values, both bars stop, label back to 'Enable float mode'
done: Verified live 2026-12-13: the Menu row toggles float mode and the full flow (600x400 windows, titlebar, minimize, taskbar, workspaces, disable restore) works end to end.
notes: Plan (awaiting approval 2026-12-13): (1) dotfiles-control-center — float_label() next to gamemode_label(): readable $STATE_DIR/hypr-float.conf -> 'Disable float mode', else 'Enable float mode' (gamemode precedent; hypr-float.sh treats the state-file existence as enabled — toggle checks -r $STATE_FILE, off rm's it; CC STATE_DIR == hypr-float STATE_DIR, both ${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles). Menu page: 'have hypr-float.sh && specs+=(f2d2|label)' after the gamemode row (f2d2 = FA5 window-restore, presence in the installed JetBrainsMono Nerd Font verified in the 082 notes). Dispatch: case 'Enable float mode'|'Disable float mode' -> run_and_notify 'Float mode toggled' hypr-float.sh toggle; exit 0 (gamemode pattern). (2) tests/control-center.sh — stub hypr-float.sh logging args + STATE_DIR override in-subshell (idle-reload pattern): A) helper stubbed, no state file -> rows show 'Enable float mode'; B) helper absent via minimal explicit PATH (host ~/.local/bin carries the real helper — tests/AGENTS.md gotcha) -> row hidden; C) state file present -> 'Disable float mode'; D) picking the row calls the stub with 'toggle' + notify. Mutation check required (break label/gate, red, restore, green, record). (3) live full flow = the unverified check:. Dependencies 081/082/083 are committed (unverified/); their wiring already lives in hypr-float.sh (start/stop_titlebar, start/stop_taskbar), so no code blocker — the full-flow check exercises them together.
  Plan approved by the user 2026-12-13; implementing.
  Implemented 2026-12-13. Test baseline: tests/control-center.sh 64/64 green; make check (lint/test/audit/doctor) all ok (doctor WARNs are sandbox live-$HOME noise). Mutation checks (restored from /tmp/opencode/cc-backup, diff-verified each time): (1) drop 'have hypr-float.sh &&' gate -> 'float mode row hides without hypr-float.sh' red (1 failed), green after restore; (2) invert float_label condition -> both label tests red (2 failed), green after restore; (3) dispatch toggle->status -> 'float mode row calls hypr-float.sh toggle' red (1 failed), green after restore (64/64).
  Unrelated working-tree change found before commit: modules/apps/home/.config/dolphinrc gains [Search] What=FileContents — not touched by this task (likely a live app write-back through the stow link or a user tweak); left out of the commit, user decides.
