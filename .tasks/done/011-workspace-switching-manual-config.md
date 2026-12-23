# Workspace switching: manual configurability (ws count, monitors, keys)

Let the user override the automatic workspace distribution: choose how many
workspaces each monitor owns, which monitor gets which range, and which keys
switch them.

- [ ] Decide the interface (host preset fields in monitors.conf.sh vs Control Center)
- [ ] Keep the automatic 12-key distribution as the default
- [ ] Validate the layout: keys cover all slots, ranges do not overlap
- [ ] Test the override path (tests/monitors.sh)

Notes: split off from the 12-key distribution task (2026-12-04). The basic case
       must stay automatic: no manual ws-count input for 2/3/4 monitors.

---
date: 2026-12-11
commit: `e1e6362`
files: `lib/monitors.sh tests/monitors.sh hosts/desktop/monitors.conf.sh hosts/laptop/monitors.conf.sh`
check: after ./install.sh on desktop (2 monitors, native variant):
    1. default unchanged: ~/.config/hypr/monitors.lua still has the automatic 6+6 split (HDMI-A-2 ws 1-6, DP-1 ws 7-12), SUPER+1..6 and SUPER+7..0,-,= switch as before
    2. manual override: set hosts/desktop/monitors.conf.sh to MON_COUNT=2 with MON_WS_FIRST=(1 5) and MON_WS_COUNT=(4 8) (plus the MON_NAME/MON_MODE/MON_POSITION/MON_SCALE arrays), re-run ./install.sh, verify monitors.lua keeps ws_first=1/ws_count=4 and ws_first=5/ws_count=8 and the keys follow those ranges
    3. invalid layout: set MON_WS_FIRST=(1 3) and MON_WS_COUNT=(6 6), re-run ./install.sh, verify the warning 'monitors 1 and 2 share workspace numbers' and that ~/.config/hypr/monitors.conf.sh falls back to the automatic 6+6 split
    4. revert hosts/desktop/monitors.conf.sh to MON_COUNT=0 afterwards
done: Live-verified on desktop (2026-12-11): the user confirmed the layout behaviour works ("Перевірив, наче все ок") after editing the host preset and re-running ./install.sh.
notes: Resumed after server restart; previous session ended in research, no code changes were made (clean tree at 11d5b50).
  Research: host presets already carry MON_WS_FIRST/MON_WS_COUNT; render_monitors (lib/monitors.sh) honors them only when MON_COUNT>0 and does no validation; MON_COUNT=0 auto-distributes the 12-key pool (floor(12/N), remainder first). hyprland.lua binds keys in range order and silently drops slots beyond 12 keys; overlapping ranges would pin one workspace to two monitors. build_layout asks for a uniform per-monitor ws_count with no pool cap. tests/monitors.sh covers only the auto path.
  Decision (interface): keep host preset fields in hosts/<host>/monitors.conf.sh as the manual interface; no Control Center UI. Layout is per-host static config rendered at install time; the Control Center is for runtime toggles, and the task requires the basic 2/3/4-monitor case to stay automatic.
  failed rc=124, see personal/logs/011-workspace-switching-manual-config.log
  Implementation approach (baseline was green: make lint ok, tests/monitors.sh 6/6): lib/monitors.sh gains distribute_ws_keys (the 12-key split extracted from the auto path) and validate_ws_layout (one positive-integer entry per monitor, total <= WS_KEY_POOL so keys cover all slots, pairwise non-overlap). render_monitors validates the preset path (MON_COUNT>0): on failure it warns and redistributes automatically, keeping the preset's monitors, and writes the resolved arrays into the installed copy so lua and conf never disagree. build_layout clamps the interactive ws_count input to the pool. hyprland.lua untouched: its 12-key break and malformed-range fallback stay as defense in depth.
  Implemented and verified: validate_ws_layout rejects short/missing arrays, non-positive-integer entries, totals above WS_KEY_POOL and overlapping ranges; render_monitors warns and redistributes (installed copy gets the resolved arrays), build_layout clamps its input. Host preset headers document the rules. tests/monitors.sh grew from 6 to 20 checks (manual override kept as-is, overlap/over-pool/missing-arrays/non-integer fallbacks, build_layout clamp). Baseline green before (lint ok, 6/6); after: make lint ok, full suite 704/704. Mutation checks done: validate_ws_layout stubbed to return 0 -> 8 FAIL; build_layout clamp disabled -> 1 FAIL (clamped preset); both restored, 20/20 green again.
  Foreign uncommitted changes observed in the working tree: tests/greeter.sh and tests/layout.sh (mtimes 08:40/08:43, before this task's edits) remove stale test assertions; not part of task 011 and left untouched/uncommitted. A parallel session also committed 481668b/c1f5865/67e5dfd/053ee32 (control-center Sound work) on top of 11d5b50 while this task was in progress; none of those commits touch lib/monitors.sh, tests/monitors.sh or hosts/*/monitors.conf.sh, so this task's commit will use explicit pathspecs and stay on top.
  Code review (two subagents, standards + spec): no hard violations. Spec claim that total<=WS_KEY_POOL misses 'keys cover all slots' for high ws_first (e.g. 1-9 + 11-13) is refuted by hyprland.lua:380-389 - the bind loop assigns ws_keys[key_idx] positionally, so 12 slots always get 12 keys regardless of workspace numbers; the break fires only above 12 slots total. Standards judgement calls accepted as-is: rule text duplicated in generator header + both host presets (intentional user-facing docs, presets are install.sh-confirmed); flat repeated test blocks match tests/monitors.sh style; WS_LAYOUT_ERROR out-param follows the LAST_BACKUP precedent in lib/common.sh; 13+ monitors exceeding the pool is pre-existing distribute logic moved verbatim, not a regression. Mutation checks were run live (8 red / 1 red, restored green).
  Discovery while answering the user's how-to question (pre-existing, not from this task's diff): the installer dropped every flag but --dry-run in 9ca2e37, yet stale './install.sh --monitors' references remain in lib/monitors.sh:106 (generator header), hosts/desktop/monitors.conf.sh:3,15 and docs/arch-install.md:78 + docs/arch-install.uk.md:78. The current flow is ./install.sh -> menu -> Monitors (configure_monitors), whose 'Edit hosts/<host>/monitors.conf.sh manually' option opens the file and renders it. Worth a small docs/comment cleanup task.
