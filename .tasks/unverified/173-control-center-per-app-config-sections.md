# control-center: per-app configuration sections with reload and edit

The Configuration page is one flat row list (`configuration_page`,
`modules/control-center/home/.local/bin/dotfiles-control-center:2595`).
Config editing lives in one generic row "Config files"
(`:2643,2672` -> `config_files_page:2403`, a flat pick of 10 files:
hyprland.lua, control-center.lua, hyprlock/hypridle conf, waybar
config.jsonc/style.css, fish, kitty, rofi launcher.rasi, matugen
config.toml) that only offers edit. Reload/restart entries are
stranded in the Menu page: "Reload Hyprland" (`:874,887-894`) and
"Restart Waybar" (`:872,885` -> `waybar_restart:546`).

User decisions (interview 2026-12-19):

- Placement: inside the Configuration tab — no separate top-level menu.
- Behavior: per-app reload + per-app edit (not one generic reload/edit).
- Scope: every module with configs: hypr (incl. hyprlock/hypridle),
  waybar, rofi, kitty, dunst, fish.

Structure follows the existing nesting pattern: `style_page:1545` is a
rofi page whose rows open sub-pages (`wallpaper_page`, `theme_mode_page`,
...); do the same — one Configuration row per app, each opening a
sub-page with Edit (file pick -> `open_config`) and Reload/Restart rows.

- [x] Add per-app sub-pages under Configuration (Hyprland, Waybar, Rofi,
      Kitty, Dunst, Fish), each listing that app's config files with an
      edit action reusing `open_config:354`. Map every file currently in
      `config_files_page:2403` into an app section (hyprlock/hypridle and
      control-center.lua under Hyprland; matugen config.toml — decide and
      record: its own row or under the app that consumes it).
- [x] Add a Reload/Restart row per app where the app supports one.
      Verify each mechanism against the tool's docs before writing it
      (root AGENTS.md "External options and docs"; `docs/agents/tool-docs/`
      first): hyprland (`hyprctl reload` — existing code), waybar
      (SIGUSR2 vs the existing `waybar_restart` pkill+start — pick one and
      record why), kitty, dunst, fish, rofi (no reload: configs are read
      per launch — show the files only, no reload row).
- [x] Move "Reload Hyprland" and "Restart Waybar" out of `menu_page`
      (`:872-894`) into the new sections; keep the notify behavior.
- [x] Replace the generic "Config files" Configuration row with the new
      per-app rows; delete `config_files_page` once nothing references it
      (grep first), or keep it only if a decision above requires the flat
      view.
- [x] Tests (`tests/AGENTS.md` first): update the `configuration_page`
      row-visibility tests (`tests/control-center.sh:149,437,459,527,687`),
      the `menu_page` row-set assertions (`:1483,1490-1497` — Menu loses
      its two reload rows), and the page-function list in
      `tests/control-center-rofi.sh:98`. Add red-first tests for the new
      sub-pages: each app section lists its files, edit opens via
      `open_config`, and each reload dispatch calls the verified command
      (stub `hyprctl`/`pkill`/etc.). Mutation check: break one dispatch ->
      test red, restore -> green.
- [x] `make lint` + `./tests/run.sh`; `code-review` on the diff; commit
      in English; move to `unverified` with the live check: Control Center
      -> Configuration shows one row per app; each opens edit + reload;
      Menu page no longer lists Reload Hyprland / Restart Waybar.

---
date: 2026-12-19
commit: `28cf004`
files: `modules/control-center/.local/bin/dotfiles-control-center tests/control-center.sh tests/control-center-rofi.sh`
check:
  1. Control Center -> Configuration: one row per app (Hyprland, Waybar, Rofi, Kitty, Dunst, Fish, Matugen); the old "Config files" row is gone.
  2. Open each app row: the section lists that app's config files; picking a file opens it in $EDITOR. Hyprland/Waybar/Kitty/Dunst show a Reload/Restart row; Rofi/Fish/Matugen show files only.
  3. Run each reload row live: "Reload Hyprland" notifies "Hyprland reloaded"; "Restart Waybar" restarts the bar; "Reload Kitty" reloads kitty.conf (or notifies "Kitty is not running"); "Reload Dunst" reloads notifications config.
  4. Menu page: no "Reload Hyprland" / "Restart Waybar" rows; Show/Hide Waybar and Lock remain.
  5. Icon check: the app rows render glyphs (Hyprland logo, bell, fish, terminal, magnifier, paintbrush); note the Waybar row reuses the Menu's existing glyph.
