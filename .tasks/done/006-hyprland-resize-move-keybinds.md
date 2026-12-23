# Hyprland: Super+Shift+arrows resize windows, Super+Alt+arrows move windows

Rebind window resize and move to Super+Shift and Super+Alt instead of current bindings.

- [x] Identify current resize/move binds in hyprland.lua
- [x] Verify no conflicts with existing keybindings
- [x] Add Super+Shift+arrow resize binds (50 px per press, repeating = true) after the focus binds in hyprland.lua
- [x] Add Super+Alt+arrow move binds (direction, no follow) after the resize binds
- [x] Extend binds-cheatsheet so the new resize/move binds render as friendly text instead of raw Lua
- [ ] Run make lint and the test suite

---
date: 2026-12-09
commit: `fae2627`
files: `modules/hypr/home/.config/hypr/hyprland.lua modules/binds-cheatsheet/home/.local/bin/binds-cheatsheet.sh tests/binds.sh`
check: After ./install.sh: Super+Shift+arrows resize the focused window in 50 px steps (repeats while held; left/Alt caveat: use left Alt for move, right Alt is Compose); Super+Alt+arrows move the window in the layout direction; binds-cheatsheet shows the new binds as 'resize window' / 'move window <dir>'.
done: Super+Shift+arrows resize the focused window (50 px steps, repeating); Super+Alt+arrows move it in the layout. Binds added to hyprland.lua; binds-cheatsheet renders and tests cover the new patterns. User verified live after ./install.sh.
notes: Interview: user confirmed 50 px resize step with repeating = true; move without follow.
  Task premise check: no Super+Ctrl+arrow or any keyboard resize/move binds exist in the repo (grep modules/, hosts/, recorder.lua) — nothing to remove; Super+Shift+numbers (move to workspace) stays.
  API verified against Hyprland 0.57.2 source (src/config/lua/bindings/LuaBindingsDispatchers.cpp): window.move direction accepts left/right/up/down; window.resize takes { x, y, relative?, window? }.
  Caveat for live check: right Alt is Compose (compose:ralt in kb_options), so Super+Alt+arrows likely fires with left Alt only — same situation as the existing SUPER+ALT+R recorder bind.
  Checks: make lint ok; make check all targets passed (lint/test/audit/doctor); binds.sh 28/28 green after cheatsheet pattern tweaks; cheatsheet now renders the 8 new binds as 'resize window' / 'move window <dir>'.
