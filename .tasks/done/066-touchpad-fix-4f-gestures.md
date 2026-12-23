# Touchpad fix: 4-finger up nil command, 4-finger tap invalid

Live verification of 019 (commit `d1497e6`) found two broken laptop
gestures in `hosts/laptop/input.lua`:

1. **4-finger up (terminal)**: `hl.exec_cmd(terminal)` at line 89 fails
   with `bad argument #1 to 'exec_cmd' (string expected, got nil)` —
   `terminal` is a `local` in `modules/hypr/home/.config/hypr/hyprland.lua`
   and is not visible in `input.lua`. `dmenu` (line 98) has the same
   problem.
2. **4-finger tap (rofi)**: `hl.gesture` rejects `direction = "tap"`
   (`hl.gesture: invalid direction "tap"`, config error at line 94).
   Hyprland gestures do not support a tap direction; needs a different
   mechanism (check Hyprland docs) or removal.

- [x] Fix 4-finger up: provide the terminal command inside input.lua
      (local variable or shared mechanism) instead of the missing
      `terminal` local.
- [x] Replace or drop the 4-finger tap gesture; verify supported tap
      options against Hyprland docs before choosing.
- [x] Update `tests/configs.sh` and `tests/lua-binds.sh` accordingly;
      run `make lint` and the matching tests.

---
date: 2026-12-12
commit: `e76f684`
files: `hosts/laptop/input.lua tests/configs.sh tests/lua-binds.sh`
check: On the laptop after ./install.sh: 4-finger swipe up opens the terminal (kitty) without a Hyprland error; no 'invalid direction' config error at session start; quick sanity: 3-finger horizontal switches workspaces.
done: Live-verified on the laptop: 4-finger up opens kitty, no config errors at session start, workspace gestures intact.
notes: Found during live check of 019; error screenshots at
  personal/1.png and personal/2.png. The other six gestures from 019
  passed (workspaces left/right, pinch zoom, 3-finger down, 4-finger
  down, desktop host clean).
  Findings: Hyprland v0.57.2 source (src/managers/input/trackpad/TrackpadGestures.cpp dirForString) accepts only swipe/left/right/up/down/horizontal/vertical/pinch/pinchin/pinchout (+aliases); no tap direction exists, hyprgrass plugin (not vendored here) would be needed -> drop the 4-finger tap gesture. Repo convention (tests/lua-binds.sh header, osd.lua/emoji.lua): dofile'd files must not rely on hyprland.lua chunk locals, so input.lua gets its own local terminal/dmenu values. Pre-existing (out of scope): mouse-tune.sh save_state regenerates the whole input.lua from render_state and overwrites it, so running the tuner on a laptop wipes all gestures.
  Implemented: hosts/laptop/input.lua now defines local terminal = "kitty" (dmenu local dropped with the tap gesture); tap gesture removed. tests/lua-binds.sh: harness calls function gesture actions (pcall) so CMD kitty must appear; new checks GESTURE 4 up function, CMD kitty, reject GESTURE 4 tap; reject pass message generalized to 'does not register'. tests/configs.sh: new drift check comparing local terminal value in hyprland.lua vs hosts/laptop/input.lua. make lint ok; lua-binds 17/17, configs 9/9; make check all targets passed (doctor warnings = sandbox). Mutation checks red->green: removed local (CMD check fails), terminal=foot (drift check fails), re-added tap gesture (reject fails); file restored, trailing newline verified.
