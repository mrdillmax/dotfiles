# Optimization: remove the unreachable settings submenus from the installer menu

Commit 24c4324 unlinked `menu:settings` from the main menu (the rofi
control center became the daily-settings hub), but the settings case arm
and its nested submenus stayed in lib/menu.sh: settings, theme, idle,
lid, gamemode, binds, profiles — plus their menu_title_for arms, their
menu_action dispatch arms and the laptop-gate for lid. Recorded in
done/112's notes as a dead-menu-code finding.

User rules (2026-12-12): this task runs AFTER 121 (its replacement
mapping cites 121's monitor-layout entry); for each item show the
reachable replacement IN THE CONTROL CENTER — if there is none, list it
and ask the user instead of deleting (other reachable paths, e.g. a
keybind, are context for the question, not a replacement); keep
configure_monitors and every script still used elsewhere; keep the 131
verdicts as they are.

Baseline at filing (2026-12-12; RE-VERIFY at pickup — line numbers and
the control-center hub drift):

| Item (menu_items_for) | Dispatch arm | Control-center replacement |
|---|---|---|
| monitors | configure_monitors; configure_dock_layout | 121's monitor-layout entry + Dock layout (laptop-gated) — exists after 121; configure_dock_layout becomes orphaned -> decision list |
| mouse | mouse-tune.sh --repo | focus_mouse page (tests/control-center.sh pins it; 123's contract) |
| cursor | menu_action_cursor (installs the module) | picker lists INSTALLED themes only (done/112 note) — not equivalent -> ask |
| autostart | autostart.sh pick | menu_page "Autostart" |
| wallpaper / theme-generate / theme-menu | theme-menu.sh / generate_theme | wallpaper page + Dark/Light/Smart + color scheme (all call theme-menu.sh) |
| idle-status/apply/configure/watch | idle-tune.sh modes | idle toggle + idle_page — status/configure covered; apply/watch -> ask per item |
| lid-status/closed/open | lid-handler.sh modes | "Lid status" (laptop-gated) for status; closed/open live on the hardware switch binds (hyprland.lua) -> ask |
| gamemode-status/on/off/toggle | gamemode.sh modes | menu_page toggle + bind SUPER+SHIFT+G — on/off/status individually -> ask per item |
| binds-plain/rofi/json | binds-cheatsheet.sh modes | none in the control center; bind SUPER+SHIFT+K (--rofi) -> ask |
| profiles-status/apply/watch | monitor-profiles.sh modes | Dock layout (laptop-gated) + 121; watch -> ask |

Also decision-list (no menu item exists anywhere, predates 24c4324 or
is orphaned by the removal — user decides, no auto-deletion):

- the `spicetify` dispatch arm (no menu item references it;
  scripts/install-spicetify.sh stays — lib/packages.sh uses it)
- configure_dock_layout (lib/dock.sh:103, only caller is the monitors
  arm; monitor-area code is 121's territory — default KEEP)
- the `install` arm of menu_title_for (no menu navigates to it)

- [x] Run after 121; re-verify the menu structure and the control-center
      entries at pickup (baseline above is a filing snapshot)
- [x] Build the per-item replacement table: for each item cite the
      control-center function + line that replaces it; items WITH a
      replacement are deletion candidates
- [x] Items WITHOUT a control-center replacement: write them under
      ## Questions, ask the user (blocked move per the task workflow),
      and do NOT delete them or their dispatch arms until answered
- [x] Delete the approved items: menu_items_for case arms (settings,
      theme, idle, lid, gamemode, binds, profiles — only those whose
      items are all approved), the matching menu_title_for arms, the
      menu_action dispatch arms, and menu_unavailable_reason's lid
      gate only if the lid items go
- [x] Keep: configure_monitors (121 wires it), every module script
      (idle-tune, lid-handler, gamemode, monitor-profiles, theme-menu,
      autostart, binds-cheatsheet, mouse-tune — each reachable via
      binds or the control center), menu_run_script (sync/hooks still
      use it), scripts/install-spicetify.sh (lib/packages.sh uses it)
- [x] Do not touch 131's variables or verdicts (user, 2026-12-12);
      menu_menu_names is removed by 118 — leave it to 118, do not edit
- [x] Test baseline green BEFORE; tests/menu.sh's dry-run-forwarding
      assertion uses the theme-menu arm — redirect it to a surviving
      menu_run_script item (sync-status or hooks), do not drop the
      coverage; grep tests/ for every removed id and update assertions
      in the same commit
- [x] make lint; ./tests/run.sh; code-review; commit; move to unverified

## Questions

Per the user rule (2026-12-12): each item below has NO control-center
replacement; other reachable paths are context for the question, not
replacements. The theme slice shipped first (fa7b7d3); nothing below is
deleted until answered.

1. cursor: the menu item installs the cursor module
   (menu_action_cursor); the control center's "Cursor theme" row
   (appearance_page) lists already-installed themes only (done/112:
   not equivalent). Delete the item?
2. idle-apply, idle-watch: idle_page + the Features toggle cover
   status/configure/enable-disable; "apply the current profile now" and
   "re-apply on AC/battery change" have no control-center path.
   Delete or keep, per item?
3. lid-closed, lid-open: live on the hardware-switch binds (lid.lua
   switch:on/off -> lid-handler.sh closed/open); no control-center item
   (lid-status IS covered by the menu page's laptop-gated
   "Lid status"). Delete or keep, per item?
4. gamemode-status, gamemode-on, gamemode-off: the Features-page toggle
   + bind SUPER+SHIFT+G cover toggle; the row label mirrors the state.
   Baseline verdict: ask per item. Delete or keep each?
5. binds-plain, binds-json: the control center's Keybinds page runs
   binds-cheatsheet.sh --rofi (View binds) + bind SUPER+SHIFT+K; the
   plain table and the JSON output have no control-center path.
   Delete or keep, per item? (binds-rofi is covered.)
6. profiles-watch: monitors_page's Status / Apply layout rows cover
   status/apply (the Monitors row is laptop-gated); watch (hotplug
   re-apply via socat) has no path. Delete or keep?
7. Decision list (no automatic deletion):
   a. the spicetify dispatch arm — no menu item references it;
      scripts/install-spicetify.sh stays (lib/packages.sh uses it).
      Delete the arm?
   b. the install arm of menu_title_for — no menu navigates to it.
      Delete it?
   c. configure_dock_layout — when the monitors arm finally goes (after
      the settings answers), its only caller disappears; the control
      center's laptop-gated "Dock layout" row is a different code path
      (monitor-profiles.sh set-layout). Default KEEP: delete then, or
      keep?
   d. generate_theme (lib/theme.sh) and set_wallpaper (lib/wallpaper.sh)
      lost their only callers with the theme slice
      (generate_theme_if_possible duplicates the matugen logic
      standalone). Default KEEP: delete?

Notes: filed 2026-12-12 per the user's request; source: done/112's
vestigial-submenus note (recorded for 058/118). Order: after 118
(lib/menu.sh overlap) and after 121 (the monitors mapping cites its
entry) — a note was added to 121. The spicetify arm,
configure_dock_layout and the install title arm are decision-list
items, not automatic deletions. If the user declines the whole removal,
record the decision here and close the task (no-commit precedent: 056).

---
date: 2026-12-18
commit: `5502073`
files: `lib/menu.sh lib/theme.sh lib/wallpaper.sh`
check: Run ./install.sh and open the menu: Settings shows only Monitors, Mouse and Autostart (no Cursor, Idle and lock, Lid switch, Game mode, Monitor profiles, Keybind cheatsheet); the dry-run toggle still works; the control center is unchanged (Style/Appearance pages, idle toggle, Lid status, gamemode toggle, View binds, Monitors rows all still function); dropping a cursor theme into ~/.local/share/icons makes it appear in the control center's Cursor theme row.
done: Removed the resolved settings submenus: the cursor item (control center covers install via dropping a theme into a scanned icons dir) and the idle/lid/gamemode/binds/profiles arms (all items resolved by replacements or user answers), their title/dispatch arms and the lid laptop gate; plus the dead spicetify dispatch arm, the install title arm and the orphaned generate_theme/set_wallpaper. Kept per the user's 7c deferral: the monitors arm (configure_monitors; configure_dock_layout) -> follow-up todo/170. Live-verified by the user after ./install.sh.
notes: 2026-12-16 (from 121): 121 landed its monitor-layout entry as the Configuration row 'Monitor layout' (configuration_page, gated on $ROOT only — visible on desktop and laptop), routed via monitor_layout_page -> run_terminal --hold to modules/control-center/home/.local/bin/dotfiles-monitor-layout.sh (reuses configure_monitors; keep/restore watchdog). The monitors menu item maps to that row; configure_monitors stays.
  2026-12-16 (pickup): 121 landed (7080dd6 — Configuration row 'Monitor layout', gated on $ROOT); menu_menu_names already removed (4924639, 118 territory — nothing to do); 131 verdicts untouched. Test baseline green BEFORE (74 files, 1127 passed).
  2026-12-16: replacement table re-verified against the current control center (line numbers are a snapshot; cite function names): monitors -> monitor_layout_page via the Configuration 'Monitor layout' row; mouse -> Configuration 'Mouse' row runs mouse-tune.sh; autostart -> menu_page 'Autostart' runs autostart.sh pick; wallpaper/theme-generate/theme-menu -> Style page (wallpaper_page, theme_mode_page, theme_scheme_page, theme_accent_page — all theme-menu.sh --apply -> matugen); idle-status/configure -> idle_label + idle_page; lid-status -> menu_page 'Lid status' (laptop-gated); gamemode-toggle -> features_page toggle + bind SUPER+SHIFT+G (hyprland.lua); binds-rofi -> keybinds_page 'View binds' + bind SUPER+SHIFT+K; profiles-status/apply -> monitors_page rows (Monitors row laptop-gated). No replacement (-> ## Questions): cursor, idle-apply, idle-watch, lid-closed, lid-open, gamemode-status/on/off, binds-plain, binds-json, profiles-watch.
  2026-12-16: committed the theme slice only (fa7b7d3): theme case arm, the menu:theme settings link, the theme title arm, the wallpaper/theme-generate/theme-menu dispatch arms, and menu_action_wallpaper (helper of the deleted wallpaper arm — part of the item, not a separate decision). tests/menu.sh dry-run test redirected theme-menu -> hooks per the checklist; coverage kept (mutation check: broke menu_run_script's --dry-run forwarding, tests/menu.sh FAILed, restored green). make lint ok; full suite green after (74 files, 1127 passed). Code-review (Standards + Spec subagents) clean; the Spec agent's scope-creep finding was the pre-existing uncommitted modules/apps/home/.config/dolphinrc edit — excluded from the commit, left in the working tree.
  2026-12-16: generate_theme (lib/theme.sh) and set_wallpaper (lib/wallpaper.sh) now have zero callers repo-wide (grep-verified; generate_theme_if_possible duplicates the matugen logic standalone and does NOT call generate_theme — the Standards reviewer's contrary claim was wrong). Kept per the decision-list principle; Questions 7d asks.
  2026-12-16: moved to blocked — waits for answers to ## Questions (items without a control-center replacement + the decision list). Only the theme section was fully approved, so only it was deleted. When answered: delete each approved section's menu_items_for arm, menu_title_for arm and menu_action dispatch arms (menu_unavailable_reason's lid gate only if the lid items go); keep configure_monitors and every module script; grep tests/ for each removed id and update assertions in the same commit.
  2026-12-16: pre-existing repo issue noticed while running scripts/check-task-files.sh (not caused by this task): duplicate id 133 in personal/todo/ (133-audit-monitor-name-docs-exclusion.md and 133-mouse-tune-device-overrides-across-sessions.md). File names never change after creation, so renumbering needs the user's call; reported in the final message instead of a todo task.
  2026-12-18 (answers): 1 cursor - drop into the icons folder is the install path (user: control center already covers it); delete the menu item. 2 idle-apply+idle-watch: delete (functions unneeded). 3 lid-closed+lid-open: delete. 4 gamemode-status/on/off: delete. 5 binds-plain+binds-json: delete. 6 profiles-watch: delete. 7a spicetify arm: delete. 7b install title arm: delete. 7c configure_dock_layout: decide together with the monitors item's fate -> KEEP for now (monitors arm stays). 7d generate_theme+set_wallpaper: delete. Consequence: idle/lid/gamemode/binds/profiles submenu arms all become fully resolved -> delete their menu_items_for arms, title arms, dispatch arms, and menu_unavailable_reason's lid gate; cursor item out of the settings arm; monitors/mouse/autostart items stay (not approved for deletion, 7c pending).
  2026-12-18: deletions implemented per the answers: menu_unavailable_reason lid gate; menu_title_for arms install/idle/lid/gamemode/binds/profiles; menu_items_for arms idle/lid/gamemode/binds/profiles + the cursor and menu:* lines from settings; menu_action_cursor; menu_action arms spicetify/cursor/idle-*/lid-*/gamemode-*/binds-*/profiles-*; generate_theme (lib/theme.sh); set_wallpaper (lib/wallpaper.sh). Kept per 7c: the monitors arm (configure_monitors; configure_dock_layout) and lib/dock.sh. Cursor verified: control center list_cursor_themes scans /usr/share/icons, ~/.local/share/icons, ~/.icons and apply_cursor_theme writes gsettings + gtk settings.ini — dropping a theme folder into a scanned dir is the install path, no control-center change needed (user confirmed). Repo-wide grep: no references to any removed id survive (module scripts and their tests untouched). make lint ok; full suite green (78 files, 1226 passed, 0 failed — baseline drifted from the 74/1127 filing snapshot via meanwhile-landed tasks). make check: lint ok, test ok, doctor ok, audit FAILED — PRE-EXISTING: scan_secrets matches docs/agents/tool-docs/hypr-helpers.md:80 (git-ignored agent tooling, not in this diff); todo/167 is queued for exactly this fix. tests/menu.sh asserts only the maintenance menu (remove-modules) — no test changes needed.
  2026-12-18: code-review clean on both axes — Standards: pure deletions, no hard violations, no dangling refs repo-wide (menu_action_cursor/generate_theme/set_wallpaper zero hits; theme_wallpaper_path/theme_source_args still used; install-spicetify.sh alive via lib/packages.sh:272); Spec: all approved items removed, monitors arm + configure_dock_layout untouched (7c), settings arm keeps monitors/mouse/autostart, remaining dispatch arms byte-identical to HEAD. Committed 5502073 (+1/-115). Moved to unverified pending live ./install.sh verification.
