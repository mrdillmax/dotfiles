# Extract hyprland window rules and finish orchestration

Slice 5 of the hyprland.lua split (task 100): move the WINDOWS AND
WORKSPACES section into `window-rules.lua` and leave hyprland.lua as
orchestration only.

- [x] Create `window-rules.lua` as `return function(ctx) ... end` with the
      `app_workspace` helper and every window rule, reading monitors and
      app_workspaces from ctx; remove the section from hyprland.lua
- [x] hyprland.lua keeps only: HOME, monitors loading + fallback, colors
      loading + fallback, the ctx table, optional-module dofile order and
      the sub-file calls; load `hypr-float.lua` before `window-rules.lua`
- [x] Point tests at the new file: `tests/configs.sh` (window-rule reason
      check), `tests/pavucontrol.sh` (audio-mixer-float rule),
      `tests/hypr-float.sh` (hook before the first rule, now across files),
      `tests/optional-modules.sh` comment, and `tests/split-monitor.sh`
      still verifies the full chain
- [x] Mutation check: remove a rule's reason comment or move the
      hypr-float hook after window-rules, confirm the matching test fails,
      restore
- [x] `make lint` and `./tests/run.sh` green; full `make check`; live check
      = user reloads the session after `./install.sh` and confirms rules,
      workspace assignment and the hypr-float toggle

Notes: depends on 100, 151, 152, 153 (the splits change where tests look
       for hyprland.lua content). After this slice re-grep the repo for
       hyprland.lua references and update comments that still claim binds
       or rules live there (autostart.sh, hypr-float.lua, mouse-tune.sh,
       control-center, docs/system.md) where they are now wrong.

---
date: 2026-12-18
commit: `b458560`
files: `modules/hypr/.config/hypr/hyprland.lua modules/hypr/.config/hypr/window-rules.lua modules/control-center/.local/bin/dotfiles-control-center tests/configs.sh tests/hypr-float.sh tests/optional-modules.sh tests/pavucontrol.sh tests/style.sh`
check: After ./install.sh reload the Hyprland session and confirm: app window rules still apply (imv/mpv float, Obsidian/Vesktop land on their workspaces, pavucontrol/control-center/nwg-look float), the hypr-float toggle still works (SUPER+X minimize only while float mode is on), and binds-cheatsheet still lists the keybinds.
notes: depends on 100, 151, 152, 153.
  Findings: divider width is 78 (configs.sh uniqueness check) - reuse the WINDOWS AND WORKSPACES divider verbatim in window-rules.lua. suppressMaximizeRule (hyprland.lua:150) is a pre-existing unused local; move it with the rules untouched. configs.sh reason-check pattern must allow leading indent inside the section function; section-load loop gains window-rules. style.sh CONFIGS list gains window-rules.lua (header/em-dash check). pavucontrol.sh HYPR and hypr-float.sh hook-order check repoint; hypr-float.sh check becomes cross-file: hypr-float.lua dofile line < load_section("window-rules") line in hyprland.lua, and window-rules.lua must carry a rule. binds.sh/binds-cheatsheet unaffected (explicit BIND_SECTIONS list, no binds in window-rules.lua). Comment sweep: only control-center:909 is now wrong (plugin detection lives in workspaces.lua); autostart.sh, mouse-tune.sh, hypr-float.lua header and docs/system.md remain accurate. tool-docs line-number refs go stale but are git-ignored stamped notes - left alone.
  Implemented: window-rules.lua created (return function(ctx), monitors+app_workspaces from ctx, all 20 rules + app_workspace helper, divider reused verbatim); hyprland.lua reduced to orchestration (HOME, monitors, colors, VAR ctx vars, optional dofiles, load_section calls incl. window-rules). Tests repointed: configs.sh (reason check now indented-aware, section loop +window-rules), pavucontrol.sh (HYPR -> window-rules.lua), hypr-float.sh (cross-file hook check: dofile line < window-rules load line, plus a rule present in window-rules.lua), optional-modules.sh comment, style.sh CONFIGS +window-rules.lua. Comment sweep: control-center:909 updated (detection via workspaces.lua); autostart.sh/mouse-tune.sh/hypr-float.lua header/docs/system.md verified still accurate. Mutation checks: (1) deleted imv reason comment -> configs.sh FAIL 'window rules without a reason: 53' 15/16, restored -> 16/0; (2) moved hypr-float hook block after the window-rules load -> hypr-float.sh FAIL hook check 32/33, restored -> 33/0; both restores diff-verified with final newline. Targeted green: configs 16/0, pavucontrol 8/0, style 134/0, optional-modules 34/0, hypr-float 33/0, hypr-load-order 3/0, split-monitor 4/0 (real Hyprland --verify-config full chain), binds 40/0, binds-broken 11/0, lua-binds 31/0, hypr-zoom 13/0, ws-binds 12/0, gestures 2/0.
  Checks: make lint ok; ./tests/run.sh 77 files 1186/0; make check = lint ok, test ok, doctor ok, audit FAILED on a pre-existing hit: docs/agents/tool-docs/hypr-helpers.md:80 'allow_empty_password = false' trips the password pattern; that file is git-ignored local tooling, untouched by this diff, and task 152's log verified the same failure on a clean stash (git stash -u audit run). Full-repo rescan with the scanner's own pattern confirms hypr-helpers.md:80 is the only hit; window-rules.lua is clean.
  Code review (both axes, parallel subagents): Standards - no documented-standard violations; moved content byte-identical modulo indent (cmp); divider width 78 consistent; one nit fixed (style.sh CONFIGS alphabetical: window-rules before workspaces); one nit declined as in-scope-limited (configs.sh reason check scans only window-rules.lua, a rule re-added to hyprland.lua would escape it - task asked to point the check at the new file only). Spec - implementation fully matches, no scope creep, mutation results independently reproduced. Found but not fixed (out of sweep scope, pre-existing): dotfiles-control-center:2475 comment says input sensitivity/layout settings come 'from hyprland.lua'; since the earlier splits they live in input-config.lua (dofile'd from hyprland.lua, so not strictly wrong). No existing task covers it; next agent may fold the one-line comment fix into any control-center task.
