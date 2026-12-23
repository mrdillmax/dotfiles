# Gate lid-switch binds so desktop config has no dead references

`binds-cheatsheet --broken` on desktop (commit 5068b42 verification)
reports:

```
switch:on:Lid Switch  -> lid-handler.sh not found (hyprland.lua:240)
switch:off:Lid Switch -> lid-handler.sh not found (hyprland.lua:241)
```

The lid-switch binds in
`modules/hypr/home/.config/hypr/hyprland.lua` are unconditional, but
`lid-handler.sh` comes from the laptop-gated `lid` module, so on
backlight/lid-less desktop hosts the binds are dead references. The
cheatsheet tool is correct; the config should not carry dead binds.

- [ ] Make the lid-switch binds laptop-only: either move them into a
      laptop-only snippet (same pattern as `hosts/laptop/input.lua`) or
      gate them on host/lid-module presence inside hyprland.lua.
- [ ] `binds-cheatsheet --broken` on desktop must print nothing;
      laptop keeps working lid switches.
- [ ] Update `tests/binds.sh` (or configs tests) to cover the gating.
- [ ] Add a check that runs `binds-cheatsheet.sh --broken` against the
      rendered desktop config in a temp `$HOME`, so future dead
      references fail the test instead of surfacing only live.

---
date: 2026-12-13
commit: `aa9ff33`
files: `modules/lid/home/.config/hypr/lid.lua modules/hypr/home/.config/hypr/hyprland.lua modules/binds-cheatsheet/home/.local/bin/binds-cheatsheet.sh tests/binds-broken.sh tests/lua-binds.sh`
check:
  1. Desktop: bind-cheatsheet.sh --broken prints 'No broken keybinds.' (no lid-handler lines).
  2. Laptop: close the lid with an external monitor -> internal panel disables; close without one -> suspend; open -> panel restored.

done: Verified live on both hosts: desktop binds-cheatsheet --broken is clean, laptop lid close/open behaves as expected.
notes: Found during live verification of 024; items 2 (--free-keys) and
  3 (--delete keeps symlink, config intact) passed. hyprland.lua has no
  host-conditional mechanism today (only os.getenv("HOME")); check how
  install.sh renders per-host files before choosing the pattern.
  Investigated. Pattern chosen: module-owned snippet — new modules/lid/home/.config/hypr/lid.lua with the two switch binds, loaded in hyprland.lua via pcall(dofile, HOME .. '/.config/hypr/lid.lua') like osd.lua/nightlight.lua (hyprland.lua:56-67). lib/modules.sh:23-24 skips the lid module on non-laptop hosts, so the snippet exists only where lid-handler.sh exists; no installer change needed (install_module_files links every home/ file, cf. modules/osd/home/.config/hypr/osd.lua). binds-cheatsheet.sh extras loop (line 297) gains 'lid' so laptop cheatsheets keep showing the binds. Tests: new tests/binds-broken.sh — desktop render (temp HOME, hyprland.lua only, stubs for every referenced command) must make --broken print nothing; laptop render (+ lid.lua + lid-handler.sh stub) stays clean and shows the binds. tests/lua-binds.sh gains lid.lua bind/CMD checks. Mutation: re-add the binds to hyprland.lua -> binds-broken.sh goes red.
  Code review done: Standards found a PATH leak in tests/binds-broken.sh (host PATH could provide the real lid-handler.sh from ~/.local/bin); fixed with an explicit PATH ($work/bin:/usr/bin:/bin) and re-verified the mutation goes red. Spec axis clean. Mutation check run twice (red with 3 FAILs, restored byte-for-byte, green). 'must print nothing' in the task body means no dead references; the tool prints 'No broken keybinds.' on success (pre-existing).
