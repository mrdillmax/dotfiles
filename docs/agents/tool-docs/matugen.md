# matugen reference

Verified 2026-12-17 against the installed **matugen-bin 4.2.0-1**
(`pacman -Q matugen-bin`; `matugen --version` prints `matugen 4.2.0`).

Sources, by trust order when they disagree:

- **help**: `matugen --help` and `matugen image --help` output, run
  2026-12-17.
- **source**: upstream tag `v4.2.0` of `InioX/matugen`
  (github.com/InioX/matugen), files `src/util/arguments.rs`,
  `src/util/config.rs`, `src/template.rs`, `src/main.rs`,
  `src/scheme.rs`, `src/helpers.rs`, `src/wallpaper/mod.rs`,
  `src/wallpaper/unix.rs`, `example/config.toml`, checked
  2026-12-17. The installed version wins on disagreement; see
  Disagreements below.
- **docs**: https://iniox.github.io/docs/matugen/ (getting-started,
  usage, templates, configuration pages; fetched 2026-12-17). The
  site tracks upstream `main`, not the installed tag, and the old
  GitHub wiki (InioX/matugen/wiki) carries a banner saying it moved
  here and is no longer updated. Use for prose and examples; check
  option lists against `source`.
- **changelog**: `CHANGELOG.md` at tag `v4.2.0`.
- **repo**: `modules/matugen/.config/matugen/config.toml.in`,
  `modules/matugen/.config/matugen/templates/*`,
  `modules/matugen/module.conf`, `lib/theme.sh`, `lib/install.sh`,
  `modules/theme-menu/.local/bin/theme-menu.sh`,
  `modules/control-center/.local/bin/dotfiles-control-center`,
  `tests/{configs,theme-templates,theme}.sh`.

No man page for matugen (`man matugen`: no entry; checked
2026-12-17).

Stamp format: `[version | date | source]`, see `INDEX.md`.

## What matugen is

- Material You (MD3) and base16 palette generator: extracts a source
  color from an image (or takes a color / JSON file as input),
  generates light and dark schemes, then renders template files with
  the colors substituted in. `[docs getting-started; source]`
- The config file is a template registry: every `[templates.<name>]`
  entry maps an input template to an output path, optionally with
  hooks that reload the consuming app. `[source config.rs,
  template.rs | 4.2.0-1 | 2026-12-17]`
- Upstream project `InioX/matugen` (Rust, MIT); the Arch package is
  `matugen-bin`. `[pacman -Q; source]`

## CLI: subcommands

Usage: `matugen [OPTIONS] <COMMAND>` (options are global — every
subcommand repeats the full option list). `[help | 4.2.0-1 |
2026-12-17]`; `[source arguments.rs | 4.2.0-1 | 2026-12-17]`

| Subcommand | Effect |
|---|---|
| `image <PATH>` | extract the source color from an image file |
| `color hex\|rgb\|hsl <VALUE>` | use a literal color as source |
| `json <PATH>` | use a JSON file as the render data; no scheme generation — the file replaces the whole render context `[source main.rs init_engine Source::Json]` |
| `help` | print help |

## CLI: global options

All verified in `matugen --help` and `src/util/arguments.rs`
(4.2.0-1, 2026-12-17):

