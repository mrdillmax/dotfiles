# micro reference (settings.json, bindings.json, colorschemes)

Verified 2026-12-17 against the installed stack:

- **micro 2.0.15-3** — terminal editor (`pacman -Q micro`); ships
  `micro(1)`.
- Repo config `modules/apps/.config/micro/{settings.json,bindings.json}`
  → `~/.config/micro/`.
- matugen template `modules/matugen/.config/matugen/templates/micro.micro`
  → `~/.config/micro/colorschemes/matugen.micro`.

Sources, by trust order when they disagree:

- **man**: `micro(1)` — host man page, read 2026-12-17.
- **host**: `micro -options` (shows `colorscheme` default), strings over
  `/usr/bin/micro` (colorscheme loader regex), 2026-12-17.
- **repo**: `modules/apps/.config/micro/{settings.json,bindings.json}`,
  `modules/matugen/.config/matugen/{config.toml.in,templates/micro.micro}`.

Stamp format: `[version | date | source]`, see `INDEX.md`.

Scope note: the repo ships a two-key settings.json and an empty
bindings.json; this file covers the config lookup, the two file formats,
and the matugen colorscheme pipeline. Keybinding/option details beyond
that stay in `micro(1)` and `micro -options`.

## Config lookup

- Config directory resolution: `$MICRO_CONFIG_HOME` →
  `$XDG_CONFIG_HOME/micro` → `~/.config/micro`. `[man micro(1) |
  2.0.15-3 | 2026-12-17]`
- Flags: `-config-dir DIR` (alternate config dir), `-options` (dump all
  options with defaults as JSON), `-clean` (start without user config).
  `[man micro(1) | 2.0.15-3 | 2026-12-17]`
- `settings.json` holds options; `bindings.json` holds keybindings.
  Both are JSON. The repo ships `{"colorscheme": "matugen"}` and `{}`
  respectively. `[repo settings.json/bindings.json | 2026-12-17]`
- `micro -options` confirms the `colorscheme` option exists with default
  `"default"`. `[host micro -options | 2.0.15-3 | 2026-12-17]`

## Colorscheme file format (`.micro`)

- A colorscheme file is a sequence of `color-link` statements:
  `color-link <name> "<colors>"`. The installed binary carries the
  loader regex `color-link\s+(\S*)\s+"(.*)"` and the error string
  "Error loading colorscheme: " — the quoted payload is required.
  `[host strings /usr/bin/micro | 2.0.15-3 | 2026-12-17]`
- The payload is one hex color, or two comma-separated colors for
  elements with foreground+background. The matugen template emits one
  `color-link` per element, e.g. `color-link default
  "{{ colors.on_surface.default.hex }}"`,
  `color-link selection "{{...on_primary...}},{{...primary_container...}}"`
  (selection = fg,bg), plus dotted syntax names (`identifier.class`,
  `constant.number`, ...). `[repo templates/micro.micro | 2026-12-17]`
- The rendered file lands in `~/.config/micro/colorschemes/` and is
  selected by the `colorscheme` setting **without the extension**:
  `settings.json` says `"matugen"` for `matugen.micro`. `[repo
  settings.json + matugen config.toml.in | 2026-12-17]`
- There is **no post_hook** on the `micro` matugen template — a
  regenerated colorscheme applies to the next micro start (running
  instances keep the old palette). `[repo matugen config.toml.in |
  2026-12-17]`

## Repo usage and callers

- `modules/apps/module.conf` PACKAGES includes micro; the module links
  `modules/apps/.config/` into `$HOME`. `[repo module.conf |
  2026-12-17]`
- `settings.json` is a plain JSON object — no comments allowed (JSON);
  keep it minimal and let the colorscheme carry the look. `[repo
  settings.json | 2026-12-17]`
- Palette source: matugen `{{colors.*}}` roles — see `matugen.md`.
