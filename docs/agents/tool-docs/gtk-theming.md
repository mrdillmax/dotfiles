# GTK/Qt/KDE theming stack reference (settings.ini, gtk.css, fonts, portals, cursor)

One file covering the whole appearance stack the repo renders: GTK3,
GTK4/libadwaita, GTK2, fontconfig, xsettingsd, qt5ct/qt6ct,
kdeglobals, xdg-desktop-portal and the Xresources cursor. Colors come
from matugen; see `matugen.md` for the template registry and syntax.

Verified 2026-12-17 against the installed stack:

- **gtk3 1:3.24.52-2**, **gtk4 1:4.24.2-1**, **libadwaita 1:1.10.0-1**
  (`pacman -Q`).
- **adw-gtk-theme 6.5-1** (themes `adw-gtk3`, `adw-gtk3-dark` in
  `/usr/share/themes/`), **breeze-gtk 6.8.4-1**, **nwg-look 1.2.1-1**
  (GUI settings editor, in `modules/theming/module.conf` PACKAGES).
- **fontconfig 2:2.18.4-1** (`fonts-conf(5)` man page).
- **qt5ct-kde 1.8-15**, **qt6ct-kde 0.11-8**.
- **xdg-desktop-portal 1.22.2-1** (INVENTORY baseline was 1.22.1-2;
  re-verified 2026-12-17), **xdg-desktop-portal-gtk 1.15.3-2**,
  **xdg-desktop-portal-hyprland 1.5.0-3**.
- **xsettingsd: not installed** (catalog package 1.0.4-2; the repo
  config is dormant until installed and started — nothing in the repo
  starts it).
- gsettings schema `org.gnome.desktop.interface` belongs to
  **gsettings-desktop-schemas 51.0-1** (`pacman -Qo`).

Sources, by trust order when they disagree:

- **man**: `fonts-conf(5)` (fontconfig 2.18.4), `portals.conf(5)`
  (xdg-desktop-portal 1.22.2) — host man pages, read 2026-12-17.
- **upstream source**: GNOME/gtk `gtk/gtksettings.c` @ tag 3.24.52
  (settings.ini search order, XSETTINGS/portal comment), GNOME/gtk
  `gtk/gtkrc.c` @ tag 2.24.33 (GTK2 rc file order, `include`),
  flatpak/xdg-desktop-portal-gtk `src/settings.c` @ tag 1.15.3
  (settings portal reads `org.gnome.desktop.interface`),
  derat/xsettingsd README — all read 2026-12-17.
- **repo**: `modules/theming/` (all configs below),
  `modules/cursor/.Xresources.in`, `modules/matugen/.config/matugen/`,
  `hosts/<host>/appearance.conf`, `lib/cursor.sh`, `lib/install.sh`,
  task 115 notes (`.tasks/done/115-qt5-matugen-palette.md`),
  `tests/qt-theme.sh`, `docs/agents/tool-docs/{uwsm,hyprland,matugen,systemd}.md`.

Stamp format: `[version | date | source]`, see `INDEX.md`.

## Render pipeline: where the values come from

- `install.sh` sources `hosts/<host>/appearance.conf`: `UI_FONT=Inter`,
  `UI_SIZE=11`, `MONO_FONT="JetBrainsMono Nerd Font"`,
  `ICON_THEME=breeze-dark`, `GTK_THEME_DARK=adw-gtk3-dark`,
  `GTK_THEME=adw-gtk3` (`GTK_THEME` picked by `THEME_MODE`),
  `QT_UI_FONT5="$UI_FONT,$UI_SIZE,-1,5,50,0,0,0,0,0"` (Qt5 font
  string) and the `@QT_*FONT6@` counterparts. `[repo
  hosts/appearance.conf + lib/install.sh | 2026-12-17]`
- `render_template` substitutes `@HOME@`, `@UI_FONT@`, `@UI_SIZE@`,
  `@MONO_FONT@`, `@ICON_THEME@`, `@GTK_THEME@`, `@CURSOR_THEME@`,
  `@CURSOR_SIZE@`, `@QT_UI_FONT5@`, `@QT_MONO_FONT5@`,
  `@QT_UI_FONT6@`, `@QT_MONO_FONT6@`, `@TERMINAL_APP@`,
  `@TERMINAL_SERVICE@` (and the firefox/obsidian ones) into every
  `.in` file. `[repo lib/install.sh render_template | 2026-12-17]`

