# Control center: quick toggles move to Menu, idle/night light deduplicated

The Features page duplicates on/off rows that also live on Configuration
subpages (idle, night light) and keeps four frequently used toggles that
belong with the Menu page's quick actions. Target layout confirmed with the
user (interview 2026-12-19): each toggle lives in exactly one place, and the
Menu page holds the frequent quick toggles.

Target state:

- Menu page (menu_page): gains the Notifications, Night light, Game mode and
  Float mode rows next to Show/Hide Waybar, Lock, Autostart, Lid status.
  Toggling returns to the Menu page with refreshed labels (the features_page
  loop style, not menu_page's exit-after-action style).
- Features page (features_page): loses those four rows and their case
  handlers; keeps Idle and the rest (OSD, emoji picker, screen recording,
  startup lock, lid handling, battery alerts, RAM cache, automounting,
  workspace variant).
- idle_page (Configuration -> Idle): loses the "Enable/Disable idle" row —
  the toggle stays on Features — keeps the battery/AC dim/lock/off/suspend
  timers.
- nightlight_page (Configuration -> Night light): loses the "Enable/Disable
  night light" row — its only remaining toggle lives on the Menu page — keeps
  schedule, on/off time, location, temperature.

Facts checked against the code (2026-12-19, all in
modules/control-center/.local/bin/dotfiles-control-center): features_page
rows at :1086-1090 and handlers at :1109-1113; menu_page rows at :870-877,
handlers at :880-887; idle_page toggle row at :751, handler at :769-771;
nightlight_page toggle row at :650, handler at :657-659. The label/toggle
helpers (notifications_label, nightlight_label, gamemode_label, float_label,
notifications_toggle, nightlight_toggle, idle_toggle) are shared and stay
where they are. Tests assert the old placement in tests/control-center.sh
(:538-544 features split, :568-583 idle_page reload/toggle, :1564 label
loop). Docs do not enumerate page rows (docs/modules.md and docs/system.md
checked), so no doc change is expected.

- [ ] Move the four toggle rows and their case handlers from features_page
      to menu_page, keeping the `have` guards and the refresh-label loop
      (dotfiles-control-center).
- [ ] Remove the "Enable/Disable idle" row and handler from idle_page;
      idle_toggle stays (Features still uses it).
- [ ] Remove the "Enable/Disable night light" row and handler from
      nightlight_page; nightlight_toggle stays (the Menu page uses it).
- [ ] Update tests/control-center.sh for the new placement (features_page,
      menu_page, idle_page, nightlight_page expectations and the :1564
      label loop) and mutation-check the changed assertions
      (tests/AGENTS.md).
- [ ] make lint + ./tests/run.sh control-center; grep the repo for the
      moved row labels to catch stale references.

---
date: 2026-12-20
commit: `dd81315`
files: `modules/control-center/.local/bin/dotfiles-control-center tests/control-center.sh`
check: Після ./install.sh відкрий Control Center → Menu: чотири перемикачі (notifications, night light, game mode, float mode) стоять біля Show/Hide Waybar, Lock, Autostart; перемикач оновлює мітку на місці, без виходу зі сторінки. На Features-сторінці цих чотирьох уже немає (перемикач idle залишився там). Сторінки Configuration → Idle та → Night light більше не мають рядка Enable/Disable — лише таймери та розклад.
notes: Task 180 cites the control-center game-mode row as dotfiles-control-center:1112; after this task moves it to menu_page the line shifts — anchor on the row label, not the number.
  Scope re-verified against code (2026-12-20): move rows+handlers notifications(\uf0f3)/night light(\uf185)/game mode(\uf11b)/float(\uf2d2) from features_page to menu_page, keep idle there; drop the toggle row+handler from idle_page and nightlight_page. menu_page existing rows carry literal PUA icon bytes (cat -A); moved rows keep the \ufXXXX escape form from features_page, edit anchors avoid the PUA lines. Menu toggle handlers must not exit (loop style, like the existing Autostart row). idle_toggle comment says 'both callers gate on idle-tune.sh' — after the move only features_page calls it, comment needs updating. Repo-wide grep: moved labels live only in dotfiles-control-center + tests/control-center.sh; no doc change. Tests to update: :327-341 nightlight_page (add toggle-row absence), :398-412 (night light row -> menu_page), :547-584 (idle_page: no toggle row, no idle-tune.sh call), :1414-1503 (four float blocks -> menu_page), :1563-1575 (label loop drops the four + absence check), :1577-1595 (menu test flips: four present, rest absent). :3118-3136 menu reload-rows test unaffected.
  Mutation round 1 (Check subagent): M1 red (FAIL 'menu quick toggles:'), M2 red (FAIL 'the Features page rows are wrong:'), M5 red (FAIL 'float mode toggle: calls= notes=' — the fail branch prints that, not the pass text). M3/M4 were red-MISSED: my anchored negatives '^(Enable|Disable) idle|night light' never match because the pick_icon stub captures raw icon|label rows. Fixed both to '\|(Enable|Disable) ...' (matches after the pipe; verified GNU grep, title line has no pipe); suite green again 156/0. M3/M4 re-run pending. make lint ok; ./tests/run.sh control-center green.
  Mutation round 2 (same subagent): M3 red (FAIL 'idle_page reload: Idle'), M4 red (FAIL 'nightlight page rows: Night light'), one failing check each, restores cmp clean, final suite 156/0, git diff --stat only the two task files. All five changed-assertion mutations now proven red/green. make lint ok after the assertion fix.
  code-review (two axes, parallel): Standards — no hard violations; one judgement call (four-label list repeated inline in tests at the features-absence and menu-presence checks) left as-is per the file's existing inline-list style. Spec — no findings: all four target-state outcomes, have guards, loop-style handlers, and the four test aspects verified by the reviewer; checks re-run green (156/0, lint ok). Visual check: control-center menus are rofi (layer-shell) — the documented gamescope gap yields no frames (docs/agents/tool-docs/gamescope.md), so the property-level fallback applies: tests/control-center.sh renders the pages and asserts rows/handlers.
