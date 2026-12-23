# Hyprland: focus follow mouse configuration

Add focus follow mouse with configurable behavior (0–3) as described in Hyprland docs.

Already in place: default stays `follow_mouse = 1` (hyprland.lua input block,
matches Hyprland's own default). Remaining work below.

## Plan

- [x] `modules/hypr/.../hyprland.lua`: comment above `follow_mouse` documenting
      the four modes (off / always / detached / separate, wiki wording).
- [x] `modules/mouse-sensitivity/.../mouse-tune.sh`: manage `follow_mouse` —
      `FM_INIT` from `getoption input:follow_mouse` (default 1), main-menu entry
      with the four modes, field included in `render_state`, `reset_live` and
      `--show`, so tuner saves never drop a value saved elsewhere (Q5=A).
- [x] `modules/control-center/.../dotfiles-control-center`: new "Focus follow
      mouse" entry on the Configuration page (row shown only when `hyprctl`
      exists): submenu lists the four modes, current marked "(current)"; on
      pick — apply at runtime via `hyprctl eval 'hl.config({ input = {
      follow_mouse = N } })'`, then `ask_confirm` "save permanently?"; save =
      targeted line update of `hosts/<host>/input.lua` (via ROOT) or
      `~/.config/hypr/input.lua` (fallback), other fields kept intact.
- [x] `tests/control-center.sh`: cover the new page — rows show the current
      mode, runtime apply command, save updates an existing `follow_mouse`
      line, inserts it when missing; one mutation check per AGENTS.md.
- [x] `make lint` + `./tests/run.sh`, code-review, commit, move to `unverified/`.

---
date: 2026-12-10
commit: `bd1821c`
files: `modules/control-center/home/.local/bin/dotfiles-control-center modules/hypr/home/.config/hypr/hyprland.lua modules/mouse-sensitivity/home/.local/bin/mouse-tune.sh tests/control-center.sh tests/mouse-sensitivity.sh`
check: after ./install.sh:
    1. Control-center → Configuration shows "Focus follows mouse"; the current mode (1) is marked "(current)"
    2. picking another mode changes focus behaviour immediately; answering No to the save question leaves the config files untouched
    3. answering Yes updates hosts/desktop/input.lua (visible in git diff) and ~/.config/hypr/input.lua; the mode survives hyprctl reload and reboot
    4. Control-center → Mouse (mouse-tune.sh) lists "Focus follows mouse" with the live value; changing and saving there keeps the value in input.lua
done: Verified live: Configuration lists Focus follows mouse with the current mode marked; picking a mode applies at runtime and, when saved, updates hosts/desktop/input.lua and the installed copy (survives reload/reboot); mouse-tune.sh shows and saves the live follow_mouse value after the get_option first-line fix.
notes: Facts: follow_mouse=1 already set in modules/hypr/home/.config/hypr/hyprland.lua:207 (since initial commit 6fd826f), no mode comment. Wiki-verified semantics: 0=off, 1=always focus on hover, 2=detached (click moves keyboard focus), 3=separate (click does not). Runtime API per mouse-tune.sh (Hyprland 0.57): hyprctl eval 'hl.config({ input = { follow_mouse = N } })'. Persistence path: hosts/<host>/input.lua (tracked, written by mouse-tune.sh which rewrites the whole file without follow_mouse). Tests stub pick_icon in tests/control-center.sh.
  Decisions: default stays follow_mouse=1 (already in hyprland.lua); rofi submenu page in control-center Configuration (option A from interview); save persisted (hosts/<host>/input.lua + live copy); tests in tests/control-center.sh. Open: whether to teach mouse-tune.sh the follow_mouse field so its save does not drop it (Q5, recommend yes).
  Decision Q5=A: teach mouse-tune.sh the follow_mouse field (read init via getoption, menu entry, render_state includes it) so its saves never drop a value saved from control-center. Control-center persists via targeted line update of hosts/<host>/input.lua (fallback ~/.config/hypr/input.lua) + ask_confirm before writing; no extra backup (repo file is git-tracked, undo via git).
  Implemented: hyprland.lua mode comment; mouse-tune.sh FM field (FM_INIT trimmed+default 1, menu entry, render_state/reset_live/--show); control-center follow_mouse_current + input_lua_set_follow_mouse + focus_mouse_page + focus_mouse_persist + Configuration entry gated on hyprctl. Tests: 10 new in tests/control-center.sh (45 total, green); mutation check done (removed have-hyprctl gate -> gating test red -> restored). make lint ok; make check all green (lint/test/audit/doctor). Note: get_option in mouse-tune.sh leaves a trailing space (raw=${raw##* } ) - pre-existing quirk, FM_INIT trimmed locally; other INIT fields survive via num_normalize.
  Review findings handled. SPEC (critical, fixed): get_option in mouse-tune.sh kept the LAST line of hyprctl getoption output; Hyprland 0.57 answers two lines ('int: N' + 'set: ...', verified in v0.57.2 src/ipc/s1/Commands.cpp:1747), so every option read returned the 'set' bool instead of the value (FM_INIT='false', sensitivity 0.00, accel 'true'). Root cause pre-existing: df6c3cc replaced the first-line sed parser. Fixed get_option to first line + strip 'type: ' prefix (repairs SENS/ACCEL/FNA/SCROLL/FM/TP together). Regression test: tests/mouse-sensitivity.sh (--show with two-line stub); mutation check: old parser -> 3 red assertions, restored -> green. STANDARDS (no hard violations): accepted-as-is - mode wording in 3 surfaces (task asked all three), follow_mouse_current duplicates the parser (repo convention: gamemode.sh/hypr-float.sh), FM_INIT unvalidated beyond prefix strip (matches FNA_INIT style), repo-write abort before live write is deliberate (partial save = false permanence); FIXED - awk insert now derives indent from the input line. make check fully green after fixes.
  Correction to the Implemented note: the FM_INIT whitespace trim was removed after the get_option fix (the parser no longer leaves a trailing space).
