# Tool docs: app configs reference (apps and theming stack)

Create reference files per the conventions in
`docs/agents/tool-docs/INDEX.md`: stamps `[version | date | source]`,
keyword-rich headings, add INDEX.md rows.

Bar: maximal verified info — man, `--help`, upstream docs, installed
version. Installed version wins on disagreement; note it.

- [x] Verify versions (`pacman -Q btop micro dolphin fastfetch mpv
      vesktop-bin firefox profile-sync-daemon gtk3 fontconfig
      qt5ct-kde qt6ct-kde xdg-desktop-portal xdg-desktop-portal-gtk
      xdg-desktop-portal-hyprland`; spicetify-cli and xsettingsd were
      not installed on 2026-12-13).
- [x] App configs: `btop.md` (btop.conf), `micro.md` (settings.json,
      bindings.json), `dolphin.md` (dolphinrc), `fastfetch.md`
      (config.jsonc), `mpv.md` (mpv.conf), `firefox.md` (user.js prefs,
      chrome/userContent CSS), `vesktop.md` (settings.json),
      `spicetify.md` (config-xpui.ini, themes), `psd.md`
      (profile-sync-daemon psd.conf).
- [x] Theming stack: `gtk-theming.md` (gtk-3.0/gtk-4.0 settings.ini +
      gtk.css, .gtkrc-2.0, fontconfig fonts.conf, xsettingsd,
      qt5ct/qt6ct, kdeglobals, xdg-desktop-portal portals.conf,
      Xresources cursor) — one file covering the stack, cross-linked.
- [x] Each file covers repo config path (`modules/apps/`,
      `modules/theming/`, `modules/cursor/`, `modules/ram-cache/`) and
      the matugen template that colors it.
- [x] Update INDEX.md.

---
date: 2026-12-17
commit: `none`
files: `docs/agents/tool-docs/btop.md docs/agents/tool-docs/micro.md docs/agents/tool-docs/dolphin.md docs/agents/tool-docs/fastfetch.md docs/agents/tool-docs/mpv.md docs/agents/tool-docs/firefox.md docs/agents/tool-docs/vesktop.md docs/agents/tool-docs/spicetify.md docs/agents/tool-docs/psd.md docs/agents/tool-docs/gtk-theming.md docs/agents/tool-docs/INDEX.md docs/agents/tool-docs/INVENTORY.md`
check: 1. Файли docs/agents/tool-docs/{btop,micro,dolphin,fastfetch,mpv,firefox,vesktop,spicetify,psd,gtk-theming}.md існують, у INDEX.md додано 13 рядків про них; INVENTORY.md: firefox 162.0.1-2, xdg-desktop-portal 1.22.2-1, vesktop attribution виправлено на midnight/system24 templates. 2. Вибіркова перевірка штамів: mpv.md — 5 кольорових опцій проти man mpv; gtk-theming.md — порядок settings.ini проти gtksettings.c (tag 3.24.52); spicetify.md — секції ini проти spicetify src/utils/config.go; btop.md — SIGUSR2 reload проти aristocratos/btop src/btop.cpp. 3. Після ./install.sh: btop стартує з matugen-темою, micro відкривається з matugen colorscheme, вікна GTK3/4 мають заокруглені кути з accent-border, курсор як в hosts/<host>/cursor.conf.
notes: Depends on: 085 (layout + stamp format). Created 2026-12-13 from 085 split.
  Started 2026-12-17 in autonomous mode. pacman -Q 2026-12-17: btop 1.4.8-1, micro 2.0.15-3, dolphin 26.12.0-1, fastfetch 2.72.0-1, mpv 1:0.42.0-3, vesktop-bin 1.7.2-2, firefox 162.0.1-2 (INVENTORY baseline was 162.0-1), profile-sync-daemon 1:8.0-1, gtk3 1:3.24.52-2, fontconfig 2:2.18.4-1, qt5ct-kde 1.8-15, qt6ct-kde 0.11-8, xdg-desktop-portal 1.22.2-1 (baseline 1.22.1-2), xdg-desktop-portal-gtk 1.15.3-2, xdg-desktop-portal-hyprland 1.5.0-3; spicetify-cli and xsettingsd still not installed. Plan: 10 doc files (btop, micro, dolphin, fastfetch, mpv, firefox, vesktop, spicetify, psd, gtk-theming) + INDEX rows + INVENTORY re-verification note; docs-only (docs/agents git-ignored) -> no commit, skip review agents per AGENTS.md.
  Docs written: btop.md, micro.md, dolphin.md, fastfetch.md, mpv.md, firefox.md, vesktop.md, spicetify.md, psd.md, gtk-theming.md + 13 INDEX.md rows + INVENTORY.md fixes (firefox 162.0.1-2, xdg-desktop-portal 1.22.2-1, vesktop colors re-attributed to midnight/system24 templates, re-verification note in header, doc refs added). Key sources verified 2026-12-17: gtksettings.c@3.24.52 (settings.ini search order, Wayland portal comment), gtkrc.c@2.24.33 (GTK2 rc order, include token, locale suffix), xdg-desktop-portal-gtk settings.c@1.15.3 (settings portal serves org.gnome.desktop.interface), xsettingsd README (format, search order, SIGHUP, libadwaita/Wayland gotchas; not installed, nothing starts it), micro binary loader regex color-link, strings over dolphin/libdolphinprivate/libKF6KIOFileWidgets (MenuBar, ShowFullPath, FileContents, warnAboutRisksBeforeActingAsAdmin, PreviewSettings, Version), spicetify src/utils/config.go + src/cmd/backup.go + -n flag (docs' check_spicetify_upgrade outdated), btop SIGUSR2 reload + upstream #760/omarchy #8711, man mpv(1) 0.42 (include=~~/, five OSD/sub color options), man portals.conf(5) 1.22.2, man fonts-conf(5) 2.18.4. Extra versions: gtk4 1:4.24.2-1, libadwaita 1:1.10.0-1, adw-gtk-theme 6.5-1, nwg-look 1.2.1-1. micro.micro payload corrected after reading template (single hex or fg,bg pair, not style+hex). make lint ok; targeted tests PASS: theme-templates, configs, qt-theme, firefox, install-spicetify, check-task-files, ramcache. Docs-only change (docs/agents git-ignored): empty diff, no commit, review agents skipped per AGENTS.md.