## GTK3: settings.ini

- GTK3 reads `gtk-3.0/settings.ini` from, in order: data-prefix
  `share/gtk-3.0/settings.ini`, sysconfdir, each XDG config dir, then
  `~/.config/gtk-3.0/settings.ini` — later files override earlier
  ones, so the user file wins. `[upstream gtksettings.c @ 3.24.52 |
  2026-12-17]`
- Host default `/usr/share/gtk-3.0/settings.ini` (gtk3 package) ships
  `gtk-theme-name = Adwaita`, `gtk-icon-theme-name = Adwaita`,
  `gtk-font-name = Adwaita Sans 11`. `[host file | 1:3.24.52-2 |
  2026-12-17]`
- Repo `gtk-3.0/settings.ini.in` keys: `gtk-theme-name=@GTK_THEME@`,
  `gtk-icon-theme-name=@ICON_THEME@`, `gtk-font-name=@UI_FONT@
  @UI_SIZE@`, `gtk-cursor-theme-name/size`, `gtk-toolbar-style=GTK_TOOLBAR_ICONS`,
  `gtk-toolbar-icon-size=GTK_ICON_SIZE_LARGE_TOOLBAR`,
  `gtk-button-images=0`, `gtk-menu-images=0`,
  `gtk-enable-event-sounds=1`, `gtk-enable-input-feedback-sounds=0`,
  `gtk-xft-antialias=1`, `gtk-xft-hinting=1`, `gtk-xft-hintstyle=hintslight`,
  `gtk-xft-rgba=rgb`. `[repo settings.ini.in | 2026-12-17]`
- **Wayland gotcha**: on Wayland, GTK settings are obtained via the
  settings portal, not XSETTINGS; the portal backend (xdg-desktop-portal-gtk)
  serves them from `org.gnome.desktop.interface` gsettings. That is why
  the matugen gtk3 post_hook writes gsettings (next section). `[upstream
  gtksettings.c comment + xdg-desktop-portal-gtk settings.c @ 1.15.3 |
  2026-12-17]`

## GTK3: gtk.css and the gsettings post_hook

- `gtk-3.0/gtk.css` (plain file) imports `colors.css` (matugen
  `templates.gtk3` output `~/.config/gtk-3.0/colors.css`) and adds
  window chrome: `window.csd, dialog.csd { border-radius: 12px; border:
  2px solid alpha(@accent_color, 0.28); }`. The file comment notes the
  window node frame is drawn around the content area, so the border
  hugs the window edge instead of the shadow margin. `[repo gtk.css +
  matugen templates/gtk.css | 2026-12-17]`
- matugen `templates.gtk3` post_hook: `gsettings set
  org.gnome.desktop.interface gtk-theme ""; gsettings set ... gtk-theme
  adw-gtk3-{{mode}}; gsettings set ... color-scheme prefer-{{mode}}` —
  clears the theme first so adw-gtk3 actually applies, then pins the
  dark/light variant and the color-scheme preference the settings
  portal reads. `[repo matugen config.toml.in | 2026-12-17]`

## GTK4 / libadwaita: gtk.css import order

- `gtk-4.0/gtk.css.in` imports, in this exact order:
  1. `/usr/share/themes/@GTK_THEME@/gtk-4.0/libadwaita.css`
  2. `/usr/share/themes/@GTK_THEME@/gtk-4.0/libadwaita-tweaks.css`
  3. `colors.css` (matugen `templates.gtk4` output
     `~/.config/gtk-4.0/colors.css`) — **last on purpose**: adw-gtk3's
     two files redefine `@accent_bg_color`, `@accent_fg_color`,
     `@accent_color` and the background tokens; imported earlier, the
     theme would silently override the matugen palette and GTK accents
     would not match waybar/rofi. `[repo gtk.css.in header | 2026-12-17]`
- Shape rules: window/dialog `border-radius: 12px`, headerbar
  `12px 12px 0 0`, buttons/entries `8px`, popovers/cards `10px`,
  checks/radios `4px`, scrollbar slider `4px` min 6px;
  `button.suggested-action` takes `@accent_color`/`@accent_fg_color`.
  `[repo gtk.css.in | 2026-12-17]`
- pavucontrol rice scoped to `.pavucontrol-window` (pavucontrol tags
  its toplevel via `MainWindow::create`): pill tabs, accent-filled
  slider troughs, `@view_bg_color` viewport. `[repo gtk.css.in |
  2026-12-17]`