| Option | Effect |
|---|---|
| `-t`, `--type <TYPE>` | scheme type; default `scheme-tonal-spot`; see Scheme types below |
| `-m`, `--mode <MODE>` | `light`, `dark` (default) or `smart` |
| `-c`, `--config <FILE>` | explicit config path |
| `-p`, `--prefix <PATH>` | prepend to absolute output paths (non-Windows); used to redirect generated files elsewhere `[source template.rs export_template]` |
| `--contrast <N>` | -1 to 1; CLI wins over `config.contrast` |
| `--lightness-dark <N>` / `--lightness-light <N>` | affine lightness adjustment per mode |
| `-r`, `--resize-filter <F>` | `nearest`, `triangle`, `catmull-rom`, `gaussian`, `lanczos3` for source-color extraction |
| `--source-color-index <0-4>` | pick the Nth-ranked source color (0 = most dominant); suppresses the interactive picker; CLI wins over `config.source_color_index` |
| `--prefer <WHICH>` | `darkness`, `lightness`, `saturation`, `less-saturation`, `value`, `closest-to-fallback`; picks among extracted colors without a prompt; CLI overrides `config.prefer` |
| `--fallback-color <STRING>` | CSS color used when no good color is found in the image; overrides `config.fallback_color` |
| `--show-source-colors` | print the ranked source colors as hex (one per line) and generate nothing `[source main.rs State::new]` |
| `--show-colors` | print the generated colors table |
| `-j`, `--json <FORMAT>` | dump the render JSON: `hex`, `rgb`, `rgba`, `hsl`, `hsla`, `strip` (hex without `#`) |
| `--include-image-in-json <bool>` | default `true`; when `false`, drops the `image` key from the JSON dump `[source main.rs run_in_term]` |
| `--old-json-output` | pre-4.0.0 JSON layout |
| `--import-json <FILE>` / `--import-json-string <STRING>` | add render data, repeatable |
| `--dry-run` | no templates, hooks, wallpaper or commands run |
| `--continue-on-error` | a template render error logs and continues instead of exit 1 |
| `-b`, `--base16-backend <B>` | `wal` — the only value |
| `--opacity <0.0-1.0>` | alpha applied to every scheme color `[source helpers.rs apply_opacity_to_schemes]` |
| `-v`/`-q`/`-d` | verbose / quiet / debug logging |

`--filter-docs` exists in source behind the `filter-docs` compile
feature but is absent from the Arch build's help. `[source
arguments.rs vs help | 4.2.0-1 | 2026-12-17]`

**No watch/reload flag**: 4.2.0 has no `--watch`, `--rw` or similar
(help, `arguments.rs`, and the CHANGELOG history from 0.8.3 on — no
watch feature ever); `-r` is `--resize-filter`. App reloading is
external: `post_hook` commands or repo scripts. `[help; source;
changelog | 4.2.0-1 | 2026-12-17]`

### Scheme types

Ten values of `--type` (CLI kebab-case): `scheme-content`,
`scheme-expressive`, `scheme-fidelity`, `scheme-fruit-salad`,
`scheme-monochrome`, `scheme-neutral`, `scheme-rainbow`,
`scheme-tonal-spot`, `scheme-vibrant`, `scheme-smart`. `[help |
4.2.0-1 | 2026-12-17]`

In `config.toml` the same names are PascalCase (`SchemeContent`,
`SchemeExpressive`, ... `SchemeSmart` — serde default naming, no
rename). `[source scheme.rs SchemeTypes | 4.2.0-1 | 2026-12-17]`

`SchemeSmart`/`-m smart`: resolves mode and variant from the image;
needs an image source, otherwise warns and falls back to dark +
tonal-spot. `[source main.rs State::new, smart_scheme.rs | 4.2.0-1
| 2026-12-17]`; `[docs usage]`

## Config file: location and lookup

Search order: `-c/--config`, else the project-dirs config path —
`$XDG_CONFIG_HOME/matugen/config.toml`, normally
`~/.config/matugen/config.toml` — else a built-in empty default
(`[config]` + `[templates]`). A missing file at the project path is
not an error. `[source config.rs ConfigFile::read | 4.2.0-1 |
2026-12-17]`; `[docs configuration]`

Relative `input_path`/`output_path` values resolve against the
directory of the config file in use; `~` is expanded in template
paths and in hook strings (matugen expands `~/` itself). `[source
template.rs get_absolute_paths, format_hook | 4.2.0-1 | 2026-12-17]`

## Config file: `[config]` options

Struct fields verified in `src/util/config.rs` (4.2.0-1) with
semantics from `example/config.toml` at the same tag:

| Option | Type | Notes |
|---|---|---|
| `version_check` | bool | update check at startup; needs the `update-informer` compile feature |
| `caching` | bool | default `false`; caches schemes per image under `$XDG_CACHE_HOME/matugen/images/` as `<file_name>.<sha256>.<SchemeType>.<contrast>.<lightness_dark>.<lightness_light>.json` with both modes' colors as `#RRGGBBAA`; image sources only; the scheme type in the name is the 4.2.0 per-template cache (`example/config.toml`'s older `<name>.<ext>.<hash>.json` comment is stale — code wins) `[source cache.rs get_name; changelog v4.2.0 #292/#295]` |
| `wallpaper` | table | see below |
| `prefix` | string | same effect as `-p` |
| `custom_colors` | map | `name = "#rrggbb"`; each custom color gains the harmonized roles `name`, `on_name`, `name_container`, `on_name_container` plus raw `name_source`/`name_value`, in both modes — usable as `{{colors.name.default.hex}}` `[source scheme.rs get_custom_color_schemes; example config]` |
| `expr_prefix` / `expr_postfix` | string | defaults `{{` / `}}` |
| `block_prefix` / `block_postfix` | string | defaults `<*` / `*>` |
| `import_json_files` | array | JSON files imported like `--import-json`; paths relative to the config dir |
| `fallback_color` | string | CSS color; CLI flag overrides |
| `prefer` | string | same values as `--prefer`; CLI flag overrides |
| `contrast` | float | -1 to 1; CLI flag wins (`args.contrast.or(config)`) |
| `source_color_index` | int | 0-4; CLI flag wins; added in 4.2.0 `[changelog]` |

