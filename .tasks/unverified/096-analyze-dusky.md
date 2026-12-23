# External dotfiles: analyze Dusky

Analyze dusklinux/dusky (https://github.com/dusklinux/dusky) as part of the
external-dotfiles chain (080 -> this -> 099). Research only; no repo
changes. Extreme resource-minimalism Arch setup (2.5k, MIT, active): "the
most performant while using the least amount of ram", 7,000+ commits,
offline ISO, 1,050+ wallpapers.

- [x] Shallow-clone into /tmp/opencode; read the README (its "why things were
      stripped" sections), the install scripts and the config layout first;
      treat every repo script as read-only input and run nothing
      (safe-borrowing checklist: personal/rice-research-insights.md sections
      C-D)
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
- [x] Its daemon-minimalism choices are a catalog-audit input for
      packages/catalog.tsv: note which of its "we do not run this" decisions
      would apply here
- [x] Write the findings to personal/external-dotfiles/dusky.md; record dead
      ends and too-large material there too

---
date: 2026-12-20
commit: `none`
files: `none`
check: personal/external-dotfiles/dusky.md exists on disk with sections: Snapshot, Stack map, Ideas for this repo (Worth adopting / Already have / Not a fit), Catalog audit input, Corroborations and notes for 099, Dead ends and too-large material
notes: depends on 080 (inventory personal/external-dotfiles-inventory.md);
  chain 080 -> 086-098 -> 099; findings feed 099; read
  personal/rice-research-insights.md section E first so confirmed items are
  not re-proposed.
  prereqs read: external-dotfiles-inventory.md (096 row), rice-research-insights.md sections C/D/E; E confirmed-present list must not be re-proposed; shallow-clone start
  digest1 (stack) done: Hyprland Lua (require source/*.lua, no uwsm, native session), XDG autostart all Hidden=true, idle=Hyprland+3 exec_cmds; mako shipped, dunst/wofi/power-profiles-daemon/firewalld/hyprpolkitagent removed by arch_setup_scripts/scripts/010_package_removal.sh; 20 waybar variants swapped via atomic ~/.config/waybar symlink; 53 glsl shaders via rofi shader_menu + hyprctl batch; 11 hyprlock themes via source-line rewrite; 12 animation presets via source/animations/active symlink; matugen 57 templates + post_hook gtk/qt publishers, generated/ gitignored w/ generated_fresh reference; Dusky Sites = Firefox ext + per-site CSS w/ matugen palette; ~20 opt-in systemd units (not auto-enabled); zram stack + TLP; no quickshell (RAM). Contradictions: 'EVERYTHING in Rust' overstated (18 crates vs ~784 py/sh); README uwsm/keybind.conf mentions stale
  repo-baseline for cross-check: control-center = rofi menu (waybar show/hide, lock, autostart, lid, feature toggles: notifications/idle/nightlight/gamemode/float/osd/emoji/recorder/greeter/lid/battery-alert/psd/udiskie/ws-variant, monitors, wifi/bt, focus-follows-mouse, dotfiles update+AUR, mirrors, spicetify); theme-menu.sh = wallpaper x mode x scheme-type x source-index; catalog: dunst main (mako/swaync alt), zram-generator default, power-profiles-daemon default laptop, ufw default, uwsm default, hyprpolkitagent default, swayosd osd, no wlogout/hyprshade/cava rows; lib/uninstall.sh exists
  digest2 (installer/scripts) done: orchestrator.py Textual TUI + TOML [sequence] profiles (U/S|script, ignore-fail/once/always), SQLite state keyed by script checksum (idempotent resume), ~120 subscripts; 060 installer TUI w/ pacman -Rdd + temp sudoers NOPASSWD (anti-pattern); update: bare-repo sync w/ backup taxonomy (manual_merge_*/user_mods_*, never auto-delete), update_checker private ref + waybar counter, sysup agent phases; NO uninstaller (bare repo, showUntrackedFiles=no); catalog: mako/foot/zsh+starship/yazi/greetd+tuigreet/luciole/systemd-boot; AUR only 8 pkgs (wlogout, hyprshade, bibata...); -march=native everywhere; keylogger = opt-in WPM stats (misleading name); kernel compiler = modprobed-db pruning + profiles; dusky_tui = schema+engine+frontend w/ --check
  done 2026-12-20: findings in personal/external-dotfiles/dusky.md (9 worth-adopting candidates: audio sink/source switch, keybind conflict detection, hyprlock theme picker, firefox userContent.css theming, shader menu/hyprshade row, waybar hide on fullscreen+special, animation presets, hl.gesture verification, ccache row); catalog audit: no row needs to move — every dusky removal is already repo choice or deliberate divergence (dunst/PPD/uwsm/polkit); only new pattern = transient-units-over-daemons docs note; dusklinux/images has NO license (API) — inventory only; make lint ok; empty diff (personal/ git-ignored) so code-review agents skipped per AGENTS.md — claims verified against sources this session (dusky head 48bf1fc 2026-12-18; repo greps 2026-12-20); feeds 099
