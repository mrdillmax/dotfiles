# External dotfiles: analyze hyprland-material-you

Analyze koeqaife/hyprland-material-you
(https://github.com/koeqaife/hyprland-material-you) as part of the
external-dotfiles chain (080 -> this -> 099). Research only; no repo
changes. Material You dynamic theming with auto-generated palettes (1.6k,
active) — the closest analogue to this repo's matugen/theme-menu pipeline.

- [x] Shallow-clone into /tmp/opencode; read the README, the theming scripts
      and the config layout first; treat every repo script as read-only input
      and run nothing (safe-borrowing checklist:
      personal/rice-research-insights.md sections C-D)
- [x] Map the stack: compositor config language and pinned version, bar,
      launcher, notifications, theming pipeline, installer/update/removal
      approach, package management
- [x] Extract ideas worth integrating into this repo (Arch + stow +
      Hyprland Lua + matugen + waybar/rofi/dunst + control-center):
      control-center/menu features, keybinds, installer behavior, package
      replacements, tool swaps, theming, scripts — small changes count; per
      idea: what it does + rough scope
- [x] Check each idea against the current repo (grep modules/, lib/,
      packages/catalog.tsv): already have / worth adopting / not a fit
      (with reason)
- [x] Compare its palette generation and contrast handling against the matugen
      .in templates and theme-menu.sh; rice-research-insights section A has
      the 4.5:1 contrast-check idea this repo could borrow
- [x] Write the findings to
      personal/external-dotfiles/hyprland-material-you.md; record dead ends
      and too-large material there too

---
date: 2026-12-20
commit: `none`
files: `none`
check: No live check needed — research-only task, no repo files changed (commit: none). On disk: personal/external-dotfiles/hyprland-material-you.md exists with the HyprYou snapshot, stack map, idea verdicts, theming-pipeline comparison, corroborations and dead ends. Spot-check a few path:line citations (external citations need a re-clone of /tmp/opencode/hyprland-material-you — the clone is ephemeral). New 099 candidates: live Hyprland color reload on theme apply (small), lock-time notification privacy via dunstctl (small), control-center effects/decorations section (medium); bigger directions: per-role color override, crash supervision.
notes: depends on 080 (inventory personal/external-dotfiles-inventory.md);
  chain 080 -> 086-098 -> 099; findings feed 099; read
  personal/rice-research-insights.md section E first so confirmed items are
  not re-proposed.
  Cloned to /tmp/opencode/hyprland-material-you, head 651c69f 2026-11-16 (shallow, GPL-3.0, 1.6k stars per 080). Scale: ~25k lines Python (hypryou/ shell: bar, settings pages, notifications, services) + 4k SCSS + 494 lines Hyprland Lua (hypryou-assets/hyprland/*.lua) + greetd greeter package + PKGBUILD/flake packaging. Key facts: palette generator is python-materialyoucolor (Google M3 lib, AUR dep), NOT matugen; shell UI is GTK4-layer-shell (Astal-inspired), Hyprland min 0.53.0 (depends.txt); dart-sass compiles SCSS; Cython utils. Plan: digest subagent 1 = theming pipeline (utils/colors/*, templates, wallpaper flow, contrast), then subagent 2 = stack/config/installer; main verifies citations, greps repo, writes personal/external-dotfiles/hyprland-material-you.md.
  Theming digest verified by main: seed = Cython downsample -> QuantizeCelebi(1024) -> Score.score()[0] (generation.py:69-80,131-136); user hex overrides seed; both dark+light DynamicSchemes built always (spec_version 2021) but roles resolved via MaterialDynamicColors(spec=2025) — unvalidated mismatch (schemes.py:19 vs generation.py:151); 9 variants incl. tonal_spot default (schemes.py:9-19); per-role override file ~/.config/hypryou/colors.json (generation.py:138-144); contrast_level param pinned 0, no UI, NO WCAG/luminance check anywhere (own grep confirmed; only blur-contrast hits) — E#7 contrast idea still unclaimed by this repo too; template engine = regex tags <role>/<role.transform>/<var>/<post>/<settings> (templates.py:162-217), light/darken/mix transforms; output ~/.cache/hypryou/colors + colors.css/scss auto-emit; dart-sass compiles shell UI scss (styles.py); Hyprland intake = 3 colors (active/inactive border, background) via dofileOrCreate of cache lua at startup (main.lua:24) + hyprctl reload after generation (generation.py:286-293); no per-app reload hooks (terminals self-watch); wallpaper-extract cache keyed md5(path) only (goes stale on in-place edit); terminal configs symlinked to cache, toggles restore .hypryou-bak (state.py:294-331).
  Stack digest verified by main (PKGBUILD:30 hyprland>=0.56.2 vs stale depends.txt 0.53.0; hypryou.install post_upgrade wipes user style.css + live-reloads running Hyprland instances; 9 binds only in keybindings.lua incl. XDG_UTILS_TERMINAL fallback chain; hyprland_generated.lua write-if-changed + 100ms debounce + pcall-wrapped custom binds + configerrors self-heal at +2.5s; hypryou-start.c watchdog: log tee + <=5 retries/300s backoff + SIGRELOAD exit + GTK crash dialog; hypryouctl socket CLI keyed by HYPRLAND_INSTANCE_SIGNATURE, 20 subcommands; lock = gtk4-session-lock per-monitor with MPRIS embed + notification privacy 0-3; notifications = own org.freedesktop.Notifications D-Bus daemon; settings = 14 pages over ~/.config/hypryou/settings.json dotted keys). Repo-side verdicts verified: colors.lua require'd only at session start (hyprland.lua:34-42) and matugen post_hooks (config.toml.in:28-94) never touch Hyprland -> idea 1 live reload (control-center already hyprctl reloads for binds: dotfiles-control-center:387,996); no dunst in lock path, dunstctl set-paused verified in tool-docs dunst.md:505,549 -> idea 2; decorations static in look-and-feel.lua:37-50, no control-center effects page (style_page = wallpaper/mode/scheme/accent/fonts only) -> idea 3 medium; swappy already in catalog+module.conf (satty redundant); grim/grimblast/slurp present; style/accent pages exist. Deliverable: personal/external-dotfiles/hyprland-material-you.md (git-ignored). Key context for 099: HyprYou = Python+GTK4 single-process DE session (pacman product, wayland-session, greetd companion) — strategic contrast to repo's piecemeal stack, not a source of wholesale ideas. Theming verdict: materialyoucolor glue has spec mismatch (DynamicScheme 2021 vs MaterialDynamicColors 2025), hardcoded Catppuccin ANSI in terminal variants, stale md5(path) extract cache; repo's matugen pipeline strictly better on generator maintenance + smart mode + full terminal palettes + stateless on-demand. Contrast: HyprYou has NO contrast check (contrast_level pinned 0, no UI; own grep clean) — E#7 4.5:1 check still unclaimed by any generator (3rd data point after 091/093). No scratchpad bind in HyprYou (E#2 gap stands). Per-role override colors.json = 2nd independent repo pointing at the per-theme override gap (with 093 idea 5). Crash supervision (systemd user units Restart=, uwsm interaction unverified) recorded as medium-large direction. Empty diff (personal/ git-ignored) -> review agents skipped per AGENTS.md; all load-bearing citations re-read by main this session.