CLI overrides of config values: only `fallback_color` and `prefer`
go through `parse_cli_overrides`; `contrast` and `source_color_index`
are resolved per use. `[source config.rs, main.rs, helpers.rs |
4.2.0-1 | 2026-12-17]`

The old GitHub wiki documents `[config.custom_keywords]`; the 4.2.0
`Config` struct has no such field. Do not use it. `[source config.rs
vs old wiki | 4.2.0-1 | 2026-12-17]`

### `[config.wallpaper]`

| Option | Type | Notes |
|---|---|---|
| `set` | bool | default `true`; skip wallpaper setting when false |
| `command` | string | required; templated shell command, e.g. `"awww img --transition-type center {{ image }}"` |
| `pre_hook` | string | runs before the command |
| `arguments` | array | **deprecated** — warns and appends the image path to `command`; use `command` with `{{ image }}` instead `[source wallpaper/unix.rs]` |

Runs after all templates are generated, and only for image sources
(color sources return early; the json source hits an `unreachable!()`
branch in 4.2.0 — never set `[config.wallpaper]` with a json source).
`[source main.rs run_in_term, helpers.rs set_wallpaper | 4.2.0-1 |
2026-12-17]` The repo does not configure
`[config.wallpaper]`; theme-menu.sh and Hyprland own the wallpaper.
`[repo config.toml.in]`

## Config file: `[templates.<name>]` options

Every field verified in the `Template` struct, `src/template.rs`
(4.2.0-1):

| Option | Type | Notes |
|---|---|---|
| `input_path` | path | required; a missing input file logs a warning and the template is skipped — the run does not fail |
| `output_path` | path or array | optional; omit to keep the template include-only. Array form writes the same render to multiple paths. Parent folders are created; a read-only output logs an error and is not written |
| `mode` | `light`/`dark`/`smart` | per-template override of the run mode for this template's colors |
| `type` | string | per-template scheme type, PascalCase (`SchemeVibrant` ...); `SchemeSmart` resolves per image; schemes are cached per type (4.2.0) |
| `input_path_modes` | table | `{ light = "...", dark = "..." }` — different input per mode |
| `index` | int | default 0; templates process in ascending index order (hooks included); negative runs early. Templates sharing an index run in unspecified order (HashMap iteration) — set `index` when hook order matters |
| `pre_hook` / `post_hook` | string | templated command run via shell before/after export; `~` expanded by matugen; colors/keywords usable; a non-zero exit logs an error but does **not** abort the run; non-empty stdout/stderr are printed `[source template.rs format_hook]` |
| `colors_to_compare` | array | `[{ name = "...", color = "#..." }, ...]` |
| `compare_to` | string | expression evaluated against `colors_to_compare`; the result feeds `{{closest_color}}` inside this template's hooks `[source template.rs format_hook]` |
| `enabled` | bool | default `true`; `false` skips the template; added in 4.2.0 `[changelog]` |
| `expr_prefix`/`expr_postfix`/`block_prefix`/`block_postfix` | string | per-template syntax overrides (3.1.0) `[changelog]` |

Both registration forms work: `[templates.name]` sections or inline
`name = { input_path = ..., output_path = ... }` under `[templates]`.
`[docs configuration]`

### Run order

One run, in this order `[source main.rs run_in_term/init_engine,
template.rs generate | 4.2.0-1 | 2026-12-17]`:

