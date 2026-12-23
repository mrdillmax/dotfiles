# Screenshots: grim, slurp, grimblast, swappy reference

Cluster file covering the screenshot stack the repo invokes.
Verified 2026-12-17 against the installed versions: **grim 1.5.0-2**,
**slurp 1.5.0-2**, **grimblast-git r168.57baf31-1**, **swappy 1.8.0-1**
(`pacman -Q`).

Sources, by trust order when they disagree:

- **man**: `man grim(1)` (Mdocdate 2025-08-05), `man slurp(1)`
  (2026-04-09), `man grimblast(1)` (2026-09-18), `man swappy(1)`
  (2025-08-27), dumped 2026-12-17 in the sandbox.
- **help**: `<tool> --help` / `-h` output, run 2026-12-17;
  `grimblast usage` needed a stubbed `hyprctl` and a fake
  `HYPRLAND_INSTANCE_SIGNATURE` (grimblast refuses to run without a
  Hyprland instance — see Disagreements).
- **source**: the installed `/usr/bin/grimblast` bash script (the
  git package ships the script itself), read 2026-12-17.
- **repo**: `modules/hypr/.config/hypr/hyprland.lua` (screenshot
  binds), `modules/hypr/module.conf` (PACKAGES),
  `modules/recorder/.local/bin/record.sh` (slurp in region mode),
  `tests/binds-broken.sh` (grimblast stub).

Stamp format: `[version | date | source]`, see `INDEX.md`. Stamps name
the tool they belong to, e.g. `[grim man | 1.5.0-2 | 2026-12-17]`.

## grim — capture a Wayland screenshot

- Captures via the `screencopy` protocol; `xdg-output` support is
  optional but improves fractional scaling.
  `[grim man DESCRIPTION | 1.5.0-2 | 2026-12-17]`
- Output file rules: with no file argument, grim writes a timestamped
  name into `$GRIM_DEFAULT_DIR`, falling back to `$XDG_PICTURES_DIR`,
  then the current directory; `-` writes the image to stdout.
  `[grim man DESCRIPTION | 1.5.0-2 | 2026-12-17]`
- Single-dash short options only; `grim --help` fails with
  `invalid option -- '-'`. Use `grim -h`.
  `[help | 1.5.0-2 | 2026-12-17]`

| Option | Meaning |
|---|---|
| `-h` | show help and quit |
| `-s <factor>` | output scale factor; default: highest of all outputs |
| `-g "<x>,<y> <width>x<height>"` | region in layout coordinates; `-` reads the region from stdin |
| `-t <type>` | output format: `png` (default), `jpeg`, `ppm` |
| `-q <quality>` | jpeg quality 0-100, default 80 |
| `-l <level>` | png compression level 0-9, default 6; 0 = no compression (pipe-friendly) |
| `-o <output>` | capture one output by name |
| `-c` | include cursors |
| `-T <identifier>` | capture a foreign toplevel handle by identifier |

`[grim man OPTIONS | 1.5.0-2 | 2026-12-17]`

## slurp — interactive region selection

- Selects a region on layer-shell compositors: hold the pointer to
  select, click to commit; **Esc** cancels (slurp exits without
  printing, so callers see empty output — record.sh treats that as
  "region selection cancelled"), **Space** held moves the selection
  instead of resizing it, **Shift** temporarily forces 1:1.
  `[slurp man DESCRIPTION/KEYBOARD | 1.5.0-2 | 2026-12-17]`
- Output format `-f` sequences: `%x %y %w %h` (selection),
  `%X %Y %W %H` (relative/cropped to the output of the top-left
  corner), `%l` (label of a stdin rectangle), `%o` (output name or
  `<unknown>`). Default format: `"%x,%y %wx%h\n"`.
  `[slurp man FORMAT | 1.5.0-2 | 2026-12-17]`
- Predefined rectangles: read from stdin when stdin is not a TTY or
  `-r` is given; each line `"<x>,<y> <width>x<height> [label]"`.
  `-o` adds all outputs as predefined rectangles (label = output
  name). `-p` selects a single pixel and ignores stdin rectangles.
  `-a width:height` forces an aspect ratio (not applied to `-o`
  rectangles). `-r` conflicts with `-p`.
  `[slurp man OPTIONS | 1.5.0-2 | 2026-12-17]`
