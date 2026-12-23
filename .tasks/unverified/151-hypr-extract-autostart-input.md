# Extract hyprland autostart and input defaults

Slice 2 of the hyprland.lua split (task 100): move the `hyprland.start`
hook and the default `input` block out of hyprland.lua. The host override
`~/.config/hypr/input.lua` keeps its role and must stay loaded after the
defaults.

- [x] Create `autostart.lua` as `return function() ... end` with the
      `hl.on("hyprland.start")` hook; hyprland.lua calls it through the
      existing loader
- [x] Create `input-config.lua` as `return function() ... end` with the
      `hl.config({ input = ... })` defaults (kb_layout, follow_mouse,
      sensitivity); remove the block from hyprland.lua
- [x] Keep `pcall(dofile, HOME .. "/.config/hypr/input.lua")` after the
      input-config call in hyprland.lua; comment in the file and
      mouse-tune.sh remain accurate
- [x] Add or extend a test asserting the load order (input defaults before
      the host override) without touching the live session
- [x] `make lint` and `./tests/run.sh` green; live check = user reloads the
      session after `./install.sh`

Notes: depends on task 100 (loader helper, ctx pattern, configs.sh/style.sh
       already updated). Gestures live in the host `input.lua`, not in the
       defaults; do not move them.

---
date: 2026-12-18
commit: `9f6e62d`
files: `modules/hypr/.config/hypr/hyprland.lua, modules/hypr/.config/hypr/autostart.lua, modules/hypr/.config/hypr/input-config.lua, tests/configs.sh, tests/hypr-headless.sh, tests/style.sh, tests/hypr-load-order.sh`
check: 1. ./install.sh, then reload Hyprland (hyprctl reload) or relogin.
    2. hyprctl configerrors is empty; keyboard layout us,ua with grp:caps_toggle and pointer sensitivity/follow-mouse behave as before.
    3. autostart.sh run fires at session start (SUPER+SHIFT+A menu still opens); mouse-tune.sh still overrides the input defaults.
notes: depends on 100.
  Baseline 2026-12-18 (pre-edit): full suite 76 files / 1161 passed / 0 failed, make lint ok.
  Slice 2 done in working tree: autostart.lua + input-config.lua created (return function() per task wording; load_section passes nil ctx, legal), hyprland.lua AUTOSTART/INPUT sections now load_section calls; host input.lua pcall stays after input-config. mouse-tune.sh header ('Loaded from hyprland.lua via pcall(dofile, ...)') and hosts/laptop/input.lua header stay accurate as-is. tests: new hypr-load-order.sh (lua harness runs the real hyprland.lua with stubbed hl + synthetic host override; asserts hook registered once, hook fires autostart.sh, INPUT order defaults-then-host); configs.sh call-site loop extended to autostart/look-and-feel/input-config; style.sh CONFIGS lists both new files; hypr-headless.sh stale comment updated (section files now ship in the repo). Mutation checks: swap order -> load-order FAIL; delete load_section(autostart) -> load-order FAIL + configs FAIL; sensitivity drift -> load-order FAIL; renamed loader call -> configs FAIL; all restored, grep FAIL lines confirmed, re-verified clean.
  Post-edit full suite 2026-12-18: 77 files / 1170 passed / 0 failed (baseline 76/1161: +hypr-load-order.sh 3, configs.sh +2 call-site checks, style.sh +4 title checks), make lint ok.
  Review 2026-12-18 (code-review, both axes): Spec clean (verbatim moves, order verified, gestures untouched, no live-session test); Standards clean (no hard violations; boilerplate duplication and the configs/style call-site lists are repo-standard-protected). Committed 9f6e62d after green suite; pre-commit ok.