1. Source color extracted (image) or given (color); MD3 schemes,
   base16 and palettes generated; smart mode resolved.
2. Render context built: `colors`, `base16`, `palettes`, plus
   `image`, `mode`, `is_dark_mode`. Imported JSON merges after, in
   order `--import-json`, `--import-json-string`,
   `config.import_json_files` — later sources win; arrays append.
3. Cache saved when `caching = true` and the source is an image.
4. `--show-colors` print, `--json` dump; `--dry-run` stops here.
5. Templates in `index` order: per-template `type` switch,
   `pre_hook`, render + export, `post_hook`. Render errors exit 1
   unless `--continue-on-error`.
6. `[config.wallpaper]` command when `set` (image source only).

All templates are loaded into the engine before any renders, so
`<* include "name" *>` does not depend on template order. `[source
template.rs generate first pass]`

## Template syntax

Syntax verified against the docs site (fetched 2026-12-17) and the
repo templates that render under 4.2.0-1 (e.g. `waybar.css` uses the
key-value loop, `hyprland.lua` uses `{{image}}`).

| Construct | Syntax |
|---|---|
| Expression (keyword) | `{{ expression }}` |
| Block (loop, conditional, include) | `<* ... *>` |
| Escape (literal output) | `\{{ ... }}` |

Prefixes/postfixes are configurable per config and per template
(above); defaults as shown. `[source helpers.rs get_syntax]`

### Color access and formats

- MD3: `{{colors.<role>.<light|dark|default>.<format>}}`, e.g.
  `{{colors.primary.default.hex}}`. `default` follows the run mode.
- base16: `{{base16.base00.default.hex}}` (base00..base0f); generated
  with the `wal` backend from the source color; absent when the
  source is a JSON file. `[source helpers.rs
  generate_schemes_and_theme]`
- palettes: `{{palettes.<name>._<tone>.hex}}` (Material Colors theme
  palettes). `[docs templates; source helpers.rs
  merge_json_source]`

| Format | Output |
|---|---|
| `hex` | `#RRGGBB` |
| `hex_stripped` | `RRGGBB` |
| `hex_alpha` | `#RRGGBBAA` |
| `hex_alpha_stripped` | `RRGGBBAA` |
| `alpha_hex` | `#AARRGGBB` (4.1.0) |
| `alpha_hex_stripped` | `AARRGGBB` (4.1.0) |
| `rgb` | `rgb(r, g, b)` |
| `rgba` | `rgba(r, g, b, a)` |
| `hsl` | `hsl(h, s, l)` |
| `hsla` | `hsla(h, s, l, a)` |
| `red` / `green` / `blue` | 0-255 int |
| `alpha` | 0.0-1.0 |
| `hue` | 0.0-360.0 |
| `saturation` / `lightness` | 0.0-100.0 with `%` |

`[docs templates | 2026-12-17]`; alpha_hex pair from `[changelog
v4.1.0]`.

MD3 roles (25, `[docs templates]`): `primary`, `on_primary`,
`primary_container`, `on_primary_container`, `inverse_primary`,
`secondary`, `on_secondary`, `secondary_container`,
`on_secondary_container`, `tertiary`, `on_tertiary`,
`tertiary_container`, `on_tertiary_container`, `error`, `on_error`,
`surface`, `on_surface`, `surface_variant`, `on_surface_variant`,
`outline`, `outline_variant`, `background`, `on_background`,
`shadow`, `scrim` — plus `source_color` (the extracted color,
inserted into both modes). `[source helpers.rs
generate_schemes_and_theme | 4.2.0-1 | 2026-12-17]`

### Variables and context keys

