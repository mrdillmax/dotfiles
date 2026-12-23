# Replace split-monitor-workspaces: two variants to choose from (live-failure fix)

---
date: 2026-12-07
commit: `a218f69`
files: `lib/monitors.sh modules/hypr/home/.config/hypr/hyprland.lua install.sh tests/monitors.sh hosts/laptop/monitors.conf.sh hosts/desktop/monitors.conf.sh modules/split-monitor-workspaces/module.conf docs/modules.md`
check: after `./install.sh` (host desktop, 2 monitors, native variant):
  1. `~/.config/hypr/monitors.lua` regenerated: HDMI-A-2 ws_first=1 ws_count=6, DP-1 ws_first=7 ws_count=6
  2. SUPER+1..6 focus workspaces 1-6 on HDMI-A-2; SUPER+7..9,0,-,= focus 7-12 on DP-1 (keys `-`/`=`, not tested before)
  3. SHIFT+same keys move the window to that workspace on the same monitor
  4. vesktop opens on ws 8, obsidian on ws 9 (second monitor's slots 2/3)
  5. Laptop/single monitor: all 12 keys on the one monitor (ws 1-12)
done: Verified live on desktop (2 monitors, native variant): monitors.lua ws 1-6/7-12 split correct, SUPER+number binds work, SHIFT moves windows, vesktop/obsidian auto-place correct. Laptop single-monitor check deferred: laptop offline (task 067).
notes: b51d86c was the broken implementation (10 slots/monitor, binds landing on monitor 1);
  this commit is the fix. Plugin variant never tested live (user has no plugins/ dir,
  native variant active) — if it is ever selected, verify `smw.setup` receives
  monitor_priority/max_workspaces and stale-symlink cleanup on switching back.
