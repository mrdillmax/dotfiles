# Control Center: Sound rices pavucontrol and drops hyprpwcenter

Configuration → Sound must open `pavucontrol` (the GTK4 mixer the repo
already installs) and pavucontrol must look riced like the rest of the
system. `hyprpwcenter` is removed from the optional hyprtools module and
the package catalog because its toolkit UI cannot be polished enough.

- [x] Drop hyprpwcenter: remove it from `modules/hyprtools/module.conf`,
      `packages/catalog.tsv`, regenerate `docs/modules.md`, and update the
      `tests/optional-modules.sh` package loop
- [x] `sound_page()`/`sound_mixer_available()` in `dotfiles-control-center`:
      always prefer pavucontrol, keep the `pavucontrol-qt` fallback, drop
      the hyprpwcenter branch and comments
- [x] Rice pavucontrol in `modules/theming/home/.config/gtk-4.0/gtk.css.in`
      with a scoped `.pavucontrol-window` block: 12px font, window padding,
      pill tabs with the matugen accent, accent scale trough/highlight,
      larger slider, rounded combo buttons, subtle separators
- [x] Widen `audio-mixer-float` to 1000x700 and match only pavucontrol
      (`pavucontrol|org.pulseaudio.pavucontrol`)
- [x] Update `tests/hyprtools.sh` to assert pavucontrol wins even when a
      hyprpwcenter stub is present, and add a scoped-CSS check so the rice
      cannot leak outside `.pavucontrol-window`
- [x] make lint + matching tests; live check: Configuration → Sound opens
      pavucontrol, and pavucontrol shows the riced tabs/sliders/typography

Notes: pavucontrol is catalogued as required and two Sound install paths
       already install it, so it is the guaranteed mixer. hyprpwcenter was
       only the optional hyprtools package ("PipeWire control center").
       The user decided 2026-12-11: drop hyprpwcenter, rice pavucontrol.

---
date: 2026-12-11
commit: `cb83820`
files: `modules/control-center/home/.local/bin/dotfiles-control-center modules/hypr/home/.config/hypr/hyprland.lua modules/hyprtools/module.conf modules/theming/home/.config/gtk-4.0/gtk.css.in docs/modules.md packages/catalog.tsv tests/hyprtools.sh tests/optional-modules.sh tests/pavucontrol.sh`
check: 1) Run ./install.sh, open Configuration -> Sound: pavucontrol opens (not hyprpwcenter) and floats centered at 1000x700.
    2) pavucontrol shows 14px text, a padded window, a readable active tab (dark text on the accent background), accent-filled sliders with a larger handle — and the accent now matches waybar's (same matugen colour).
    3) Other GTK4 apps (e.g. nwg-look, file dialogs) also pick up the matugen palette instead of adw-gtk3 defaults.
    4) With only pavucontrol-qt installed, Sound still opens it; with no GUI mixer, Sound falls back to wpctl/pactl.
