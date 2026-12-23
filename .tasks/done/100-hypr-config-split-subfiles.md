# Split hyprland.lua into sub-config files

hyprland.lua (581 lines) holds everything in one file: monitors loading, vars,
autostart, look-and-feel, curves and animation nodes, input, all keybinds, the
workspace-switching variants A/B, and ~25 window rules. Split it into separate
Lua files loaded from hyprland.lua, with zero behavior change.

## Approved design (2026-12-13)

Six new files under `modules/hypr/home/.config/hypr/`, loaded from
hyprland.lua with zero behavior change. Every sub-file exposes
`return function(ctx)`; hyprland.lua owns the context table and calls each
function in order:

1. `autostart.lua` — the `hyprland.start` hook.
2. `look-and-feel.lua` — general/misc/decoration/animations, curves,
   animation nodes, dwindle (ctx: `colors`).
3. `input-config.lua` — default `input` block. The host override
   `~/.config/hypr/input.lua` keeps its role and stays loaded after it.
4. `binds.lua` — keybindings and cursor zoom (ctx: `mainMod`, command vars).
5. `workspaces.lua` — split-monitor-workspaces variants A/B and the workspace
   binds (ctx: `monitors`, `mainMod`).
6. `window-rules.lua` — `app_workspace` helper and all window rules
   (ctx: `monitors`, `app_workspaces`).

Order in hyprland.lua: optional module dofiles (`hypr-float.lua` still before
the window rules) → autostart → look-and-feel → input-config → host
`input.lua` override → binds → workspaces → window-rules.

Work is sliced because the split touches more than five files: this task is
slice 1, the rest are task files 151–154 in `personal/todo/`.

## Slice 1: loader and look-and-feel

- [x] Add a small loader helper to hyprland.lua that dofiles a sub-file and
      calls its returned function with a context table; build the initial
      context (`colors`)
- [x] Create `look-and-feel.lua` with the LOOK AND FEEL and MISC sections
      (general, decoration, animations, curves, animation nodes, dwindle,
      misc), taking `colors` from ctx; remove them from hyprland.lua
- [x] Point tests at the new file: `tests/configs.sh` compiles every hypr
      Lua config, reads the DPMS block from `look-and-feel.lua` and checks
      dividers across the config files; `tests/style.sh` lists the new file;
      `tests/split-monitor.sh` copies every repo hypr Lua file into the temp
      HOME (it executes hyprland.lua)
- [x] Mutation check: break the DPMS placement, confirm `tests/configs.sh`
      fails, restore
- [x] `make lint` and `./tests/run.sh` green; live check = user reloads the
      session after `./install.sh`

Notes: new files are stowed automatically, no install.sh change. Keep the
       `-- --- NAME ---` divider style only where a file has several
       sections; every file still needs the `-- name — ...` title line
       (tests/style.sh). Do not change what the config does: same values,
       same order.

---
date: 2026-12-13
commit: `f38b6f9`
files: `modules/hypr/home/.config/hypr/hyprland.lua, modules/hypr/home/.config/hypr/look-and-feel.lua, tests/configs.sh, tests/split-monitor.sh, tests/style.sh`
check: 1. ./install.sh, then reload Hyprland (hyprctl reload) or relogin.
  2. hyprctl configerrors is empty; gaps, borders, blur and animation timing look unchanged.
  3. Window rules, workspace binds and autostart still work (input/keybinds/rules are still in hyprland.lua this slice).
done: Slice 1 of the config split: look-and-feel and misc settings moved to look-and-feel.lua, loaded through load_section(name, ctx); tests updated and verified live.
notes: Analysis 2026-12-13: new .lua files under modules/hypr/home/.config/hypr/ are stowed automatically (modules/AGENTS.md), no install.sh change expected. Sections: MONITORS, VAR, AUTOSTART, LOOK AND FEEL, MISC, INPUT, KEYBINDINGS, CURSOR ZOOM, SWITCH WORKSPACES, WINDOWS AND WORKSPACES. Test/tool couplings found: tests/{configs,style,binds,ws-binds,hypr-zoom,hypr-float,optional-modules,pavucontrol,binds-broken,split-monitor}.sh and tests/gestures.sh wrapper; binds-cheatsheet.sh scans CONFIG + optional module files and --add writes into CONFIG; control-center config-files page and doctor --verify-config point at hyprland.lua (keep); matugen template named hyprland.lua is unrelated (outputs colors.lua). Load-order contracts: hypr-float.lua before window rules; input.lua host override after input defaults; workspace logic needs monitors + monitors.app_workspaces; look-and-feel needs colors. Design decisions (user, 2026-12-13): sub-files return a function taking a ctx table (no globals), six files, work sliced into 151-154.
  Slice 1 done 2026-12-13: added load_section(name, ctx) to hyprland.lua; created look-and-feel.lua as return function(ctx) (LOOK AND FEEL + MISC, colors from ctx). Tests: configs.sh now compiles every hypr dir *.lua, checks the load_section call, reads DPMS from look-and-feel.lua and checks dividers per file; style.sh lists the new file; split-monitor.sh copies all repo hypr *.lua into the temp HOME. Baseline: full suite 63 files / 948 passed / 0 failed; make lint ok. Mutation check: removed key_press_enables_dpms from look-and-feel.lua -> configs.sh FAIL (9/1); restored -> PASS (10/0).
  Review fixes 2026-12-13: dividers kept at column 0/78 chars so the repo-wide divider check still applies across files (configs.sh greps all hypr *.lua); loader/comment wording dropped the plural claim and now names dwindle too. Mutation checks: removing key_press_enables_dpms -> configs.sh FAIL; a 74-char divider -> FAIL; a syntax error in look-and-feel.lua -> FAIL; renamed load_section call -> FAIL; each restored to 10/0. Full suite 63 files / 948 passed / 0 failed, make lint ok. Kept plain dofile (no pcall) for core sections: install links them together, so a missing file is a broken install and should fail verification loudly.
