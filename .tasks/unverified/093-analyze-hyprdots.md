# External dotfiles: analyze hyprdots

Analyze prasanthrangan/hyprdots (https://github.com/prasanthrangan/hyprdots)
as part of the external-dotfiles chain (080 -> this -> 099). Research only;
no repo changes. "Aesthetic, dynamic and minimal dots for Arch hyprland"
(8.5k) — stalled since 2025-03, so analyze for ideas, not code to copy.

- [x] Shallow-clone into /tmp/opencode; read the README, the install scripts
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
- [x] Its dynamic wallpaper-driven theming predates this repo's matugen
      pipeline (theme-menu.sh): compare the two approaches and note what the
      stalled repo still does better
- [x] Write the findings to personal/external-dotfiles/hyprdots.md; record
      dead ends and too-large material there too

---
date: 2026-12-20
commit: `none`
files: `none`
check: No live check needed — research-only task, no repo files changed (commit: none). On disk: personal/external-dotfiles/hyprdots.md exists with the hyprdots snapshot, stack map, idea verdicts, theming comparison, corroborations and dead ends. Spot-check a few path:line citations (old-repo citations need a re-clone of /tmp/opencode/hyprdots — the clone is ephemeral); the four new 099 candidates are window-pin toggle, portal reset helper, wallpaper cycle binds, rofi geometry sync.
notes: depends on 080 (inventory personal/external-dotfiles-inventory.md);
  chain 080 -> 086-098 -> 099; findings feed 099; read
  personal/rice-research-insights.md section E first so confirmed items are
  not re-proposed.
  Cloned shallow to /tmp/opencode/hyprdots @ 3c8b0df (2025-03-23, deprecation notice -> Hyde-project/hyde). Stack map (subagent report): hyprlang .conf split (hyprland/keybindings/monitors/windowrules/userprefs/themes/animations), NO Hyprland version pin/check. Waybar config GENERATED: config.ctl table of 24 layouts (flag|height|position|sides) + wbarconfgen.sh assembles config.jsonc from modules/*.jsonc fragments; 30+ custom modules (power/theme/wallchange/cliphist/updates/keybindhint/spotify/cava). Rofi: one rofilaunch.sh (drun/window/filebrowser) with -theme-str border radius derived from hypr_border; icon-grid pickers rofiselect/themeselect. dunst only (no swaync); swaylock + wlogout (no hyprlock); no quickshell. Configs delivered by restore_cfg.sh COPY (not stow) via pipe-manifest restore_cfg.lst (overwrite|backup|path|files|dep-pkg), backups to ~/.config/cfg_backups/<ts>. Theming = custom 'wallbash': ImageMagick kmeans 4 dominant colors, auto dark/light from image brightness, 9-step HSB ramps, profiles default/vibrant/pastel/mono/custom; .dcol shell vars cached per-image sha1; templates in Wall-Dcol/ with line1 = target-path|reload-command, sed-substituted, applied via GNU parallel with Hyprland autoreload suppressed; dark/light inversion via reversed accent indices; per-theme theme.dcol overrides; named themes from external repo Hyde-Project/hyde-themes branches, hypr.theme metadata (GTK/ICON/CURSOR/FONT). Installer: flag dispatcher install_pre/pkg/restore/themepatcher/pst; builds yay/paru from source; GRUB/systemd-boot/SDDM/NVIDIA /etc edits with .t2.bkp backups; idempotent-ish (pkg_installed checks); prompts with 60-120s timers; NO dry-run; uninstall needs magic phrase 'DONT HYDE'. Pkg lists: custom_hypr.lst (~50) + custom_apps.lst, 'pkg # comment' gating; .nvidia legacy dkms = dead. Borrow candidates: keybindhint.sh (Super+/ overlay), gamemode.sh (CSS animation comment-out toggle), windowpin.sh, batterynotify.sh, resetxdgportal.sh, global_fn.sh (pkg_installed/prompt_timer), hyde.conf single knobs file + skip_wallbash exclusions, rofi radius-from-hypr_border, wallbash ideas (4-primary ramps, dark/light inversion, image-hash cache, per-theme override file). Dead ends: arcs tarballs, VSCode configs, GRUB/SDDM/NVIDIA plumbing, swaylock/wlogout, wallbash kmeans itself (matugen M3 better).
  Deliverable written: personal/external-dotfiles/hyprdots.md (git-ignored). Key context: task 091 (personal/external-dotfiles/hyde.md) already analyzed the ACTIVE successor HyDE-Project/HyDE; this repo is its deprecated 2025-03 ancestor (head 3c8b0df), so hyprdots.md cross-references 091 and records only snapshot-unique facts. Four NEW unclaimed 099 candidates (not in hyde.md/079): (1) window-pin toggle bind — old windowpin.sh + keybindings.conf:26, repo tool-docs hyprland.md:115,263 pin API (floating-only caveat; SUPER+SHIFT+F is repo fullscreen); (2) portal reset helper — old resetxdgportal.sh, repo doctor.sh:515-529 validates portals.conf only; (3) wallpaper prev/next cycle binds — old keybindings.conf:74-75, repo has theme-menu + control-center picker only; (4) rofi geometry sync to Hyprland rounding — old rofilaunch.sh:30-45, repo launcher.rasi:35-36 hardcodes 14px. Bigger idea recorded: named theme packs via hypr.theme metadata (themepatcher.sh:136-167) — large, not a small task. Verification notes: the cross-check subagent initially MISSED the repo's existing hyprpicker bind (SUPER+P, binds.lua:50 + hyprland.lua:50 ctx.picker) — corrected by direct read; old wallbash has NO WCAG/contrast math (grep) — the awk contrast loop is a successor addition (091 idea 2); matugen --mode smart already auto-resolves dark/light from the image (tool-docs matugen.md:113), so hyprdots brightness auto-detect is covered. Old repo also ships a scratchpad bind (keybindings.conf:154-156, mainMod+S) — third corroboration of 079 E#2. Empty diff (personal/ is git-ignored) -> review agents skipped per AGENTS.md; findings verified against sources this session (old-repo files read directly, repo citations checked). make lint ok; no tests run (no code change).
