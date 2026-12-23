# btop reference (btop.conf, themes, reload)

Verified 2026-12-17 against the installed stack:

- **btop 1.4.8-1** — resource monitor (`pacman -Q btop`); ships
  `btop(1)` and the default config template.
- Repo config template `modules/apps/.config/btop/btop.conf.in` →
  rendered `~/.config/btop/btop.conf`.
- matugen template `modules/matugen/.config/matugen/templates/btop.theme`
  → `~/.config/btop/themes/matugen.theme`.

Sources, by trust order when they disagree:

- **man**: `btop(1)` — host man page, read 2026-12-17.
- **host**: `btop --default-config` dump, `btop --help`,
  `pacman -Q btop`, 2026-12-17.
- **upstream**: aristocratos/btop `src/btop.cpp` (SIGUSR2 →
  `Global::reload_conf = true`), issues #760 and omarchy #8711
  (reload crashes), read 2026-12-17.
- **repo**: `modules/apps/.config/btop/btop.conf.in`,
  `modules/matugen/.config/matugen/{config.toml.in,templates/btop.theme}`,
  `modules/kitty/.config/kitty/kitty.conf` (`kitty btop` procsmng).

Stamp format: `[version | date | source]`, see `INDEX.md`.

Scope note: the repo ships a full default-shaped btop.conf with one
matugen theme; this file covers the config keys the repo sets, the theme
format, and the reload mechanism. Box layout details beyond that stay in
`btop(1)` and the in-app options menu.

## Config file and CLI

- Config lives at `~/.config/btop/btop.conf`; `btop -c FILE` /
  `--config FILE` reads an alternate config, `--themes-dir DIR` sets the
  theme search dir, `--default-config` prints the default config.
  `[man btop(1) | 1.4.8-1 | 2026-12-17]`
- **Version drift gotcha**: the repo template header still says
  "Config file for btop v.1.4.7" while 1.4.8 is installed. Diff against
  `btop --default-config`: keys are identical except the new
  `proc_tree_auto_collapse` key, which the repo file simply lacks
  (missing key = built-in default, no error). `[host diff
  btop.conf.in vs btop --default-config | 1.4.8-1 | 2026-12-17]`

## Repo btop.conf keys that matter

All from `modules/apps/.config/btop/btop.conf.in` (rendered with
`@HOME@`): `[repo btop.conf.in | 2026-12-17]`

- `color_theme = "@HOME@/.config/btop/themes/matugen.theme"` — absolute
  path to the matugen-rendered theme (not a bare theme name).
- `shown_boxes = "cpu mem net proc gpu0"` — five boxes, GPU0 included.
- `update_ms = 500`, `proc_sorting = "memory"`, `proc_mem_bytes = true`,
  `proc_cpu_graphs = true` — fast refresh, memory-sorted process list
  with per-process CPU graphs.
- `show_disks = true`, `swap_disk = true`, `use_fstab = true` — disks
  box inside the mem box, swap shown as a disk, disk list read from
  fstab (this disables `only_physical`).
- `clock_format = "%X"`, `show_uptime/show_cpu_watts/show_cpu_freq =
  true`, `check_temp = true` with `cpu_sensor = "Auto"`.
- `rounded_corners = true`, `terminal_sync = true`,
  `graph_symbol = "braille"`, `vim_keys = false`, `disable_mouse =
  false`.
- `save_config_on_exit = true` — btop rewrites btop.conf on exit; the
  `.in` template is the source of truth, edits made in-app are lost on
  the next install. `[repo btop.conf.in | 2026-12-17]`

## Theme file format (`.theme`)

- Search paths per the conf comment: `../share/btop/themes` relative to
  the binary, or `$HOME/.config/btop/themes`. The repo theme uses an
  absolute path anyway. `[repo btop.conf.in comment | 1.4.8-1 |
  2026-12-17]`
- One setting per line: `theme[NAME]="VALUE"`. Colors are `#RRGGBB`,
  `#BW` (6/2-char hex) or space-separated decimal `0-255 0-255 0-255`.
  `[repo templates/btop.theme header | 2026-12-17]`
- Graphs/meters support gradients via `<name>_start` / `<name>_mid` /
  `<name>_end`; single color = set `start`+`end` and leave `mid` empty.
  The template uses three-stop gradients for temp/cpu/download/upload
  (secondary → primary → error) and two-stop for the mem/disk meters.
  `[repo templates/btop.theme | 2026-12-17]`
- `theme[main_bg]=""` — empty main background = terminal transparency
  shows through (`theme_background = true` in the conf). `[repo
  templates/btop.theme | 2026-12-17]`
- Key names the template sets: `main_fg`, `title`, `hi_fg`,
  `selected_bg`, `selected_fg`, `inactive_fg`, `proc_misc`, `cpu_box`,
  `mem_box`, `net_box`, `proc_box`, `div_line`, plus the gradient
  families above. `[repo templates/btop.theme | 2026-12-17]`

## Reload: SIGUSR2 / ctrl+r

- btop hot-reloads its config and theme on **SIGUSR2** (`Global::reload_conf
  = true`) and on **ctrl+r** inside the UI. `[upstream btop.cpp |
  1.4.8-1 | 2026-12-17]`
- The matugen `btop` template has `post_hook = 'pkill -USR2 btop ||
  true'` — theme regeneration pushes the new colors into a running
  btop without restart. `[repo matugen config.toml.in | 2026-12-17]`
- **Gotcha**: config reload has crashed btop in the past (upstream
  issue #760; a SIGABRT on reload was reported against 1.4.7 in omarchy
  #8711). If a theme push kills btop, that is the known reload path —
  restart btop rather than chasing the theme. `[upstream issues |
  2026-12-17]`

## Repo usage and callers

- `modules/apps/module.conf` PACKAGES includes btop; the module links
  `modules/apps/.config/` into `$HOME`. `[repo module.conf |
  2026-12-17]`
- kitty procsmng opens btop via `kitty btop` (see `kitty.md`). `[repo
  kitty.conf | 2026-12-17]`
- Palette source: matugen `{{colors.*}}` roles — see `matugen.md` for
  the registry and template syntax.