done: Sound opens the riced pavucontrol (14px, accent tabs/sliders) instead of hyprpwcenter, which is dropped from the hyprtools module and catalog; GTK4 cascade fixed (cb83820) so the matugen accent matches waybar. Verified live by the user.
notes: failed rc=124, see personal/logs/010-hyprpwcenter-no-pvcontrol.log
  Accent mismatch 2026-12-11 (user: waybar vs pavucontrol accents differ). Root cause: gtk-4.0/gtk.css.in imported colors.css (matugen) first, then adw-gtk3's libadwaita.css + libadwaita-tweaks.css, which redefine @accent_bg_color (@blue_3 #3584e4), @accent_fg_color (white) and @accent_color (oklab of accent_bg_color) — later @define-color wins the cascade, so the theme's Adwaita accent silently overrode matugen. Waybar reads @primary from its own colors.css with no theme override, hence the mismatch. GTK3 was already fine (separate lower-priority theme provider). Fix: import colors.css last so matugen wins; verified adw-gtk3 references @accent_bg_color before defining it (lazy resolution), and pavucontrol is plain GTK4 (no libadwaita) so named colors apply. tests/pavucontrol.sh asserts colors.css is imported after the theme; mutation red-then-green (first attempt's grep also matched a comment line — fixed to anchor on @import). Full suite + parse check re-run.
  Resumed after rc=124 timeout; research complete, implementation starting.
  Decisions: hyprpwcenter app class 'hyprpwcenter'; toolkit theme comes from ~/.config/hypr/hyprtoolkit.conf, which the repo already renders from matugen (template + config.toml.in + theme-templates test, commits 2176e15/e3634ea/eccbb4a). So styling subtask needs no new template; add icon_theme=breeze-dark to match ICON_THEME in install.sh. Keep config_check_cmd/install = pavucontrol so a guaranteed fallback is installed (mirrors System info check=fastfetch while page prefers optional hyprsysteminfo). Extend pavucontrol-float window rule to match hyprpwcenter.
  Checks: tests hyprtools/control-center/theme-templates/optional-modules green (101 passed). Mutation check: reordering mixer loop makes hyprtools Sound check red; restoring returns green. make lint blocked only by pre-existing unrelated uncommitted lib/monitors.sh changes (SC2182/SC2183/SC2004); our shell files pass shellcheck/bash -n and make lint does not read the extensionless control-center script. Unrelated dirty files left untouched: lib/monitors.sh, tests/greeter.sh, tests/layout.sh.
  Review fixes: Sound entry now treats any installed GUI mixer as satisfying the dependency (sound_mixer_available), so hyprpwcenter-only installs no longer get pushed into installing pavucontrol; ensure_config_dep still installs pavucontrol when no mixer exists. Renamed float rule to audio-mixer-float. Documented icon_theme provenance in the template header; kept the hardcoded breeze-dark because matugen cannot read the host ICON_THEME and dunstrc already hardcodes it. Added tests for the install gate and for icon_theme emission. Mutation checks all red-then-green: gate branch, mixer order, icon_theme line.
  User live check 2026-12-11: hyprpwcenter opens but looks raw/ugly (colors/contrast, small font/tight, icons/rounding). Chosen direction: matugen polish, not static Catppuccin. If hyprtoolkit cannot be riced acceptably, fall back to dropping hyprpwcenter and ricing pavucontrol instead. Research: hyprtoolkit exposes 7 colors, 5 font sizes, 2 fonts, 2 radii, icon_theme; hyprpwcenter hardcodes padding/gaps and uses background.brighten(0.05) cards with alternate_base borders, so alternate_base matters for card contrast. Catppuccin hyprtoolkit config fills every slot (background/base/alternate_base/bright_text/accent/accent_secondary). Plan: fill alternate_base=outline_variant, bright_text=on_primary_container, set h1/h2/h3/font/small sizes 20/16/14/12/11, enlarge mixer window rule from 900x600.
  Committed c1f5865; live visual check pending on the user's session.
  Live check 2026-12-11: pavucontrol opens and the rice mostly works, but the top titlebar text has no contrast and the font is still too small. Reopened to bump typography and give the titlebar/tab header opaque, high-contrast styling.
  Diagnosis of the top strip: it is not pavucontrol text and not a titlebar. adw-gtk3-dark `libadwaita.css:3007` gives `window.csd { box-shadow: 0 0 14px 5px RGB(0 0 0/15%) ... }`; the translucent spread is a margin around the surface, so the terminal behind shows faintly through it. Fix: `.pavucontrol-window.csd { box-shadow: none; outline: none; }` — Hyprland already draws the window border. Typography: font 14px (was 12), inactive tab text alpha 0.85, checked tab font-weight 600, tab padding 7px 16px. tests/pavucontrol.sh now asserts the 14px font and the shadow removal.
  Earlier review facts (kept because task-move dropped the previous note text): hyprtoolkit.conf polish was reverted to HEAD as unrequested scope; CSS trough uses alpha accent 0.22; the leak guard rejects any selector line with notebook/scale/separator/combobox/dropdown that lacks `.pavucontrol-window`; pavucontrol-qt-only fallback is tested; mutation runs on the c1f5865 files were red-then-green for unprefixed/compound selectors, font-size moved out of the block, 900x600, hyprpwcenter-first, pavucontrol-qt dropped, and catalog row re-added. Full suite then: 48 files, 689 passed. make lint only fails on the pre-existing dirty lib/monitors.sh (untouched).
  Correction 2026-12-11: the user meant the white-on-blue active tab text, not the CSD shadow; nothing showed through on their machine and they never asked to remove shadows. Reverted `.pavucontrol-window.csd { box-shadow: none; }` and its test, and restored inactive tab alpha to 0.72. Kept the 14px font and changed the checked-tab foreground to `@window_bg_color` instead of `@accent_fg_color`, so the text is dark on the light accent in dark mode and light on a dark accent in light mode. tests/pavucontrol.sh asserts the checked-tab foreground; mutation red-then-green (accent_fg_color, 12px).
  Commit 67e5dfd follows c1f5865 with the live-check fixes (14px type, CSD shadow removed, tab contrast); live re-check pending.
  Commit 053ee32 fixes the active-tab contrast reported live and reverts 67e5dfd's unrequested shadow removal; 14px stays. Live re-check pending.
  User report 2026-12-11: waybar and pavucontrol show different accent colors. Diagnosed root cause: gtk-4.0/gtk.css.in imports colors.css (matugen) FIRST, then the adw-gtk3 theme's libadwaita.css + libadwaita-tweaks.css. GTK named colors cascade by source order within the provider, and the theme redefines accent_bg_color (@blue_3 #3584e4), accent_fg_color (white) and accent_color (oklab of accent_bg_color), so the matugen accent is overridden. Waybar reads @primary straight from its own colors.css (no theme override), so it shows the matugen accent while pavucontrol shows an Adwaita-blue derivative. Fix: import colors.css LAST so the matugen palette wins, matching the file's stated intent.
  Commit cb83820 (on top of the user's e1e6362) fixes the accent mismatch: colors.css is now imported after the adw-gtk3 theme so matugen wins the cascade. Full suite 705 passed, make lint green. Live re-check pending.
