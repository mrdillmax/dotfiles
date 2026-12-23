# Control center: per-feature on/off toggles

After task 104 every module is installed; the control center becomes the one
place to switch features on and off, like the settings of a monolithic system
(KDE-style), without uninstalling anything: files stay linked, toggles only
change runtime state (user services, autostart, Hyprland lua sources, state
files). Depends on 104.

User decisions (2026-12-10 interview):

- Do not delete module files when switching a feature off; symlinks cost
  nothing and removal was called a kludge.
- Keep the code modular (KISS): small per-feature helpers behind one toggles
  page, not one big monolith; the system should feel reliable and unified.
- Scope: every optional module (greeter, idle, nightlight, osd, recorder,
  emoji, hyprtools, hypr-float, ram-cache, workspaces-split,
  split-monitor-workspaces) plus the controllable features (gamemode, lid,
  battery, autostart, ...).

- [x] Inventory the toggleable features and the mechanism for each
      (systemd --user unit on/off, autostart entry, hyprland.lua source
      line, state file); note which have no clean runtime switch
      (inventory in notes, 2026-12-14)
- [x] Design where the "disabled" state is recorded and confirm it with
      the user before implementing (confirmed 2026-12-14, Q1-Q4 below)
- [ ] Add a Features page to dotfiles-control-center with per-feature
      toggles, reusing the existing helpers
- [ ] Tests for every toggle (on/off/idempotent) and the docs update

## Design (confirmed 2026-12-14, interview Q1-Q4)

Q1=b (hybrid state recording), Q2=recommended scope, Q3=a (new Features
page, toggles move there), Q4=a (install.sh respects the disabled state).

State recording (hybrid, no second source of truth):

- Features with an existing helper state keep it: idle (idle.conf ENABLED,
  idle-tune.sh toggle), nightlight (nightlight.sh toggle, nightlight.conf),
  gamemode (gamemode.conf presence), hypr-float (hypr-float.conf presence),
  notifications (dunstctl pause), autostart apps (autostart.tsv,
  autostart.sh enable/disable/pick).
- Service-only features: the systemctl --user enabled-state IS the state, no
  new file. battery (battery-alert.service), ram-cache (psd.service),
  udisks (udiskie.service). Off = `systemctl --user disable --now <unit>`,
  on = `enable --now`. preload is a system service the repo never enables —
  not toggled.
- New small state files for the lua-guard features, key=value `ENABLED=0/1`
  (idle.conf pattern; absent file = enabled): `greeter.conf`, `osd.conf`,
  `emoji.conf`, `recorder.conf`, `lid-feature.conf`. NOT `lid.conf` —
  lid-handler.sh rewrites and removes that file as saved internal-panel
  state (lid-handler.sh:113-118, 203), so a feature flag there would be lost.
- Workspace variant: `workspaces-plugin.conf` ENABLED=0/1 records the plugin
  variant. The toggle reconciles state + the symlink
  `~/.config/hypr/plugins/split-monitor-workspaces` together; the row label
  reflects symlink presence (the runtime truth hyprland.lua detection uses).
  install.sh respects the state (Q4=a).

Lua guards (the "off" for bind-only features; files stay linked per the
2026-12-10 decision): each optional module's own .lua file starts with a
small guard that reads its state file via io.open (works in Hyprland Lua;
os.execute does NOT — 070) and returns early on ENABLED=0, so the binds are
not registered. No shared helper module, no new cross-module dependency
(osd's REQUIRES is empty today). greeter.lua's guard must os.remove the
stale marker before returning. After toggling a guarded feature: write the
state, `hyprctl reload`, notify; greeter takes effect at next login (say so).

Scope rows (Q2): hyprtools EXCLUDED (manual apps, nothing to toggle); lid
INCLUDED (new lid-feature.conf + lid.lua guard, laptop-only row); udisks
INCLUDED (udiskie.service). battery row only on battery hardware
(select_modules skips the battery module without /sys/class/power_supply/BAT*).

UI (Q3=a): new top-level "Features" page (9th, inserted after Menu):
`control_center_pages()`, `main_menu()` index case, icon array, `--help` and
the header comment ("Eight top-level pages" -> nine). Every feature toggle
moves there from menu_page(): idle, nightlight, gamemode, float,
notifications. Menu keeps actions only: waybar show/hide/restart, lock,
reload hyprland, autostart picker (delegates to `autostart.sh pick` — stays
in Menu per the approved Q3=a wording), lid status (laptop). New rows: osd
(swaysosd-server.service + osd.conf), emoji, recorder, greeter, lid switch,
battery, ram-cache, udisks, workspaces plugin variant (toggle writes state +
symlink and notifies that a FULL Hyprland restart is required — 070 proved
`hyprctl reload` does not re-initialize the plugin). Rows reuse existing
helpers where present and stay guarded like today's rows (have()/
host_is_laptop/unit-exists). The control center installs nothing (task 111
owns the install paths; do not touch config_install_cmd).