- Colors `-b` (background), `-c` (border), `-s` (selection), `-B`
  (unselected predefined rectangles): `#RRGGBB` or `#RRGGBBAA`, `#`
  optional. `-F` sets the dimensions-box font (generic CSS2 families
  only: serif, sans-serif, monospace, cursive, fantasy; default
  sans-serif). `-w` border weight. `-d` shows dimensions.
  `[slurp man OPTIONS/COLORS | 1.5.0-2 | 2026-12-17]`
- The default output `x,y WxH` is exactly what `wf-recorder -g` and
  `grim -g` accept, which is why record.sh can pass `slurp` output
  straight through (see wf-recorder.md).
  `[slurp man FORMAT; repo record.sh:282]`

## grimblast — Hyprland screenshot helper

- Bash script over grim + slurp + hyprctl + jq + wl-copy +
  notify-send (based on grimshot); `grimblast check` verifies the
  required tools are installed.
  `[grimblast man DESCRIPTION; source /usr/bin/grimblast header]`
- Requires a running Hyprland: without `HYPRLAND_INSTANCE_SIGNATURE`
  it dies with `Error: HYPRLAND_INSTANCE_SIGNATURE not set! (is
  hyprland running?)` — verified in the sandbox with a stubbed
  hyprctl. `[source /usr/bin/grimblast | r168.57baf31 | 2026-12-17]`
- Usage: `grimblast [OPTIONS] (copy|save|copysave|edit) [TARGET]
  [FILE]`, plus `grimblast check` and `grimblast usage`.
  `[grimblast man SYNOPSIS]`
- Targets: `active` (active window), `screen` (all visible outputs),
  `output` (active output), `area` (manual slurp selection; clicking
  a window captures it). `[grimblast man TARGETS]`
- Options: `-n/--notify` (notify-send after capture),
  `-o/--openparentdir` (dbus folder button, needs `-n`),
  `-e/--expire-time <ms>` (notify expiry, default 3000),
  `-c/--cursor` (grim `-c`), `-f/--freeze` (runs `hyprpicker -rz`
  before area selection and kills it after), `-w/--wait N` (delay
  seconds, decimals allowed, after selection), `-s/--scale N` (grim
  `-s`), `-t/--filetype png|ppm|jpeg` (default png).
  `[grimblast man OPTIONS; source /usr/bin/grimblast:125]`
- Save destination: `$DEFAULT_TARGET_DIR` if set, else
  `XDG_SCREENSHOTS_DIR`, else `XDG_PICTURES_DIR`, else `$HOME`;
  filename `$(date +"$DATE_FORMAT").$FILETYPE`. `save` prints the
  filename to stdout. `[grimblast man save/ENVIRONMENT; source
  /usr/bin/grimblast:47-52,267]`
- `edit` writes to `$DEFAULT_TMP_EDITOR_DIR` (default `/tmp`) and
  runs `$GRIMBLAST_EDITOR "$file"` **unquoted**, so a multi-word
  editor command works: the repo binds
  `GRIMBLAST_EDITOR="swappy -f" grimblast --freeze edit area`.
  Default editor: `gimp`. `[grimblast man edit/ENVIRONMENT; source
  /usr/bin/grimblast:276-285; repo hyprland.lua:155]`
- `copy`/`copysave` reject non-png filetypes (`--filetype` must stay
  png): "Clipboard operations only support PNG format."
  `[source /usr/bin/grimblast:260,289]`
- Environment variables: `DEFAULT_TARGET_DIR`,
  `DEFAULT_TMP_EDITOR_DIR` (default /tmp), `GRIMBLAST_EDITOR`
  (default gimp), `DATE_FORMAT` (default `%Y%m%d_%H%M%S`),
  `SLURP_ARGS` (extra slurp arguments, space-split), `SLURP_RECTS`
  (newline-separated `X,Y WxH` rectangles piped to slurp).
  `[grimblast man ENVIRONMENT; source /usr/bin/grimblast:52,228-240]`
- Lock file `$XDG_RUNTIME_DIR/grimblast.lock` (fallback
  `$XDG_CACHE_DIR`/`~/.cache`): a second concurrent run exits **2**;
  a missing required tool also exits 2.
  `[source /usr/bin/grimblast:36,99; grimblast man EXIT CODES]`
- Area mode passes `-f "%x,%y %wx%h|%l"` to slurp with `-o` plus
  `$SLURP_ARGS`, so the output line is `x,y WxH|label`.
  `[source /usr/bin/grimblast:242]`

## swappy — annotate a screenshot