- `modules/theming/module.conf` SYMLINKS:
  `.config/gtk-4.0/gtk-dark.css` → `/usr/share/themes/adw-gtk3-dark/gtk-4.0/gtk-dark.css`
  and `.config/gtk-4.0/assets` → the same theme's `gtk-4.0/assets` —
  GTK4 apps resolving the dark variant find the theme's own dark css
  and assets. `[repo module.conf | 2026-12-17]`
- libadwaita apps ignore `gtk-theme-name` entirely (theming happens
  through libadwaita.css/colors.css instead) — corroborated by the
  xsettingsd README's known-issues note. `[external xsettingsd README
  issue #36 | 2026-12-17]`

## GTK2: .gtkrc-2.0

- GTK2 rc file order: `$GTK2_RC_FILES` if set, else `<data-prefix>/share/gtk-2.0/gtkrc`,
  each system config dir `gtk-2.0/gtkrc`, sysconfdir, then
  `~/.gtkrc-2.0`. A locale-suffixed variant (`gtkrc.<locale>`) is also
  tried. `[upstream gtkrc.c @ 2.24.33 | 2026-12-17]`
- `include` is a first-class gtkrc token. Repo `.gtkrc-2.0.in` starts
  with `include "@HOME@/.gtkrc-2.0.mine"` — customization goes in the
  `.mine` file, never the rendered one. `[upstream gtkrc.c symbol
  table + repo .gtkrc-2.0.in | 2026-12-17]`
- Keys mirror the GtkSettings names: `gtk-theme-name`,
  `gtk-icon-theme-name`, `gtk-font-name`, `gtk-cursor-theme-name/size`,
  `gtk-toolbar-style=GTK_TOOLBAR_ICONS`, `gtk-toolbar-icon-size`,
  `gtk-button-images=0`, `gtk-menu-images=0`,
  `gtk-enable-event-sounds=1`, `gtk-enable-input-feedback-sounds=0`,
  `gtk-xft-antialias=1`, `gtk-xft-hinting=1`, `gtk-xft-hintstyle="hintslight"`,
  `gtk-xft-rgba="rgb"`. `[repo .gtkrc-2.0.in | 2026-12-17]`

## fontconfig: fonts.conf

- Search/merge order: `/etc/fonts/fonts.conf`, `/etc/fonts/conf.d`,
  `$XDG_CONFIG_HOME/fontconfig/conf.d`, `$XDG_CONFIG_HOME/fontconfig/fonts.conf`,
  `~/.fonts.conf.d`, `~/.fonts.conf`; match/edit runs in two passes
  (font → family). `[man fonts-conf(5) | 2:2.18.4-1 | 2026-12-17]`
- Repo `fonts.conf.in`: `<alias>` blocks preferring `@UI_FONT@` for
  `sans-serif`, `@MONO_FONT@` for `monospace`, `Noto Color Emoji` for
  `emoji`; one `<match target="font">` assigning `antialias=true`,
  `hinting=true`, `hintstyle=hintslight`, `autohint=false`, `rgba=rgb`,
  `lcdfilter=lcddefault`. `[repo fonts.conf.in | 2026-12-17]`
- Same antialias/hinting values as the GTK xft keys and the xsettingsd
  Xft settings — one consistent text-rendering policy across
  toolkits. `[repo fonts.conf.in + settings.ini.in + xsettingsd.conf.in
  | 2026-12-17]`

## xsettingsd (not installed)

- Format (upstream README): one setting per line, whitespace-separated;
  integers bare decimal, strings double-quoted, colors `(R, G, B, A)`
  tuples 0-65535, `#` full-line comments. Config search order:
  `~/.xsettingsd`, `~/.config/xsettingsd/xsettingsd.conf`,
  `/etc/xsettingsd/xsettingsd.conf`; `-c/--config` overrides; config
  errors exit the daemon; `SIGHUP` reloads and keeps the previous
  config on error. `[external xsettingsd README | 1.0.4-2 | 2026-12-17]`
- Repo `xsettingsd.conf.in` sets `Net/ThemeName "@GTK_THEME@"`,
  `Net/IconThemeName "@ICON_THEME@"`, `Gtk/CursorThemeName/Size`,
  `Net/EnableEventSounds 1`, `EnableInputFeedbackSounds 0`,
  `Xft/Antialias 1`, `Xft/Hinting 1`, `Xft/HintStyle "hintslight"`,
  `Xft/RGBA "rgb"`. `[repo xsettingsd.conf.in | 2026-12-17]`