notes: Baseline green: ./tests/run.sh control-center 134 passed 0 failed; make lint ok (2026-12-19). Verified reload mechanisms (tool-docs first): hyprland 'hyprctl reload' (moved menu code); kitty SIGUSR1 — 'pkill -SIGUSR1 kitty' is the repo matugen post_hook pattern (docs/agents/tool-docs/kitty.md:141-145; kitty also auto-reloads on file change, auto_reload_config 0.1s); dunst 'dunstctl reload' (dunst.md:123, repo post_hook); rofi none (per launch, per task); fish NONE — config.fish runs at shell startup, no cross-process reload (fish-shell/fish-shell#3461; tool-docs fish.md records no reload), so no Fish reload row; matugen one-shot, no row. Waybar: keep existing waybar_restart (pkill+start) instead of SIGUSR2 — SIGUSR2 keeps the config path the process started with (waybar.md:50-57, lib/install.sh refresh_waybar restarts on legacy path) while the restart always relaunches on the managed -c/-s paths; task also says move the row and keep its notify. matugen config.toml: own 'Matugen' section (no app consumes it; theme scripts invoke matugen), edit only. Icons verified against installed JetBrainsMono Nerd Font cmap: f359 linux-hyprland, f002 search (Rofi), f489 oct-terminal (Kitty), f0f3 bell (Dunst, repo waybar), f15b file rows (old config_files_page), f021 refresh rows (repo Update/Restart), f1fc paintbrush (Matugen), U+EE41 fa-fish (Fish). GOTCHA: menu's waybar glyph U+F889 exists in NO installed font (scanned /usr/share + ~/.local/share) — likely tofu, pre-existing; reused for the Waybar row for menu consistency. Task-body line numbers are stale: config_files_page now :2430, configuration_page :2622, menu_page :863; tests menu assertion at control-center.sh:1577 (not :1483). config_files_page referenced only at :2430/:2699; Menu reload rows only at :872-894. hyprlock has SIGUSR1 reload (hyprlock.md) / hypridle none in 0.1.8 — out of scope, possible follow-up.
  Implemented: app_config_page() replaces config_files_page (Hyprland/Waybar/Rofi/Kitty/Dunst/Fish/Matugen sections; file rows open via open_config; reload rows: hyprctl reload, waybar_restart, pkill -SIGUSR1 kitty, dunstctl reload); menu_page lost both reload rows; Configuration page lists 7 app rows (icons f359/f889/f002/f489/f0f3/EE41/f1fc) replacing 'Config files'. Tests: red-first confirmed (22 FAIL before impl), now green — ./tests/run.sh control-center: 156 passed 0 failed (14 new behavior tests + 7 rofi-path sections + 1 row-markup property check); make lint ok; make check all targets passed (sandbox WARNs only). Visual check: ui-shot.sh cannot capture rofi (documented gamescope layer-shell gap, docs/agents/tool-docs/gamescope.md:84-96) — property-level fallback: control-center-rofi.sh asserts rows carry file names, reload row and icon markup. Mutation check: pending (Check subagent).
  Mutation check (Check subagent): mutated app_config_page kitty dispatch SIGUSR1->SIGUSR2 -> RED 'FAIL kitty reload: calls=-SIGUSR2 kitty notes=Kitty reloaded' (126 passed 1 failed, only the target check); restored from cp backup, cmp silent -> GREEN 127 passed 0 failed (standalone control-center.sh). Diff after restore = task diff only (105+/50-).
  code-review (two axes): Standards — 1 hard finding FIXED (shipped comment cited docs/agents/tool-docs/waybar.md; agent-only docs rot as citations, rule kept inline); 4 judgement calls accepted: 7-app list recurs in 3 case/spec sites (repo style is explicit case dispatch — config_check_cmd, features_page alike), reload_label tokens are control strings but tests pin both sides (row-content + dispatch), test stub-block duplication matches the file's 53 inline stubs, rofi-loop shape duplication is the suite's inline convention. Spec — scope clean, implementation verified against matugen post_hooks and moved menu code; 1 partial: the spec's 'update the page-function list at control-center-rofi.sh:98' is covered by a dedicated app-section loop instead (app_config_page takes an app argument, cannot enter the unargued page loop) — equivalent coverage, literal list untouched. Final: make lint ok, ./tests/run.sh control-center 156 passed 0 failed.
