# Waybar: workspace-apps indicator

Show which applications are open on which workspace in Waybar, so the user can see and switch to them.

Decided in the interview (2026-12-08):

- Real app icons inside every workspace chip (waybar `workspace-taskbar`
  mode; icons resolved from the icon theme like rofi does).
- Clicking the chip switches to the workspace (native); clicking an icon
  focuses that window (`on-click-window`; the command must use Hyprland's
  Lua dispatcher form — see the live-check fix below).
- At most 4 icons per chip (`max-icons: 4`: duplicates collapse first,
  then the list is trimmed).
- The focused window's icon gets highlighted (`update-active-window: true`
  + a `.active` CSS rule).
- Transient helper windows stay off the strip (`ignore-list`:
  `xdg-desktop-portal-gtk`, `hyprland-share-picker`).
- The `hyprland/window` focused-title module stays as it is (out of scope).

Subtasks:

- [x] Research: waybar 0.16.0 `hyprland/workspaces` renders per-workspace
  app icons natively via `workspace-taskbar` mode (man:
  waybar-hyprland-workspaces(5); source: `workspace.cpp` updateTaskbar /
  handleClick, `icon_loader.cpp` icon fallback chain). No custom script
  needed; updates are event-driven over Hyprland IPC.
- [x] `config.jsonc`: add a `hyprland/workspaces` section — format
  `{name} {windows}`, `format-window-separator: ""`, and a
  `workspace-taskbar` object (enable, update-active-window, max-icons 4,
  icon-theme `breeze-dark`, ignore-list, on-click-window).
- [x] `style.css`: style `#workspaces .taskbar-window` (spacing, hover)
  and the `.taskbar-window.active` highlight, matching the existing pill.
- [x] `tests/waybar-monitor.sh`: extend the existing structural config
  check (strip `//` lines, jq) to cover the new workspaces section.
- [x] `make lint` + tests, code-review, commit, move to `unverified/`.
- [x] Live-check fix: icon click did nothing because Hyprland 0.57 with a
  Lua config parses `hyprctl dispatch` as Lua; the classic
  `focuswindow address:...` syntax silently does nothing. Switched
  `on-click-window` to `hyprctl dispatch 'hl.dsp.focus({ window =
  "address:{address}" })'`; test now pins the Lua form; verified the
  command survives `sh -c` with a stub hyprctl.
- [x] Open question (user): no '+' overflow indicator when >4 icons —
  waybar 0.16.0 trims silently and cannot show a counter; user decided
  (2026-12-08) to keep the current behaviour, no change.

---
date: 2026-12-08
commit: `dc52ec2 f0e9229`
files: `modules/waybar/home/.config/waybar/config.jsonc modules/waybar/home/.config/waybar/style.css tests/waybar-monitor.sh`
check: after ./install.sh + waybar restart: clicking an app icon focuses that window (and switches to its workspace if it is on another one); chip click still switches workspace; the '+' overflow question remains open in the task file
done: Workspace chips now show per-workspace app icons (waybar workspace-taskbar mode, breeze-dark icons, max 4 with dedup, .active highlight, helper windows ignored); chip click switches workspace, icon click focuses the window via the Hyprland Lua dispatcher form (classic syntax is a silent no-op under Lua configs). Live-verified by the user; the '+' overflow indicator was declined (waybar 0.16.0 has no counter).
notes: Research: waybar 0.16.0 hyprland/workspaces natively renders per-workspace windows via {windows} placeholder + window-rewrite rules (class/title -> Nerd Font icon); also tooltips, max-windows, unique-icons. Man: waybar-hyprland-workspaces(5). No custom hyprctl script needed. Current config: modules-left uses plain hyprland/workspaces (default format); style.css styles the #workspaces pill. Workspaces are numbered 1..12 split per monitor (hyprland.lua); special:cam exists (show-special defaults false). Candidate app classes for icon map: kitty, firefox, obsidian, vesktop, steam, mpv, imv, qalculate-gtk, protonplus.
  Interview answers: icons inside every workspace chip (taskbar mode, real app icons); chip click = switch workspace, icon click = focuswindow address:{address} (Hyprland 0.57 syntax confirmed); max-icons 4 with dedup-first; update-active-window on with .active highlight; ignore-list hides xdg-desktop-portal-gtk and hyprland-share-picker; hyprland/window module untouched. Plan written in the task body; awaiting design confirmation.
  Live check found two issues: (1) icon click does nothing — root cause: Hyprland 0.57 with Lua config (this repo uses hyprland.lua with hl.dsp.*): 'hyprctl dispatch focuswindow ...' classic syntax is a shorthand for hl.dispatch(Lua) and silently does nothing, exit 0 (confirmed by Hyprland 0.57 wiki, HyDE#2114, omabox#427, noctalia#4890); fix = Lua form 'hyprctl dispatch hl.dsp.focus({ window = address:{address} })' as used by waybar community examples. (2) no '+' overflow indicator beyond max-icons: 4 — waybar 0.16.0 updateTaskbar trims silently, no counter support, {windows} text not computed in taskbar mode; needs user decision (drop limit vs file upstream issue).
  Fix (1) applied: on-click-window now the Lua dispatcher form; test pins hl.dsp.focus + address:{address}; quoting verified through /bin/sh -c with a stub hyprctl (args arrive intact); mutation red->green; waybar-monitor/style/layout 132 pass, lint ok.