## Plan (subtasks, ordered)

1. Lua guards: state guards in modules/{greeter,osd,emoji,recorder,lid}/home/
   .config/hypr/*.lua reading $STATE_DIR/<feature>.conf (names above).
2. Features page in dotfiles-control-center: features_page() with all rows
   from the Design section; move the five toggles out of menu_page(); add the
   top-level page entry, icon and help text.
3. install.sh: skip the plugin symlink when workspaces-plugin.conf says
   ENABLED=0 (lib/install.sh:158-169, dry-run aware, info message).
4. Tests (read tests/AGENTS.md first): on/off/idempotent per toggle in the
   tests/control-center.sh style (the script is sourceable); lua-guard
   coverage following the ws-binds.sh / lua-binds.sh harness pattern; a test
   for the install skip. `make lint` + `./tests/run.sh` green.
5. Docs: update every mention of the control-center page list (grep
   "Eight top-level pages", docs/, README, --help); docs/modules.md only if
   markers change (tests/optional-modules.sh checks them).

If the session runs out of context mid-plan, move the remaining subtasks to a
new personal/todo/ task file per the root AGENTS.md workflow and note it here.

---
date: 2026-12-19
commit: `5a2e43b`
files: `lib/install.sh modules/control-center/home/.local/bin/dotfiles-control-center modules/emoji/home/.config/hypr/emoji.lua modules/greeter/home/.config/hypr/greeter.lua modules/lid/home/.config/hypr/lid.lua modules/osd/home/.config/hypr/osd.lua modules/recorder/home/.config/hypr/recorder.lua tests/control-center-rofi.sh tests/control-center.sh tests/lua-binds.sh tests/stow-link.sh`
check: After ./install.sh: (1) Control center -> Menu shows only actions (waybar/lock/reload/autostart/lid-status); Features page appears right after Menu. (2) Features lists 14 rows; toggle OSD off -> binds gone after reload, swayosd-server.service disabled; on -> back. (3) Toggle emoji/recorder off -> bind gone after hyprctl reload (no relogin needed). (4) Toggle lid handling off (laptop) -> lid switch bind gone. (5) Toggle startup lock off -> relogin: no greeter, autostart does not hang. (6) Toggle plugin workspaces on -> symlink ~/.config/hypr/plugins/split-monitor-workspaces appears; relogin applies it; off -> symlink removed, install.sh keeps it away (run ./install.sh with the feature off and confirm no symlink + 'disabled in state' message).
done: User verified live after ./install.sh: Menu keeps the plain actions only; the Features page lists all 14 toggles right after Menu; OSD/emoji/recorder/lid guards drop and restore their binds in both directions; the greeter guard clears the stale lock marker; the plugin-workspaces symlink follows the toggle and ./install.sh keeps it off. Suite green at commit (mutation checks red/green recorded in notes).
notes: 2026-12-13 (from 070): the user asked how to switch the plugin/native workspace variant — the symlink-presence switch (a7f9bb4 design) is undiscoverable without reading commits. Prerequisite: 070's detection fix (os.execute detection is always false under Hyprland's Lua 5.5 — the symlink switch does nothing until it lands). Manual switch today: rm/ln ~/.config/hypr/plugins/split-monitor-workspaces + hyprctl reload; a full install re-creates the symlink, so the toggle must record a 'disabled' state (checklist item 2), not rely on symlink absence alone. Control-center entries that shell out to removed install.sh flags: owned by 111 (control center installs nothing there).
  Task started (2026-12-14). Dep 104 done; prerequisite 070 detection fix already landed (8999c62, in unverified awaiting live relogin check). First todo = 105.
  INVENTORY (2026-12-14, checklist item 1 done):
  A. Clean runtime toggle already exists (helper + state in $STATE_DIR=~/.local/state/dotfiles):
     idle: idle-tune.sh toggle -> idle.conf ENABLED=0/1 + enable/disable hypridle.service (unit from hypridle package, not repo); Menu page row today.
     nightlight: nightlight.sh toggle -> nightlight.conf, starts/stops hyprsunset; nightlight.lua only restores/watches; Menu page row today.
     gamemode: gamemode.sh toggle -> gamemode.conf presence; Menu page row.
     hypr-float: hypr-float.sh toggle -> hypr-float.conf presence; Menu page row.
     autostart apps: autostart.tsv per-entry enabled flag (autostart.sh enable/disable/pick); Menu row delegates to pick.
     notifications: dunstctl set-paused (runtime only); waybar: process start/stop (Menu page actions).
  B. systemd --user units, clean switch systemctl --user disable --now / enable --now:
     osd: swayosd-server.service (repo unit); ram-cache: psd.service (repo unit; ramcache warming is manual);
     battery: battery-alert.service (repo unit); udisks: udiskie.service (repo unit; NOT in the 2026-12-10 scope list).
     Install enables services interactively (lib/services.sh tui_checklist); non-interactive run skips.
  C. Hyprland lua binds via pcall(dofile) probes in hyprland.lua (control-center, osd, nightlight, recorder, emoji, lid, hypr-float, greeter .lua):
     no runtime off-switch today; files stay linked (user decision), so off needs a state check inside the module's own lua (io.open works in Hyprland Lua, 070 note 4) + hyprctl reload.
     recorder: record.sh one-shot, bind only. emoji: rofimoji bind only. osd: binds + service (B).
     greeter: greeter.lua writes marker + runs greeter.sh at hyprland.start; off = greeter.lua skips lock when state says disabled (autostart.sh run already waits on the marker/greeter.lua pair).
     lid: lid.lua binds lid-handler.sh closed/open; lid.conf is saved-panel state, NOT an on/off switch; laptop-only (select_modules skips on desktop).
  D. Plugin symlink variant switch: ~/.config/hypr/plugins/split-monitor-workspaces presence = plugin variant (070 fix makes detection work); full install re-creates the symlink unconditionally (lib/install.sh:158), so a recorded disabled state must win; needs FULL Hyprland restart (070: reload does not re-init the plugin). workspaces-split is the native counterpart — one toggle, two module names.
  E. No clean runtime switch / nothing to toggle:
     hyprtools: hyprshutdown/hyprsysteminfo are manual apps; no binds, services or state — nothing to switch at runtime.
     lid: needs a new enabled/disabled state + guard (C) to be toggleable.
  STATE FILE CONVENTIONS seen: key=value conf (idle.conf, nightlight.conf), presence marker (gamemode.conf, hypr-float.conf), tsv with enabled column (autostart.tsv).
  INTERVIEW 2026-12-14 (answers): Q1=b hybrid per-feature state; Q2=ok (hyprtools out, lid in with a new state, udisks in); Q3=a new Features page, toggles move there, Menu keeps actions incl. the autostart picker; Q4=a install.sh respects the disabled state. Full design + ordered plan in the task body above; the autonomous agent executes steps 4-8.
  EXTRA FACTS: (1) lid.conf collision — lid-handler.sh writes it as internal-panel TSV and rm's it on restore, so the lid feature flag needs its own file (lid-feature.conf); (2) preload (ram-cache PACKAGES) is a system service the repo never enables; ramcache only reports on it — the ram-cache toggle covers psd.service only; (3) hypridle.service ships with the hypridle package (no repo unit); idle-tune.sh disable already stops it and keeps it off at login; (4) lib/install.sh:348 removes the plugin symlink on uninstall/restore paths — leave alone; (5) control-center is sourceable for tests (BASH_SOURCE guard at the end); (6) 070 (unverified) proved the plugin needs a FULL restart (relogin), not hyprctl reload — the variant row must say that.
  FINDINGS (implementation session): (1) OPTIONAL=1 marker is docs-only (scripts/modules-doc.sh renders docs/modules.md); tests/optional-modules.sh:102 actively asserts udisks has NO OPTIONAL=1 ('installed by default'). Decision: do NOT change any module.conf marker — the task design never mentions markers and rows are guarded by have()/unit_exists/host_is_laptop instead; docs/modules.md therefore stays. (2) select_modules (lib/modules.sh:10) installs both workspace variants unconditionally; the plugin symlink picks the runtime variant; install creates the symlink unconditionally, so the lib/install.sh state-skip is the only gate (Q4=a). (3) Main-menu icons are raw UTF-8 private-use codepoints (hexdumped: F02D Docs, F0C9 Menu, F1FC Style, F013 Config, F019 Install, F1F8 Uninstall, F021 Update, F011 Power); Features gets U+F1DE (sliders, unused) at index 2. (4) lua-binds.sh harness has no hl.on stub, so greeter.lua is untested there today; guard tests add a no-op hl.on. (5) Existing tests to update when the five rows move: control-center.sh L398 (night light menu row), L508-511 (idle menu row), L1255-1336 (float rows vs menu_page). (6) Lua state path: XDG_STATE_HOME or HOME/.local/state, + /dotfiles/<feature>.conf; installer STATE_DIR (install.sh:142) is the same tree. (7) 'Eight top-level pages' exists only in the control-center script itself; README/docs/system.md do not list control-center pages; --list-actions has no consumers.
  PROGRESS (implementation): subtasks 1-4 done, tests green. (a) Lua guards in modules/{osd,emoji,recorder,lid,greeter}/home/.config/hypr/*.lua: read $XDG_STATE_HOME/dotfiles/<feature>.conf via io.open (XDG_STATE_HOME or HOME/.local/state), skip binds on ENABLED=0; greeter guard also os.remove's the stale marker. luac -p clean; verified ENABLED=0/1 behaviour under lua 5.5. (b) dotfiles-control-center: new Features section (feature_state/feature_set_state/feature_flip/feature_label, unit_exists via captured systemctl output — no grep pipe under pipefail, unit_label, service_set/service_toggle, guarded_toggle, greeter_toggle (no reload, 'next login'), osd_toggle (conf+unit+reload), ws_plugin_link/workspaces_variant_toggle/label, features_page with 14 rows); five toggles moved out of menu_page (Menu keeps waybar/lock/reload/autostart/lid-status); Features inserted after Menu (index 2, icon U+F1DE); header comment + --help say nine pages. config_install_cmd untouched. (c) lib/install.sh: split-monitor branch skips the plugin symlink with an info message when $STATE_DIR/workspaces-plugin.conf says ENABLED=0. (d) Tests: lua-binds.sh +10 (hermetic XDG roots, hl.on stub, guard_case per feature, greeter marker removed/written); control-center.sh updated 3 old menu tests to features_page + new section (page list, 14 rows w/ labels, Menu clean, helper round-trip, guarded/greeter/service/osd toggles, ws variant, routing, main-menu index 2); control-center-rofi.sh: features_page in the page loop, Configuration routing index 3->4 + new Features routing check; stow-link.sh +4 install-skip cases. make lint ok; full suite 976 passed 0 failed (63 files). Mutation checks (red->restore->green): osd.lua guard neutered -> lua-binds FAIL 'osd.lua disabled still registers'; guarded_toggle reload removed -> control-center FAIL step 13; install skip grep ENABLED=0->2 -> stow-link FAIL 'plugin disabled'. BASH GOTCHA found: $(<file 2>/dev/null) returns EMPTY in bash 5.3 (the redirect breaks the $(<file) form) — use cat in tests. (e) Docs: only the script header/--help mention the page list; README/docs/system.md don't; OPTIONAL=1 markers unchanged (docs/modules.md untouched). NOTE: modules/apps/home/.config/dolphinrc has a pre-existing [Search] What=FileContents change NOT made in this session — user work, exclude from the commit. code-review subagents running.
  REVIEW FIXES (code-review subagents, both axes): no hard standard violations; scope creep none; wrong-behaviour none. Fixed per findings: (1) lib/install.sh disabled-state branch now also calls cleanup_split_monitor_plugin so a stale symlink does not survive a recorded ENABLED=0 (Standards: comment overstated 'keeps the symlink away' while only skipping creation); comment reworded, new stow-link test 'ENABLED=0 removes a stale plugin symlink' + dry-run counterpart 'dry-run keeps a stale plugin symlink' (23/0), mutation: neutered cleanup call -> both FAIL, restore -> green. (2) arg comments feature_label/unit_label: 'feature name' -> 'feature display-name'. (3) Spec review coverage gaps closed: osd_toggle re-enable direction, greeter_toggle re-enable ('Startup lock enabled — takes effect at the next login', still no reload), udiskie.service enable in service_toggle test, DRY_RUN+ENABLED=0 case. Accepted spec question, no change: lua guard match '\nENABLED=0' could also match ENABLED=01/0x; unreachable because only feature_set_state writes the file — noted, not tightened. FINAL: make lint ok; ./tests/run.sh 63 files 978 passed 0 failed; stow-link 23/0; control-center 75/0; control-center-rofi 20/0; lua-binds 31/0. Excluding modules/apps/home/.config/dolphinrc ([Search] What=FileContents — pre-existing user work, not this session). Committing next.
