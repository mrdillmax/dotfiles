# Extract hyprland workspace switching

Slice 4 of the hyprland.lua split (task 100): move the SWITCH WORKSPACES
section into `workspaces.lua` without changing either variant.

- [ ] Create `workspaces.lua` as `return function(ctx) ... end` with the
      require-based split-monitor-workspaces detection, the per-monitor
      range parsing from `ctx.monitors`, the plugin setup and the 24-bind
      loop; remove the section from hyprland.lua
- [ ] Keep the contract: `require`-based detection (never `os.execute`),
      absolute workspace targets 1-12, malformed monitors fall back to one
      12-slot range, `monitors.app_workspaces` untouched for the rules
- [ ] Rewrite `tests/ws-binds.sh` to dofile `workspaces.lua`, call the
      returned function with a stub ctx and the existing `hl` stub instead
      of extracting a text range; keep all five cases (native/plugin,
      two/empty/malformed monitors)
- [ ] Mutation check: break the plugin detection or the fallback range,
      confirm ws-binds.sh goes red, restore
- [ ] `make lint` and `./tests/run.sh` green; live check = user switches
      workspaces with and without the plugin symlink

Notes: depends on task 100 (loader helper). Task 152 must already scan
       bind sub-files, or add workspaces.lua to the cheatsheet scan here.
       hyprland.lua must call workspaces.lua after binds.lua.

---
date: 2026-12-18
commit: `471526c`
files: `modules/hypr/.config/hypr/workspaces.lua modules/hypr/.config/hypr/hyprland.lua modules/binds-cheatsheet/.local/bin/binds-cheatsheet.sh tests/binds.sh tests/configs.sh tests/style.sh tests/ws-binds.sh`
check: After ./install.sh: switch workspaces with SUPER+1..0, minus, equal (and SHIFT to move a window) with and without the split-monitor-workspaces plugin symlink; run binds-cheatsheet.sh --plain and --add and confirm the workspace binds still appear.
notes: depends on 100 and 152.
  Implemented: workspaces.lua is a section file (return function(ctx), ctx = mainMod + monitors); hyprland.lua calls load_section("workspaces", ...) after binds. Cheatsheet: BIND_SECTIONS=(binds workspaces). tests/configs.sh section list + tests/style.sh CONFIGS gained workspaces.lua. tests/ws-binds.sh rewritten to dofile workspaces.lua and call it with a stub ctx (all five cases kept). tests/binds.sh: work4 now expects ownership to pass from an empty binds.lua to workspaces.lua instead of falling back to hyprland.lua (hyprland.lua carries no binds anymore). Mutation check: require "plugins.nonexistent" -> ws-binds 3 FAIL (plugin cases); fallback count 12->6 -> ws-binds 3 FAIL (empty/malformed cases); restored from copy, diff clean, 12 passed. make lint green; ./tests/run.sh green (77 files, 1183 passed, 0 failed).
