# vesktop reference (settings.json, Vencord themes)

Verified 2026-12-17 against the installed stack:

- **vesktop-bin 1.7.2-2** — Electron Discord client with Vencord
  pre-installed (`pacman -Q vesktop-bin`).
- Repo config `modules/apps/.config/vesktop/settings/settings.json` →
  `~/.config/vesktop/settings/settings.json`.
- matugen templates `midnight.css` and `system24.css` →
  `~/.config/vesktop/themes/{midnight-discord,system24}.css` (registry
  entries `vesktop_midnight`, `vesktop_system24`).

Sources, by trust order when they disagree:

- **host**: JSON parse of the repo settings.json (18 top-level keys,
  185 plugin entries), 2026-12-17.
- **repo**: `modules/apps/.config/vesktop/settings/settings.json`,
  `modules/matugen/.config/matugen/{config.toml.in,templates/midnight.css,templates/system24.css}`.
- **external**: Vencord/Vesktop theme-folder convention
  (`~/.config/vesktop/themes/`, enable via Settings → Vencord → Themes)
  — corroborated across multiple independent theme repos
  (cosmic-blush-theme, omarchy-aamis-theme, win7-discord), 2026-12-17;
  docs.vencord.dev theme page returned 404 on that date.

Stamp format: `[version | date | source]`, see `INDEX.md`.

Scope note: settings.json is a full Vencord settings dump (625 lines,
185 plugin entries) — mostly upstream defaults. This file covers the
structure, the repo-relevant keys, and the theme pipeline. Per-plugin
settings stay in the Vencord UI/docs.

## Config file shape

- Path: `~/.config/vesktop/settings/settings.json` (note the extra
  `settings/` directory level). JSON object, one key per setting;
  `plugins` maps plugin name → settings object. `[host json parse +
  repo settings.json | 1.7.2-2 | 2026-12-17]`
- The file is written by the app itself; hand-edits survive unless the
  app rewrites the same keys. Nothing in the repo re-renders this file
  (no `.in` template). `[repo modules/apps/.config/vesktop | 2026-12-17]`

## Repo-relevant keys

From `modules/apps/.config/vesktop/settings/settings.json`:
`[host json parse | 1.7.2-2 | 2026-12-17]`

- `useQuickCss: true` — enables the QuickCSS/theme pipeline that loads
  files from the themes folder.
- `enabledThemes: ["midnight-discord.css"]` — the active theme, by
  filename inside `~/.config/vesktop/themes/`. `system24.css` exists
  but is not enabled by default.
- `themeLinks: []` — no remote theme URLs.
- `autoUpdate: true` — Vencord self-update channel.
- `plugins`: 185 entries — the default Vencord plugin set with
  per-plugin settings; repo does not curate this list.
- `notifications`: present with default-ish values.

## Theme pipeline (matugen)

- `templates/midnight.css` imports the upstream Midnight Discord build
  (`@import url('https://refact0r.github.io/midnight-discord/build/midnight.css')`)
  and overrides CSS custom properties with matugen roles: `--font:
  'Inter'`, status indicators (`--online-indicator`, `--dnd-indicator`,
  `--idle-indicator`, `--streaming-indicator` from
  inverse_primary/error/tertiary_container/on_primary). `[repo
  templates/midnight.css | 2026-12-17]`
- `templates/system24.css` likewise imports the System24 build and sets
  `--font`/`--code-font: 'JetBrainsMono Nerd Font'`. `[repo
  templates/system24.css | 2026-12-17]`
- Outputs: `~/.config/vesktop/themes/midnight-discord.css` and
  `~/.config/vesktop/themes/system24.css`. `[repo matugen
  config.toml.in | 2026-12-17]`
- **Attribution fix**: INVENTORY previously claimed vesktop colors come
  from the `telegram.tdesktop-palette` template — wrong; that template
  is telegram-desktop's (output
  `~/.config/matugen/output/telegram.tdesktop-palette`). Vesktop
  colors come from the two templates above. `[repo config.toml.in |
  2026-12-17]`
- No post_hook on either vesktop template; Vencord hot-reloads theme
  files when they change on disk, so no restart hook is wired. `[repo
  config.toml.in + Vencord theme-folder convention | 2026-12-17]`

## Repo usage and callers

- `modules/apps/module.conf` PACKAGES includes vesktop-bin; the module
  links `modules/apps/.config/` into `$HOME`. `[repo module.conf |
  2026-12-17]`
- Palette source: matugen `{{colors.*}}` roles — see `matugen.md`.