- GTK app: loads an image (`-f`, `-` = stdin, "grim friendly") or a
  fresh capture, lets you annotate, and writes the result (`-o`,
  `-` = stdout). The in-app **Save** button writes to `save_dir`
  instead. `[swappy man DESCRIPTION/OPTIONS | 1.8.0-1 | 2026-12-17]`
- Config: `$XDG_CONFIG_HOME/swappy/config` (or
  `~/.config/swappy/config`), GLib conf format `[Section]` +
  `key=value`. Default `[Default]` keys: `save_dir`,
  `save_filename_format` (strftime template; no date part = no
  timestamp), `show_panel`, `line_size` (1-50), `text_size` (10-50),
  `text_font` (pango), `paint_mode` (brush|text|rectangle|ellipse|
  arrow|blur, case-insensitive), `early_exit` (quit after save/copy),
  `fill_shape`, `auto_save` (write final buffer to save_dir on
  exit), `custom_color` (name, #rgb, #rrggbb, #rrrgggbbb,
  #rrrrggggbbbb, rgb(), rgba()), `transparent`, `transparency`.
  `[swappy man CONFIG FILE | 1.8.0-1 | 2026-12-17]`
- Default save dir when `save_dir` is unset: `$XDG_DESKTOP_DIR` →
  `$XDG_CONFIG_HOME/Desktop` → `$HOME/Desktop`; swappy tries to
  create it but does not abort on failure.
  `[swappy man DESCRIPTION | 1.8.0-1 | 2026-12-17]`
- Key bindings: `Ctrl+b` toggle paint panel; modes `b` brush, `e`/`t`
  text, `r`/`s` rectangle, `c`/`o` ellipse, `a` arrow, `d` blur;
  `R`/`G`/`B`/`C` colors, `-`/`+`/`=` stroke size, `f` fill, `T`
  transparency, `x`/`k` clear (no undo); `Ctrl` centers shapes;
  `Ctrl+z` undo, `Ctrl+Shift+z`/`Ctrl+y` redo, `Ctrl+s` save,
  `Ctrl+c` copy to clipboard, `Esc`/`q`/`Ctrl+w` quit.
  `[swappy man KEY BINDINGS | 1.8.0-1 | 2026-12-17]`
- The repo ships no swappy config; swappy appears only as grimblast's
  editor. `[repo grep swappy modules/]`

## Repo usage

- Binds (`modules/hypr/.config/hypr/hyprland.lua:155-156`):
  - `SUPER + SHIFT + S` →
    `GRIMBLAST_EDITOR="swappy -f" grimblast --freeze edit area`
    (capture region, annotate in swappy).
  - `SUPER + S` → `grimblast --freeze copy area` (capture region to
    clipboard).
  Both pass `--freeze` so hyprpicker freezes the screen during
  selection.
- `modules/hypr/module.conf` PACKAGES installs grim, grimblast-git,
  slurp, swappy (plus wl-clipboard for the clipboard side).
- `tests/binds-broken.sh:75` stubs `grimblast` on PATH; the binds
  cheatsheet only runs `command -v` on it.
- record.sh (recorder module) uses plain `slurp` for region mode and
  feeds the result to `wf-recorder -g` — covered in wf-recorder.md.
- Control center record page only mentions slurp as a mode label
  ("Region (slurp)").

## Disagreements and gotchas

- **grim/slurp have no long options**: `grim --help` and
  `slurp --help` both fail with `invalid option -- '-'`; help is
  `-h` only. `[help | 1.5.0-2 | 2026-12-17]`
- **grimblast is Hyprland-only**: it exits before parsing options
  when `HYPRLAND_INSTANCE_SIGNATURE` is unset, so `--help`/`usage`
  need a running (or stubbed) Hyprland.
  `[source /usr/bin/grimblast | r168.57baf31 | 2026-12-17]`
- **grimblast man date (2026-09-18) is newer than the git package's
  r168 commit**; the installed script matches the man page's options,
  environment variables, and exit codes (checked line by line
  2026-12-17). `[source /usr/bin/grimblast | 2026-12-17]`
- **Clipboard actions are PNG-only** in grimblast; `--filetype jpeg`
  with `copy`/`copysave` dies with an explicit message.
  `[source /usr/bin/grimblast:260]`
- **Concurrent runs exit 2 silently-ish** via the lock file; callers
  should not treat exit 2 as a capture failure retry target.
  `[source /usr/bin/grimblast:36]`
- **slurp prints nothing on Esc** (cancelled selection): pipeline
  callers must handle empty output — record.sh does
  (`region="$(slurp)" || die "region selection cancelled"`).
  `[repo record.sh:282]`