| Key | Value |
|---|---|
| `mode` | lowercase `dark`, `light` or `smart` (Display impl). The docs site says `Dark`/`Light` — stale; the uppercase form was fixed in 3.1.0 (#201). The repo's gtk post_hook depends on the lowercase form. `[source main.rs get_render_data, scheme.rs SchemesEnum Display; changelog v3.1.0]` |
| `is_dark_mode` | boolean |
| `image` | canonicalized source image path (forward slashes); `null` for color/json sources |
| `closest_color` | hooks only, when the template sets `colors_to_compare` + `compare_to` |

The docs site also lists a `scheme` variable; the 4.2.0 render
context has no such key. Do not use it. `[source main.rs
get_render_data vs docs | 4.2.0-1 | 2026-12-17]`

### Blocks

- Key-value loop over a map: `<* for name, value in colors *> ...
  <* endfor *>` (the repo `waybar.css` template iterates all MD3
  colors this way). `[docs templates; repo templates/waybar.css]`
- Range loop: `<* for i in -10..10 *>`; `loop.index`, `loop.first`,
  `loop.last` (3.1.0). `[docs templates; changelog v3.1.0]`
- Conditional: `<* if {{ is_dark_mode }} *> ... <* else *> ...
  <* endif *>`; `not` negation supported. `[docs templates;
  changelog v4.0.0]`
- Include: `<* include "name" *>` pulls in another registered
  template; a template with only `input_path` (no `output_path`)
  exists to be included. `[docs templates; source template.rs]`

### Filters

Chained with `|`, arguments with `:`; full registry verified in
`src/main.rs add_engine_filters` (4.2.0-1):

- Colors: `set_red`, `set_green`, `set_blue`, `set_alpha`,
  `set_hue`, `set_saturation`, `set_lightness`, `lighten`,
  `to_color`, `invert`, `grayscale`, `auto_lightness`, `saturate`,
  `blend`, `harmonize`, `format` (format a literal color string:
  `{{ "#ff00ff" | format: "hex" }}`).
- Strings: `snake_case`, `lower_case`, `camel_case`, `pascal_case`,
  `kebab_case`, `replace`.

`[source main.rs | 4.2.0-1 | 2026-12-17]`; examples on
https://iniox.github.io/docs/matugen/filters/. Expressions can nest
and carry arithmetic: `{{ {{ i }} * 10 }}`. `[docs templates]`

## Repo usage

`modules/matugen/` is the palette template registry; generated output
is never committed — templates are the source of truth.

- **Module**: `module.conf` — `PACKAGES=(matugen-bin)`, no services.
  The module is a stow package: `templates/*` are plain files
  (not `.in`) and link into `~/.config/matugen/templates/`.
  `[repo module.conf; modules/AGENTS.md]`
- **Registry render**: `config.toml.in` is rendered by
  `lib/install.sh render_template` into
  `~/.config/matugen/config.toml`: `@HOME@` resolves to `$REAL_HOME`;
  `@FIREFOX_PROFILE_DIR@` resolves to the host Firefox profile, and
  when no profile exists the whole `[templates.firefox]` entry is
  dropped; `@OBSIDIAN_VAULT@` resolves to the Obsidian vault.
  `[repo lib/install.sh render_template]`
- **Registry contents**: 23 `[templates.*]` entries over 21 template
  files — `gtk.css` feeds both `gtk3` and `gtk4`,
  `qt_palette.conf` feeds both `qt5ct` and `qt6ct` (counted
  2026-12-17; `INVENTORY.md` still says "20 targets"). Outputs land
  directly in app config dirs: waybar `colors.css`, kitty
  `themes/Matugen.conf`, dunst `dunstrc`, hypr `colors.lua` +
  `hyprlock.conf` + `hyprtoolkit.conf`, gtk `colors.css`, fastfetch
  `config.jsonc`, KDE `Matugen.colors`, and more. The `hyprland.lua`
  template embeds `image = "{{image}}"` into `colors.lua`, which
  `hyprland.lua` loads via `pcall(require, "colors")` with a
  fallback palette when the file is absent. `[repo config.toml.in,
  templates/*, modules/hypr/.config/hypr/hyprland.lua:33]`
- **post_hook reloads**: kitty `SIGUSR1`, `dunstctl reload`, btop
  `USR2`, `spicetify apply -n`, waybar `SIGUSR2`, hypr-float python
  `SIGUSR2`, and gtk3 `gsettings set ... gtk-theme adw-gtk3-{{mode}}`
  + `color-scheme prefer-{{mode}}` (lowercase `mode` required).
  `[repo config.toml.in]`
- **Install step**: `generate_theme_if_possible`
  (`lib/install.sh` configure stage → `lib/theme.sh`) runs
  `matugen image <wallpaper> [--source-color-index N | --prefer
  saturation] --config ~/.config/matugen/config.toml`; missing
  matugen/config/wallpaper warn instead of aborting. `generate_theme`
  in the same file currently has zero callers repo-wide (grep
  verified in task 132, 2026-12-16). `[repo lib/theme.sh,
  lib/install.sh:566; .tasks/done/132-unreachable-settings-submenus.md]`
- **Interactive path**: `theme-menu.sh apply_colors` runs
  `matugen image <wp> --mode <m> --type <t> --prefer saturation
  [--source-color-index N]`, then applies the wallpaper and gsettings
  itself. State in `~/.local/state/dotfiles/theme.conf` (wallpaper,
  per-output wallpapers, mode, type, source_index); it writes
  `~/.config/hypr/wallpaper.path` for Hyprland and the theme scripts.
  `[repo theme-menu.sh]`
- **Control Center**: the wallpaper/theme/accent pages shell out to
  `theme-menu.sh --apply`; the accent picker lists candidates with
  `matugen image <wp> --show-source-colors` and applies
  `--source-index`. `[repo dotfiles-control-center:1142-1151,
  1324-1348, 1461-1491]`
- **Wallpaper resolution** (`lib/theme.sh theme_wallpaper_path`):
  `~/.config/hypr/wallpaper.path` first, else the `image =` line of
  the rendered `~/.config/hypr/colors.lua`. `[repo lib/theme.sh]`
- **Source-color index state**: `source_index=0-4` in
  `~/.local/state/dotfiles/theme.conf` maps to
  `--source-color-index N`; unset/`auto` maps to `--prefer
  saturation`. `[repo lib/theme.sh theme_source_args]`
- **Generated output hygiene**: `lib/secrets.sh` and
  `scripts/audit.sh` treat `matugen/templates/*` as source and
  everything matugen writes as generated — generated output is never
  tracked. `[repo lib/secrets.sh (is_generated_output_path),
  scripts/audit.sh:54-58]`
- **Tests**: `tests/configs.sh` checks the registry against the
  template files in both directions; `tests/theme-templates.sh`
  renders `hyprlock.conf`, `hyprtoolkit.conf` and `fastfetch.jsonc`
  with stand-in colors and validates the result; `tests/style.sh`
  `WS_EXCLUDE` lists `config.toml.in` and two templates with
  trailing whitespace kept as-is. `[repo tests]`

## Disagreements and gotchas

- **No watch flag**: the CLI has no built-in file watch or app
  reload loop (see CLI above). Reloads happen through `post_hook` or
  repo scripts. `[help; source arguments.rs; changelog | 4.2.0-1 |
  2026-12-17]`
- **`{{mode}}` is lowercase** (`dark`/`light`/`smart`) while the docs
  site says `Dark`/`Light`; installed version wins, and the repo's
  gtk3 post_hook relies on the lowercase form. `[source main.rs
  get_render_data; repo config.toml.in]`
- **No `scheme` template variable** in 4.2.0 despite the docs site
  listing one. `[source main.rs get_render_data vs docs]`
- **Scheme type casing differs by channel**: CLI kebab-case
  (`scheme-vibrant`), config PascalCase (`SchemeVibrant`). `[source
  arguments.rs vs scheme.rs]`
- **`[config.custom_keywords]` is gone**: documented on the old wiki,
  absent from the 4.2.0 `Config` struct. `[source config.rs vs old
  wiki]`
- **Hook failures do not abort**: a non-zero hook exit logs an error
  and the run continues — the repo relies on this (`pkill` when the
  app is not running); the `|| true` in the btop/hypr-float hooks is
  belt-and-suspenders. `[source template.rs format_hook; repo
  config.toml.in]`
- **Missing template input is skipped, not fatal**: a registry entry
  whose `input_path` does not exist logs a warning; `tests/configs.sh`
  exists because a silently-skipped entry would otherwise go
  unnoticed. `[source template.rs generate; repo tests/configs.sh]`
- **Same-index template order is unspecified** (HashMap iteration);
  only `index` gives a defined hook order. `[source template.rs
  generate]`
- **`output_path` read-only outputs are skipped** with an error log,
  not a failure. `[source template.rs export_template]`
- **INVENTORY.md count stale**: says "20 targets"; the registry has
  23 entries over 21 files (2026-12-17). `[repo INVENTORY.md:40 vs
  config.toml.in]`