- **Gotchas**: xsettingsd is not installed and nothing in the repo
  starts it — the file only matters if the user installs the catalog
  package and runs the daemon (or enables its service). XSETTINGS
  support in GTK under Wayland is limited; libadwaita ignores
  `gtk-theme-name`. `[repo grep + external xsettingsd README |
  2026-12-17]`

## qt5ct / qt6ct

- Repo `qt5ct.conf.in` / `qt6ct.conf.in` (identical apart from font
  strings): `[repo confs | qt5ct-kde 1.8-15 / qt6ct-kde 0.11-8 |
  2026-12-17]`
  - `[Appearance] color_scheme_path=@HOME@/.local/share/color-schemes/Matugen.colors`,
    `custom_palette=true`, `icon_theme=@ICON_THEME@`,
    `standard_dialogs=default`, `style=Fusion`.
  - `[Fonts] general/fixed` = `@QT_UI_FONT5@`/`@QT_MONO_FONT5@` (qt5ct)
    or the `...6` variants (qt6ct).
  - `[Interface]` defaults (single click, no menu effects, shortcut
    underlines), `[Troubleshooting] force_raster_widgets=1`.
- **Mechanism** (task 115, verified against upstream + installed
  binaries there): the session sets `QT_QPA_PLATFORMTHEME=qt6ct`
  (`modules/uwsm/env.common:27`); qt5ct registers theme keys
  `[qt5ct, qt6ct]` and qt6ct `[qt6ct, qt5ct]`, so one env var themes
  both Qt5 and Qt6. qt5ct-kde's patch routes `color_scheme_path`
  `*.colors` files through `KColorScheme::createApplicationPalette`
  (vanilla qt5ct parses them as plain ini). `Matugen.colors` is the
  matugen `color-scheme` template output (`kde_scheme.colors` →
  `~/.local/share/color-schemes/Matugen.colors`). `[task 115 notes +
  repo env.common | 2026-12-17]`
- matugen also renders `~/.config/{qt5ct,qt6ct}/colors/matugen.conf`
  from `qt_palette.conf` (KConfig palette: `active_colors` /
  `disabled_colors` / `inactive_colors` comma lists) — that is a
  **GUI dropdown entry only**; the plugins never read it because
  `color_scheme_path` points at `Matugen.colors`. `[repo matugen
  config.toml.in + task 115 notes | 2026-12-17]`
- `modules/theming/.local/bin/qt5-app` (`export
  QT_QPA_PLATFORMTHEME=qt5ct; exec "$@"`) is wired into 4 `.desktop`
  files (carla, carla-control, hardinfo2, rclone-browser) for apps that
  misbehave under qt6ct; redundant under the dual-key registration but
  kept. `[repo qt5-app + .desktop files | 2026-12-17]`
- `tests/qt-theme.sh` pins this mechanism. `[repo tests | 2026-12-17]`
- **Sandbox probe gotchas** (task 115 live probes, re-verified 2026-12-20):
  - Theme-key inspection: read the upstream `qt5ct.json`/`qt6ct.json`
    (`Keys`) or verify behaviorally — launch the app and grep
    `/proc/PID/maps` for `libqt5ct.so`/`libqt6ct.so` (what
    `tests/qt-theme.sh` does). PyQt5 exposes neither
    `QPluginLoader.metaData()` nor `QFactoryLoader`; the installed `.so`
    gives no plain `Keys` JSON to grep; `QT_DEBUG_PLUGINS=1` prints
    nothing on this Qt build. `[sandbox re-verification + task 115 notes |
    qt5-base 5.15.19+kde+r97-1 | 2026-12-20]`
  - Pin both `HOME` and `XDG_CONFIG_HOME` to the temp tree: with `HOME`
    alone the probe loads the qt5ct style proxy but never reads the temp
    `qt5ct.conf` (palette stays default `#efefef`); adding
    `XDG_CONFIG_HOME` applies the scheme. The task-notes getpwuid
    explanation did not reproduce (`QStandardPaths` honors `$HOME`;
    libqt5ct.so does not import getpwuid) — keep both pins anyway.
    `[controlled probe + task 115 notes | qt5ct-kde 1.8-15 | 2026-12-20]`
  - qt5ct applies the palette through a `QueuedConnection` `applySettings`:
    spin the event loop (`QTimer.singleShot` + `exec`) before reading
    `app.palette()`, or the probe sees the default palette.
    `[task 115 notes | qt5ct-kde 1.8-15 | 2026-12-14]`
  - `qt5ct`/`qt6ct` are GUI binaries: offscreen they never exit — run them
    under `timeout` in the background, read `/proc/PID/maps`, then kill.
    `[task 115 notes | qt5ct-kde 1.8-15 | 2026-12-14]`

