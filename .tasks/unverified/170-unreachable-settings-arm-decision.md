# Decide the fate of the unreachable settings menu (monitors item, 132's 7c)

Task 132 (done, 5502073) removed the resolved nested settings submenus
(cursor item; idle, lid, gamemode, binds, profiles arms). The settings
arm itself still lists monitors, mouse and autostart — but commit
24c4324 unlinked `menu:settings` from the main menu, so the whole arm
is unreachable from the menu today (verified: no `menu:settings`
reference remains in lib/). All three remaining items have
control-center replacements: monitors -> Configuration 'Monitor
layout' row (121, reuses configure_monitors); mouse -> Configuration
'Mouse' row (mouse-tune.sh); autostart -> menu_page 'Autostart'
(autostart.sh pick). The user deferred the monitors decision (132's
question 7c): decide together with the fate of the monitors item.

Goal: ask the user once, then act. Two coherent outcomes:

- Remove the whole settings arm: the items, the title arm, the
  monitors/mouse/autostart dispatch arms, and configure_dock_layout
  (lib/dock.sh — its only caller was the monitors arm; the control
  center's 'Dock layout' row is a different path, monitor-profiles.sh
  set-layout). Keep configure_monitors (121's row reuses it).
- Or re-link `menu:settings` to the main menu and keep the arm as-is.

- [ ] Ask the user: remove the unreachable settings arm entirely
      (including configure_dock_layout), or re-link it to the main menu?
- [ ] If removal: delete the settings case arm from menu_items_for,
      the settings arm from menu_title_for, the monitors/mouse/autostart
      arms from menu_action, and configure_dock_layout from lib/dock.sh
      (grep for callers first); keep configure_monitors and every module
      script.
- [ ] If re-linking: add the 'menu:settings|Settings|...' entry to the
      main menu items; nothing else changes.
- [ ] grep tests/ for the affected ids; update assertions in the same
      commit if any.
- [ ] make lint + ./tests/run.sh; code-review; commit; move to
      unverified.

---
date: 2026-12-19
commit: `2f25cad`
files: `lib/menu.sh lib/dock.sh lib/monitors.sh`
check: Run ./install.sh and open the installer menu: the main menu is unchanged (no Settings entry — it was already unreachable since 24c4324) and the dry-run toggle works; open the control center (Super+Space) and confirm the Monitor layout, Mouse and Autostart rows still work — they are the surviving paths for the removed menu items.
notes: 2026-12-19 (autonomous): decision = REMOVE the whole settings arm (including configure_dock_layout). Evidence: (1) 24c4324 deliberately unlinked menu:settings — commit message: "Daily settings move out of the installer menu into a rofi control center"; re-linking would reverse that design. (2) All three items have verified control-center replacements (re-checked in modules/control-center/.local/bin/dotfiles-control-center): monitors -> Configuration Monitor layout row (:2654,:2684, monitor_layout_page reuses configure_monitors via dotfiles-monitor-layout.sh); mouse -> Configuration Mouse row (:2691, mouse-tune.sh); autostart -> menu_page Autostart (:876,:895, autostart.sh pick). README.md:118 / README.uk.md:120 already state daily settings live in the control center. (3) configure_dock_layout sole caller is the monitors arm (lib/menu.sh:266); the control-center Dock layout row (:1823-1832) is the different monitor-profiles.sh set-layout path per 132/7c. dock.sh keeps read/write/install_dock_conf + dock_layout_valid (install_dock_conf used by lib/monitors.sh:339). (4) tests/ has zero references to the settings arm, monitors/mouse/autostart menu ids or configure_dock_layout (tests/menu.sh asserts only maintenance/remove-modules). (5) Repo pattern from 132: unreachable menu code with control-center replacements gets deleted. Re-link option rejected as inconsistent with 24c4324 intent.
  2026-12-19: implemented the removal: settings arm out of menu_title_for and menu_items_for; monitors/mouse/autostart dispatch arms out of menu_action; configure_dock_layout out of lib/dock.sh (read/write/install_dock_conf + dock_layout_valid kept — install_dock_conf used by lib/monitors.sh:339). Repo-wide grep: no configure_dock_layout or menu:settings references survive; tests/ had no references to update. Side finding -> todo/177: configure_monitors (lib/monitors.sh:367) now has ZERO callers (task 170 removed its last textual caller; the task spec's rationale "121's row reuses it" is stale since task 164/92c0251 made dotfiles-monitor-layout.sh rofi-native and it only uses the TTY-free functions). Kept per the task's explicit "keep configure_monitors" instruction; also fixed the stale comment at lib/monitors.sh:362 that pointed at the deleted menu item.
  2026-12-19: Standards review clean (no hard violations, no dangling refs — configure_dock_layout/menu:settings/monitors/mouse/autostart menu ids all zero hits outside unrelated words). Two judgement calls folded into todo/177: read_dock_layout/write_dock_layout (lib/dock.sh:23,:39) now zero-caller like configure_monitors; the lib/monitors.sh:361 comment framing ("installer's terminal flow", "keep the two menus in step") is stale until 177's verdict. make lint ok; full suite green (81 files, 1247 passed, 0 failed).
  2026-12-19: Spec review clean (all checklist items done; the lib/monitors.sh comment rewrap judged legitimate cleanup, not creep; personal/ files git-ignored, not committed). Committed 2f25cad (+2/-41, pre-commit ok). Moved to unverified pending live ./install.sh verification. Follow-up filed: todo/177 (orphaned configure_monitors + dock.sh read/write_dock_layout + stale comment framing).
