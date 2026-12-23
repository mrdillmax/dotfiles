# External dotfiles: analyze 43PR dotfiles

Analyze 43PR/dotfiles (https://github.com/43PR/dotfiles) as part of the
external-dotfiles chain (080 -> this -> 099). Research only; no repo
changes. "Hyprland + Quickshell Setup for Arch-based distributions" (2.1k,
MIT, active) — same distro family as this repo.

- [ ] Shallow-clone into /tmp/opencode; read the README, the install scripts
      and the config layout first; treat every repo script as read-only input
      and run nothing (safe-borrowing checklist:
      personal/rice-research-insights.md sections C-D)
- [ ] Map the stack: compositor config language and pinned version, bar,
      launcher, notifications, theming pipeline, installer/update/removal
      approach, package management
- [ ] Extract ideas worth integrating into this repo (Arch + stow +
      Hyprland Lua + matugen + waybar/rofi/dunst + control-center):
      control-center/menu features, keybinds, installer behavior, package
      replacements, tool swaps, theming, scripts — small changes count; per
      idea: what it does + rough scope
- [ ] Check each idea against the current repo (grep modules/, lib/,
      packages/catalog.tsv): already have / worth adopting / not a fit
      (with reason)
- [ ] Like 088/089: extract patterns, not a migration — task 102 governs any
      Quickshell adoption
- [ ] Write the findings to personal/external-dotfiles/43pr-dotfiles.md;
      record dead ends and too-large material there too

---
date: 2026-12-20
commit: `none`
files: `none`
check: personal/external-dotfiles/43pr-dotfiles.md exists on disk with sections: Snapshot, Stack map, Ideas for this repo (Worth adopting / Already have / Not a fit), Corroborations and notes for 099, Dead ends and too-large material
notes: depends on 080 (inventory personal/external-dotfiles-inventory.md);
  chain 080 -> 086-098 -> 099; findings feed 099; read
  personal/rice-research-insights.md section E first so confirmed items are
  not re-proposed.
  prereqs read: inventory 097 row, rice-research-insights C/D/E (E confirmed-present list honored), 099+102 task files (Quickshell adoption governed by 102); clone /tmp/opencode/43pr-dotfiles head 4cc1fac 2026-12-19 26M; top level: install.sh update.sh update2.sh rollback.sh packages.txt README LICENSE assets docs .config/{43pr,btop,cava,fastfetch,gtk-3.0,gtk-4.0,hypr,kitty,matugen,neofetch,nwg-look,quickshell,spicetify,xed}; README: Quickshell bar+settings+menus, symlink-based install (no stow), presets Monochrome/Nord/Tokyo Night, wallpaper picker w/ live wallpapers + wallpaper-based colors, keybinds editable in Settings UI, OCR/text-extractor, notes&reminders, opacity toggle, side panel; digest1 (stack) launching
  digest1 (stack) done: pure-Lua hypr config (5 files, no .conf), Hyprland 0.57 badge pin; GUI->config overlay pattern: Quickshell Settings writes ~/.config/quickshell/state/{prefs,cursor,devices,look,binds,custom_binds,display,opacity}.lua which hyprland.lua dofile()s (pcall-guarded, keysym normalizer); Quickshell = full service layer: bar x4 edges, AppLauncher (rofi replacement), SidePanel w/ D-Bus NotificationServer (dunst gone, history json + DND), 7 OSDs (swayosd gone), ext-session-lock PAM 'login' lock (hyprlock gone), PowerMenu, ColorPicker, Todo, CursorTrail, DisplayGuard, Lyrics, Visualizer; 20 IpcHandler targets; wallpaper picker = 2nd qs instance (3D carousel, 30 sliders) driving awww+mpvpaper hybrid w/ ffmpeg frame extraction; cava-reactive wallpaper; no hyprpm plugins, no scratchpad, no gestures config; theming: matugen reduced to ONE semantic.json template (~70 keys) -> 43pr/bin/theme.py (718 lines) renders targets.toml map (kitty/gtk3/gtk4/quickshell/btop/cava/hypr colors.lua) + 27 preset palettes + dark/light gsettings sync + Papirus folder recolor w/ alternating icon-theme names to force GTK reload; spicetify text theme w/ hardcoded /home/rp34 paths leak; dead: neofetch dir (redundant w/ fastfetch), gitignore leftovers hyprlock-colors/rofi colors.rasi, install.sh GENERATED_FILES stale Theme.qml path, __pycache__ committed; two updaters w/ opposite policies + rollback.sh; digest2 (installer) launching
  digest2 (installer) done: install.sh plain-CLI unattended (one sudo + 30s keepalive; --gpu/--no-aur/--no-reboot; NO --dry-run — only updaters have it), preflight Arch-like ID check, AUR bootstrap paru->yay->yay-bin makepkg (fail=skip AUR), GPU detect via sysfs PCI IDs + lspci fallback, nvidia-open vs -dkms by kernel count, backup=mv to ~/.config-backups/<ts>/, symlink walk+verify per link, GENERATED_FILES copied-once-not-linked, package:unit arrays enabled-if-installed, masks dunst/mako/swaync units, pacman -T post-verify never fatal, trap cleanup + boxed summary + log + 15s reboot countdown; rollback.sh sourced lib: snapshot = git ref refs/43pr/snapshots/<id> + worktree tar + home-files tar (non-symlink ~/.config matching repo + RB_EXTRA_PATHS) + links.list + packages.explicit, prune keep 10, rollback itself snapshot pre-rollback (undoable), packages never auto-removed (comm -13 report + suggest pacman -Rns); update.sh keep-local (real files never replaced, --force-link escape; pull: stash+rebase -X theirs, your version wins) vs update2.sh repo-as-truth (replace+backup, --reset-user; pull: ff-only else reset --hard @{u}, upstream wins); both exec re-run after --pull guarded by DOTFILES_SNAPSHOT_DIR; audit: rm -rf bounded (mktemp+prune), no curl|sh, no /home hardcode in scripts (but spicetify ini leaks /home/rp34), anti-patterns: sudo rm db.lck, unconditional pacman -Syu, pkill daemons w/o confirm, self-exec after pull, append to symlinked conf; GENERATED_FILES list copy-pasted 3x w/ drift (Theme.qml stale path); packages.txt flat, repo-vs-AUR resolved at runtime via pacman -Sg/-Si probe (catalog.tsv aur-column is better); borrowable: snapshot/rollback lib, post-sync link verify, guarded stale-link tidy, pacman -T check+verify, report-only pkg rollback, USER_OWNED seed-once, trap+summary+log; NOT transferable: unattended single-sudo install, -Syu in installer, db.lck rm, git surgery in updater, GPU gen, qs masking, flat list
  done 2026-12-20: findings in personal/external-dotfiles/43pr-dotfiles.md; 9 worth-adopting candidates (snapshot/rollback lib adapted to stow+control-center Pull repo, post-sync link verify pass, pacman -T verify+report in lib/packages.sh, OCR tesseract bind, opacity toggle corroboration, kb-layout+mic-mute binds 2 lines, installer trap+summary+log polish, named preset palettes w/ matugen-no-hex-seed caveat, gpu-screen-recorder backend alt); 14 already-have items; 10 not-a-fit groups (Quickshell components -> 102, dofile state overlay -> 102 pattern, video wallpapers, cava, spotify CDP security, USER_OWNED, runtime AUR resolution, unattended-install anti-patterns, neofetch); corroborations for E#4 swaync checklist / gowall icon-reload trick / opacity toggle; make lint ok; empty diff (personal/ git-ignored) so code-review agents skipped per AGENTS.md — claims verified against sources this session (43PR head 4cc1fac 2026-12-19; spot-checked dofile overlay, NotificationServer, PAM login, semantic.json, 27 themes, targets.toml, GENERATED_FILES, updater policies, -Syu, rollback snapshot, awww+mpvpaper hybrid; repo greps: no tesseract/pacman -T/link-verify, hyprpicker+cliphist+powermenu+dark-light+zoom+spicetify+special-ws already present); feeds 099