## kdeglobals

- Repo `kdeglobals.in` → `~/.config/kdeglobals`: `[repo kdeglobals.in |
  2026-12-17]`
  - `[General] ColorScheme=Matugen`, `widgetStyle=Fusion`,
    `font`/`menuFont`/`toolBarFont`/`smallFont`/`activeFont` =
    `@QT_UI_FONT5@`, `TerminalApplication=@TERMINAL_APP@`,
    `TerminalService=@TERMINAL_SERVICE@` (KDE apps' "Open Terminal
    Here" uses these — see `kitty.md`).
  - `[Icons] Theme=@ICON_THEME@`; `[KDE] ShowDeleteCommand=false`;
    `[KFileDialog Settings]` (breadcrumb nav, inline previews, hidden
    files off, DetailTree view); `[PreviewSettings]` (remote thumbnails
    off).
- Consumed by KConfigSkeleton-based KDE apps (dolphin reads the same
  `Matugen` scheme name — see `dolphin.md`). `[repo kdeglobals.in +
  dolphin.md | 2026-12-17]`

## xdg-desktop-portal: portals.conf

- Lookup: `$XDG_CONFIG_HOME/xdg-desktop-portal` first, then system
  dirs; a `DESKTOP-portals.conf` matching `$XDG_CURRENT_DESKTOP` is
  preferred, falling back to `portals.conf`. `[man portals.conf(5) |
  1.22.2-1 | 2026-12-17]`
- Format: `[preferred]` group; `default=` fallback list plus
  per-interface `org.freedesktop.impl.portal.*` keys; values are
  `;`-separated backend lists; special values `none` (disable) and `*`
  (all backends). `[man portals.conf(5) | 1.22.2-1 | 2026-12-17]`
- Repo `portals.conf.in`: `default=hyprland;gtk`; Access, FileChooser,
  Notification, OpenURI, Settings → `gtk`; ScreenCast, Screenshot →
  `hyprland`. The `Settings=gtk` entry matters for the GTK dark-mode
  path above (the gtk backend serves `org.gnome.desktop.interface`).
  `[repo portals.conf.in + xdg-desktop-portal-gtk settings.c |
  2026-12-17]`

## Cursor: Xresources + uwsm

- Repo `modules/cursor/.Xresources.in` → `~/.Xresources`: `Xcursor.theme:
  @CURSOR_THEME@`, `Xcursor.size: @CURSOR_SIZE@` — for X11 and Qt
  consumers. `[repo .Xresources.in | 2026-12-17]`
- The same values reach Wayland clients as `XCURSOR_THEME` /
  `XCURSOR_SIZE`: the uwsm hyprland plugin adds both to
  `UWSM_FINALIZE_VARNAMES` (`uwsm.md`, plugin section), and Hyprland
  reads them as legacy XCursor settings (`hyprland.md`). `[uwsm.md +
  hyprland.md | 2026-12-17]`
- `lib/cursor.sh` defaults: theme `win11-concept-cursors`, size 24
  (min 16, max 128); `hosts/<host>/cursor.conf` can override. `[repo
  lib/cursor.sh | 2026-12-17]`

## matugen registry entries feeding this stack

- `templates.gtk3` → `~/.config/gtk-3.0/colors.css` (+ gsettings
  post_hook); `templates.gtk4` → `~/.config/gtk-4.0/colors.css`; both
  from `templates/gtk.css` (defines `@accent_color`, `@window_bg_color`,
  `@view_bg_color`, ... as CSS custom properties). `[repo matugen
  config.toml.in | 2026-12-17]`
- `templates.color-scheme` → `Matugen.colors` (shared by qt5ct,
  qt6ct, kdeglobals/dolphin). `templates.qt5ct`/`templates.qt6ct` →
  dropdown-only `colors/matugen.conf`. `[repo matugen config.toml.in |
  2026-12-17]`
