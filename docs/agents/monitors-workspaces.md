# Monitor and workspace ranges

The per-monitor workspace chain, in load order:

1. `hosts/<host>/monitors.conf.sh` — preset: `MON_WS_FIRST`/`MON_WS_COUNT`
   per monitor; `MON_COUNT=0` means auto-split. Source of truth; written by
   the Control center → Workspaces editor and by `lib/monitors.sh`.
2. `lib/monitors.sh` — `validate_ws_layout` (positive integers, total at most
   `WS_KEY_POOL`=12, no overlap), `distribute_ws_keys` (auto split:
   floor(12/N) slots each, remainder to the first monitors), `render_monitors`
   (writes `~/.config/hypr/monitors.lua` with a persistent `workspace_rule`
   pin per range, plus the installed copy `~/.config/hypr/monitors.conf.sh`).
3. Rendered `monitors.lua` — pins each range to its monitor and passes
   `ws_first`/`ws_count` to `workspaces.lua` through the hyprland.lua context.
4. `modules/hypr/.config/hypr/workspaces.lua` — binds: key n (1-9 digits,
   10 = "0", 11 = "minus", 12 = "equal") is bound only when workspace n
   exists, focus and move sharing one condition, so one key means one number;
   unmatched keys stay unbound. Sets the plugin up only for ranges contiguous
   from 1.
5. `modules/split-monitor-workspaces` plugin (optional; symlink at
   `~/.config/hypr/plugins/split-monitor-workspaces`) — registers hooks only
   inside `setup()`; `helpers.calc_base_index` derives a monitor's base index
   as the sum of the preceding monitors' counts, so it can represent only
   contiguous layouts.

Gotchas:

- A gapped preset (e.g. 1-3 + 7-12) is closed to 4-9 by the plugin unless the
  contiguity guard in `workspaces.lua` keeps it out; then ranges come from
  the pins alone (commit 649ec38).
- Workspace numbers above 12 have no bindable key, and a range not starting
  at 1 loses keys under the digit=number binding.
- The installed copy lives outside the repo (masked under ai-box): ask the
  user for `hyprctl workspaces` and `~/.config/hypr/monitors.conf.sh`.
- Reverting the preset to `MON_COUNT=0` lets the next `install.sh` re-split
  automatically and overwrite the live ranges.
