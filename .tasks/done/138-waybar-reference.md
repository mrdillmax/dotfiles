# Tool docs: waybar reference

Create `docs/agents/tool-docs/waybar.md` per the conventions in
`docs/agents/tool-docs/INDEX.md`: stamps `[version | date | source]`,
keyword-rich headings, add the INDEX.md row.

Bar: maximal verified info — man, `--help`, wiki, upstream docs,
installed version — so agents rarely search externally. Wiki vs
installed version disagreements: installed wins, note the fact.

- [x] Verify version (`pacman -Q waybar`, was 0.16.0-3 on 2026-12-13);
      collect sources: `man waybar(1)`, local man pages
      `waybar-hyprland-language(5)`, `waybar-hyprland-window(5)`,
      `waybar-hyprland-workspaces(5)`, `waybar-hyprland-submap(5)`,
      `waybar --help`, upstream wiki/docs.
- [x] Write waybar.md: config.jsonc keys, style.css, custom/exec
      modules, Hyprland window integration, signals/reload, IPC if any.
- [x] Cover repo usage: `modules/waybar/` (config.jsonc, style.css,
      waybar-*.sh helpers), `modules/hypr-float/.../float.jsonc`.
- [x] Update INDEX.md.

---
date: 2026-12-18
commit: `none`
files: `docs/agents/tool-docs/waybar.md docs/agents/tool-docs/INDEX.md`
check: 1. docs/agents/tool-docs/waybar.md exists and INDEX.md gained 4 waybar rows; 2. spot-check stamps against the installed man pages: man waybar(5) (SIGUSR2 default reload, no IPC server), man waybar-custom(5) (signal: N = SIGRTMIN+N), man waybar-styles(5) (cursor strings since 0.16.0); 3. grep -n windowcount docs/agents/tool-docs/waybar.md shows the master-only note.
done: User verified 2026-12-18: waybar.md read, stamps spot-checked against installed man pages (waybar(5), waybar-custom(5), waybar-styles(5)), INDEX.md rows checked — all ok. Docs-only, git-ignored, nothing installed.
notes: Depends on: 085 (docs/agents/tool-docs layout, INDEX.md stamp format). Created 2026-12-13 from 085 split.
  Sources collected 2026-12-17: pacman -Q waybar = 0.16.0-3 (waybar --version prints 'Waybar v0.16.0'); man waybar(5), waybar-custom(5), waybar-states(5), waybar-styles(5), waybar-hyprland-{language,window,workspaces,submap}(5) dated 2026-11-24; waybar --help (CLI: -c -s -l -b -v -?). Wiki Module:-Hyprland is auto-generated from master-branch man sources, so local man pages are the authoritative source; wiki/master adds hyprland/windowcount which the installed 0.16.0-3 does NOT ship (no man page, not in SUPPORTED MODULES list). waybar-styles(5): cursor option takes cursor-shape-v1 name strings since 0.16.0, numeric Gdk::CursorType deprecated. No waybar IPC server: control is via signals (SIGUSR1 toggle, SIGUSR2 reload, SIGINT quit; on-sigusr1/on-sigusr2 configurable; custom-module signal: N = SIGRTMIN+N, pkill -RTMIN+N waybar) plus the sway-only 'ipc' subscription option; Hyprland modules track the compositor over Hyprland's event socket. Repo usage mapped: modules/waybar/.config/waybar/{config.jsonc,style.css} (style.css @imports matugen-generated colors.css), float profile modules/hypr-float/.config/waybar/float.jsonc (second instance via hypr-float.sh with -c/-s), helpers waybar-{battery,network,brightness,units,update}.sh (event-driven custom exec scripts), lib/theme.sh + lib/install.sh refresh_waybar reload via pkill -SIGUSR2. All repo config keys verified present in installed man pages (mpris status-icons/title-len/dynamic-len/enable-tooltip-len-limits, pulseaudio format-source*, tray icon-size/spacing, privacy icon-size/icon-spacing, temperature hwmon-path-abs/input-filename/critical-threshold/format-critical, workspaces workspace-taskbar.*).
  Done 2026-12-17. Docs-only change in git-ignored docs/agents/, so empty diff: skipped code-review agents per AGENTS step 6; facts verified against sources while writing — every repo config key checked present in the installed 0.16.0-3 man pages, CLI from waybar --help, wiki (auto-generated from master) used only for the hyprland/windowcount disagreement note (installed wins). make lint ok; ./tests/run.sh green: 75 files, 1154 passed, 0 failed (baseline 2026-12-17). Pre-existing unrelated modification modules/apps/.config/dolphinrc left untouched; nothing committed.
