# kitty reference

Verified 2026-12-17 against the installed **kitty 0.51.1-1**
(`pacman -Q kitty`; `kitty --version` prints
`kitty 0.51.1 created by Kovid Goyal`; the installed man page footer
prints `0.51.1  Nov 23, 2026  kitty(1)`, matching the upstream release
date).

Sources, by trust order when they disagree:

- **man**: kitty(1), kitty.conf(5) shipped with kitty 0.51.1-1.
  Extracted and read 2026-12-17.
- **help**: `kitty --help`, `kitty @ --help` (prints
  `kitten @ 0.51.1 created by Kovid Goyal`), the `kitty +kitten`
  kitten list, and `kitty +kitten <name> --help` spot checks (diff,
  themes, hints, transfer). Run 2026-12-17.
- **source**: upstream `kovidgoyal/kitty` at tag `v0.51.1` —
  `kitty/simple_cli_definitions.py`, `kitty/launcher/cli-parser.h`,
  `docs/changelog.rst`. Fetched 2026-12-17. Where man/help and the
  installed code disagree, the installed binary wins; see
  Disagreements below.
- **upstream docs**: sw.kovidgoyal.net/kitty/ — glossary (environment
  variables), remote-control guide (socket setup, `--match` syntax).
  Fetched 2026-12-17.
- **host**: `pacman -Q kitty`; `/etc/xdg/kitty/` absent (no
  system-wide config merge on this host); sandbox runs of
  `kitty -e true`, `kitty --nosuchoption`, `kitty -e` on 2026-12-17
  (no display in the sandbox; option parsing still observable).
- **repo**: `modules/kitty/.config/kitty/kitty.conf`,
  `modules/kitty/module.conf`,
  `modules/matugen/.config/matugen/templates/kitty.conf`,
  `modules/matugen/.config/matugen/config.toml.in`,
  `modules/hypr/.config/hypr/hyprland.lua`,
  `modules/autostart/.local/bin/autostart.sh`,
  `modules/control-center/.local/bin/dotfiles-control-center`,
  `modules/control-center/.local/share/applications/lazydocker.desktop`,
  `modules/waybar/.config/waybar/config.jsonc`,
  `modules/uwsm/env.common`,
  `modules/binds-cheatsheet/.local/bin/binds-cheatsheet.sh`,
  `lib/install.sh`, `lib/secrets.sh`, `packages/catalog.tsv`,
  `.gitignore`.

Stamp format: `[version | date | source]`, see `INDEX.md`.

## What kitty is

- Fast, GPU-accelerated, feature-rich terminal emulator by Kovid
  Goyal, GPLv3. `[source GPLv3 file headers | 0.51.1 | 2026-12-17;
  man kitty(1) Copyright]`
- Hierarchy: an OS window holds one or more tabs; each tab holds one
  or more kitty windows, arranged in layouts (splits, stack, tall,
  grid, fat, ...) like a tiling WM inside the terminal.
  `[man kitty(1) Tabs and windows]`
- `TERM=xterm-kitty` by default; kitty ships a terminfo entry
  (`terminfo_type` option, `TERMINFO` env var in children).
  `[man kitty.conf(5) term; upstream docs glossary]`
- The repo picks kitty as the only terminal: it is the first choice of
  `selected_terminal` in the installer and the `TERMINAL` env var.
  `[repo lib/install.sh:264-276; modules/uwsm/env.common:21]`

## Starting kitty: CLI flags

`kitty [options] [program-to-run ...]` — the program to run is a
positional argument after the options, not a flag.
`[man kitty(1) Name]`

From `kitty --help` and kitty(1), read 2026-12-17:

| Flag | Effect |
|---|---|
| `--class`, `--app-id=CLS` | Wayland: set the application id; X11: set the class part of WM_CLASS. Default `kitty`. See Window identity below |
| `--os-window-tag`, `--name=NAME` | Wayland: set the window tag; X11: set the name part of WM_CLASS. Defaults to the `--class` value |
| `-T`, `--title=TITLE` | Set the OS window title; permanently fixes it, overriding titles set by the program inside. Use only for programs that never set titles |
| `-c`, `--config=FILE` | Config file path; repeatable, merged in order onto the builtin kitty.conf; `-`/`/dev/stdin` reads STDIN; `NONE` loads no config (also skips auto-loaded files, see Config lookup) |
| `-o`, `--override=name=value` | Override a single config option; repeatable, e.g. `-o font_size=20` |
| `-d`, `--working-directory`, `--directory=DIR` | Working directory for the first window. Default `.` |
| `--detach[=no]` | Detach from the controlling terminal |
| `--detached-log=FILE` | Store child STDOUT/STDERR in a log file (with `--detach`) |
| `--session=FILE` | Startup session file (tabs/windows/layout/programs); `-` = STDIN; `none` disables even a configured `startup_session`. Using it ignores command-line program arguments |
| `--hold[=no]` | Keep the first window open at a shell prompt after the child exits |
| `-1`, `--single-instance[=no]` | New invocations open a window in the existing instance instead of starting a new process (shared sprite cache, faster startup) |
| `--instance-group=NAME` | Groups of single-instance kitty; same group name = same instance |
| `--wait-for-single-instance-window-close[=no]` | With `--single-instance`, block until the newly opened window closes |
| `--listen-on=ADDR` | Socket address for remote control (`unix:/path`, `unix:@abstract` on Linux, `tcp:localhost:PORT`); ignored unless `allow_remote_control` is `yes`, `socket` or `socket-only` |
| `--start-as=STATE` | Initial state: `normal` (default)/`fullscreen`/`maximized`/`minimized`/`hidden` |
| `--position=WxH` | Place the first OS window; may not work depending on the WM; never works on Wayland |
| `--grab-keyboard[=no]` | Grab the keyboard so OS shortcuts reach kitty; on Wayland needs the compositor's keyboard-shortcuts-inhibit protocol |
| `-v`, `--version` | Print version |
| `--dump-commands`, `--replay-commands=FILE`, `--dump-bytes=FILE` | Debug: record/replay child commands/bytes |
| `--debug-rendering`, `--debug-gl` | Check every OpenGL call for errors; extra debug output |
| `--debug-keyboard`, `--debug-input` | Print key and mouse events as received |
| `--debug-font-fallback` | Print font fallback decisions for missing glyphs |
| `--watcher` | Deprecated; use the `watcher` kitty.conf option instead |
| `--execute`, `-e` | Hidden flag, ignored. See the `-e` compatibility shim below |

`[help; man kitty(1); source simple_cli_definitions.py | 0.51.1 |
2026-12-17]`

### The `-e` compatibility shim (repo-critical)

Every repo caller launches kitty as `kitty --class <name> -e bash -lc
"<command>"` (see Repo usage). This works only because of a shim:

- The CLI spec declares `--execute -e` as a `type=bool-set` flag with
  an empty description: it is not printed by `kitty --help` and not
  documented in kitty(1). `[source simple_cli_definitions.py v0.51.1;
  help; man kitty(1)]`
- Changelog 0.9.1 [2018-05-05]: "Ignore -e if it is specified on the
  command line. This is for compatibility with broken software that
  assumes terminals should run with an -e option to execute commands
  instead of just passing the commands as arguments." So `-e` is
  dropped and the remaining arguments become the positional
  program-to-run: `kitty -e bash -lc "cmd"` runs `bash -lc cmd`.
  `[changelog 0.9.1; man kitty(1) Name]`
- Observed: an unknown flag errors (`kitty --nosuchoption` prints
  `Unknown flag: --nosuchoption use --help.`), while `-e` is accepted
  with no error. `[sandbox 2026-12-17]`
- Portable alternative when writing new callers: drop `-e` and pass
  the program positionally (`kitty --class <name> bash -lc "<cmd>"`);
  both forms behave identically on 0.51.1. `[source
  cli-parser.h positional-arg branch | 0.51.1 | 2026-12-17]`

## Config file lookup and reload

- Search order (no `-c`): `$XDG_CONFIG_HOME/kitty/kitty.conf`,
  `~/.config/kitty/kitty.conf`, `$XDG_CONFIG_DIRS/kitty/kitty.conf`;
  the first one that exists is used. `$XDG_CONFIG_HOME` defaults to
  `~/.config`. `[man kitty(1) --config]`
- `KITTY_CONFIG_DIRECTORY` overrides the search entirely: that
  directory is always used. `[man kitty(1)]`
- `/etc/xdg/kitty/kitty.conf`, if it exists, is merged *before* (lower
  priority than) user configs, as system-wide defaults. Not present on
  this host. `[man kitty(1); host 2026-12-17]`
- `-c NONE` also disables the auto-loaded files in the config
  directory: `*-theme.auto.conf`, `open-actions.conf`,
  `launch-actions.conf`, `mime.types`, `paste-actions.py`,
  `notifications.py`, `kitty.app.png`. `[man kitty(1)]`
- The repo stows `modules/kitty/.config/kitty/kitty.conf` to
  `~/.config/kitty/kitty.conf` (first search hit). `[repo module.conf;
  stow layout]`
- Reload: automatic on file change, debounce interval `auto_reload_config`
  (default `0.1`); manual reload with `ctrl+shift+f5` or
  `kill -SIGUSR1 $KITTY_PID`. `[man kitty.conf(5) Overview]`
- The repo reloads after color changes with
  `post_hook = 'pkill -SIGUSR1 kitty'` (matugen `[templates.kitty]`).
  `[repo config.toml.in:25-28]`
- `ctrl+shift+f2` opens the config in `$VISUAL`/`$EDITOR`, creating a
  commented default file if none exists; `ctrl+shift+f6` shows the
  current config. `[man kitty.conf(5) Overview; upstream docs
  glossary VISUAL/EDITOR]`

## kitty.conf format

- Comments: `#` as the first non-whitespace character of a line;
  trailing comments after values are generally not supported.
  `[man kitty.conf(5)]`
- Line continuation: start the next line with `\`; leading whitespace
  and the `\` are removed. `[man kitty.conf(5)]`
- Include directives: `include file` (relative paths resolve against
  the current config file's directory; environment variables expand,
  `${USER}.conf` style; `$KITTY_OS` = `linux`/`macos`/`bsd`),
  `globinclude` (shell glob), `envinclude` (contents of env vars,
  e.g. `envinclude KITTY_CONF_*`), `geninclude script` (runs a
  program and includes its STDOUT; Python fastest via the embedded
  interpreter). `[man kitty.conf(5)]`
- The repo's `include themes/Matugen.conf` therefore resolves to
  `~/.config/kitty/themes/Matugen.conf` regardless of the config
  file's location. `[repo kitty.conf:25; man kitty.conf(5) include]`

## Option groups

kitty.conf(5) organizes options into sections. Defaults below verified
in the installed man page on 2026-12-17 unless noted.

### Fonts

| Option | Default | Notes |
|---|---|---|
| `font_family` | `monospace` | Main font; spec syntax documented in the man (family, style, weight, slant, size, antialias, spacing hints) |
| `bold_font`, `italic_font`, `bold_italic_font` | `auto` | Per-variant fonts |
| `font_size` | `11.0` | Points |
| `force_ltr` | `no` | kitty has no BIDI support; RTL words render reversed by default |
| `symbol_map` | unset | Map characters/codepoints to specific fonts (nerd font glyphs etc.) |
| `modify_font` | unset | Modify font properties (e.g. baseline, underline position) |
| `font_features` | unset | OpenType feature settings per font |

`[man kitty.conf(5) Fonts]` The `choose_fonts` kitten
(`kitty +kitten choose_fonts`) offers a preview UI for picking fonts.
`[help kitty +kitten]`

### Text cursor customization

| Option | Default | Notes |
|---|---|---|
| `cursor` | `#cccccc` | Cursor color; `none` renders reverse-video (cell text color over cell background). A program setting the cursor color takes precedence |
| `cursor_text_color` | `#111111` | Text color under the cursor; `background` = cell background; ignored when `cursor = none` |
| `cursor_shape` | `block` | `block`/`beam`/`underline`; applications can override; config reload applies only if not set by a program |
| `cursor_blink_interval` | `-1` | Seconds; `0` disables blinking; negative = system default; animated easing supported (`0.5 ease-in-out`) |
| `cursor_trail` | `0` | Milliseconds a cursor must rest before the trail animation triggers; `> 0` enables. Styles via `custom_shaders` (cursor-trail-blaze, -motion-blur, -railgun, -torpedo, -pixiedust) |
| `cursor_trail_decay` | `0.1 0.4` | Trail animation speed |

Man warning (applies to `cursor`, `cursor_text_color`): themes set
these values, so an override must come *after* the theme include line.
`[man kitty.conf(5) Text cursor customization]` The repo sets
`cursor_trail 3` and lets matugen own the cursor colors.
`[repo kitty.conf:17; templates/kitty.conf]`

### Scrollback

| Option | Default | Notes |
|---|---|---|
| `scrollback_lines` | `2000` | Lines of history kept in memory |
| `shell_integration` | `enabled` | Enables prompt marks, super-shift-enter editing, etc. |
| `scroll_to_prompt` | args `-1`, `0` | Action-style option: jump N prompts (negative = up), show M lines above the target; requires working shell integration |

`[man kitty.conf(5) Scrollback]` `ctrl+shift+h` browses the whole
scrollback in a pager (`less` by default), `ctrl+shift+/` searches it,
`ctrl+shift+g` shows the last command's output. `[man kitty(1)
Tabs and windows Scrolling]`

### Mouse

| Option | Default | Notes |
|---|---|---|
| `mouse_hide_wait` | `3.0` | Hide the cursor after N seconds of no mouse movement |
| `detect_urls` | `yes` | Detect URLs for mouse-over/click opening |
| `url_color` | `#0087bd` | URL highlight color |
| `url_style` | `curly` | `curly`/`straight`/`double` underline style |
| `copy_on_select` | `no` | Copy selection to clipboard or a private buffer on select |
| `clipboard_control` | `write-clipboard write-primary read-clipboard-ask read-primary-ask` | What programs inside kitty may read/write from the clipboard |

`[man kitty.conf(5) Mouse]` Mouse buttons are configurable via
`mouse_map button-name event-type modes action` (buttons: `left`,
`middle`, `right`, `b1`-`b8`, `wheel_*`, with modifiers like
`ctrl+shift+left`; event types `press`/`release`; full action list in
the man). `[man kitty.conf(5) Mouse actions]`

### Terminal bell

| Option | Default | Notes |
|---|---|---|
| `enable_audio_bell` | `yes` | Play the bell sound |
| `visual_bell_duration` | `0.0` | Seconds of visual (background color) bell flash |
| `bell_on_tab` | `"🔔 "` | Text/symbol shown on the tab when a window in the tab rings |

`[man kitty.conf(5) Terminal bell]`

### Window layout

| Option | Default | Notes |
|---|---|---|
| `remember_window_size` | `yes` | Remember OS window size/maximize state across instances; when yes, `initial_window_*` only apply on first run |
| `initial_window_width`, `initial_window_height` | `640`, `400` | Pixels, or cells with a `c` suffix (fractional scaling on Wayland is compositor-dependent) |
| `remember_window_position` | `no` | Never works on Wayland; placement is the WM's job |
| `window_padding_width` | `0` | Padding between text and window border |
| `window_margin_width` | `0` | Margin around the text area |
| `single_window_margin_width` | `-1` | `-1` falls back to `window_margin_width` |
| `hide_window_decorations` | `no` | `yes`/`titlebar-only`/... hide title bar/borders (compositor support varies) |
| `placement_strategy` | `center` | Where new windows are placed within the OS window |
| `resize_in_steps` | `no` | Resize in OS window steps (pixel accuracy otherwise) |
| `background_opacity` | `1.0` | 0-1; only affects cells using the default background color; performance cost below 1.0; `dynamic_background_opacity` (off by default) allows runtime changes |
| `background_blur` | `0` | Positive = blur behind transparent windows; needs `background_opacity < 1`; macOS + Wayland (compositor background-blur extension) only; > 64 causes artifacts/perf issues |
| `active_border_color` | `#00ff00` | Active window border; `none` disables |
| `inactive_border_color` | `#cccccc` | Inactive window border |
| `window_border_width` | `0.5pt` | Border width |
| `draw_minimal_borders` | `yes` | Thinner borders between windows in a layout |
| `confirm_os_window_close` | `-1` | Ask for confirmation when closing an OS window/tab with at least N windows |
| `close_on_child_death` | `no` | Close the window when the child exits; `no` keeps it open while other processes write to the terminal |

`[man kitty.conf(5) Window layout; man kitty.conf(5) Advanced]` The
repo sets `initial_window_width/height 800/600`,
`window_padding_width 8`, `background_opacity 0.9`,
`background_blur 1`; it does not touch `remember_window_size`
(default yes, so Hyprland/remembered size can override the initial
size). `[repo kitty.conf:9-14; man kitty.conf(5)]`

### Tab bar

| Option | Default | Notes |
|---|---|---|
| `tab_bar_edge` | `bottom` | `top`/`bottom` |
| `tab_bar_style` | `fade` | `fade`/`slant`/`separator`/`powerline`/`custom` (Python `draw_tab` in `tab_bar.py`)/`hidden` |
| `tab_bar_min_tabs` | `2` | Hide the bar below this many tabs |
| `active_tab_foreground`, `active_tab_background` | `#000`, `#eee` | Active tab colors |
| `active_tab_font_style` | `bold-italic` | |
| `inactive_tab_foreground`, `inactive_tab_background` | `#444`, `#999` | Inactive tab colors |
| `inactive_tab_font_style` | `normal` | |
| `tab_separator` | unset | Separator text for `separator`/`powerline` styles |
| `tab_title_template` | unset | Template for tab titles |

`[man kitty.conf(5) Tab bar]` The matugen template sets the active/
inactive tab colors (primary/on_primary family).
`[repo templates/kitty.conf]`

### Color scheme

| Option | Default | Notes |
|---|---|---|
| `foreground`, `background` | `#dddddd`, `#000000` | |
| `selection_foreground`, `selection_background` | `#000000`, `#fffacd` | Both `none` = reverse-video selection; programs can override |
| `color0`..`color15` | fixed palette | 8 basic colors, dull + bright (e.g. `color0 #000000`/`color8 #767676`, `color1 #cc0403`/`color9 #f2201f`, `color7 #dddddd`/`color15 #ffffff`); names `black`/`red`/... also accepted |
| `color16`..`color255` | not documented per-color in the man | "You can set the remaining 240 colors as color16 to color255" |
| `palette_generate` | `fixed` | `fixed` keeps the historic 256-color values for unset entries; `semantic` derives them from the first 16 colors |
| `mark1_foreground`/`mark1_background` | `black`/`#98d3cb` | Mark type 1 (light steel blue) |
| `mark2_foreground`/`mark2_background` | `black`/`#f2dcd3` | Mark type 2 (beige) |
| `mark3_foreground`/`mark3_background` | `black`/`#f274bc` | Mark type 3 (violet) |

Wide-gamut formats (OKLCH, CIE LAB) are accepted anywhere a color
value is. `[man kitty.conf(5) Color scheme, The color table, Wide
gamut color formats]`

### Advanced (selected)

| Option | Default | Notes |
|---|---|---|
| `shell` | `.` | `.` = use `$SHELL`, else the user's default shell; env vars expand in the value |
| `term` | `xterm-kitty` | Changing it breaks many programs |
| `allow_remote_control` | `no` | See Remote control below |
| `auto_reload_config` | `0.1` | Seconds; config reload debounce |
| `env` | unset | Set/unset env vars for all children; `read_from_shell` reads vars from the login shell; recursive expansion (`env VAR2=${HOME}/${VAR1}/b`) |
| `watcher` | unset | Watch a file and reload the config when it changes (replaces the deprecated `--watcher` CLI flag) |
| `startup_session` | unset | Session file loaded at startup (see `kitty --session`) |

`[man kitty.conf(5) Advanced]`

### Keyboard shortcuts (kitty-internal)

All `ctrl+shift+*` defaults are customizable with `map` and can be
changed globally with `kitty_mod`. Highlights (full tables in
kitty(1) "Tabs and windows"):

| Area | Keys |
|---|---|
| Scroll | `ctrl+shift+up`/`down` (line), `ctrl+shift+page_up`/`page_down`, `ctrl+shift+home`/`end`, `ctrl+shift+z`/`x` (prev/next prompt), `ctrl+shift+h` (pager), `ctrl+shift+g` (last command output), `ctrl+shift+/` (search) |
| Tabs | `ctrl+shift+t` (new), `ctrl+shift+q` (close), `ctrl+shift+right`/`left` (next/prev), `ctrl+shift+.`/`,` (move tab), `ctrl+shift+alt+t` (tab title) |
| Windows | `ctrl+shift+enter` (new window), `ctrl+shift+n` (new OS window), `ctrl+shift+w` (close), `ctrl+shift+r` (resize), ``ctrl+shift+[``/``ctrl+shift+]`` (prev/next), `ctrl+shift+f`/`b` (move), ``ctrl+shift+` `` (to top), `ctrl+shift+f7`/`f8` (visual focus/swap) |
| Layout | `ctrl+shift+l` (next layout) |
| Config | `ctrl+shift+f2` (edit config), `ctrl+shift+f5` (reload), `ctrl+shift+f6` (show config) |

`[man kitty(1) Tabs and windows, Other keyboard shortcuts; man
kitty.conf(5) Keyboard shortcuts]`

## Window identity: class, instance, window rules

- `--class`/`--app-id` (default `kitty`): on Wayland it sets the
  application id; on X11 the class part of WM_CLASS. `--os-window-tag`/
  `--name` sets the Wayland window tag / X11 WM_CLASS name part and
  defaults to the `--class` value. `[man kitty(1); help]`
- `-T`/`--title` fixes the OS window title (see CLI table).
  `[man kitty(1)]`
- `--single-instance` + `--instance-group` group instances so new
  invocations join an existing one instead of spawning a process.
  `[man kitty(1)]`
- Inside kitty, children see `KITTY_WINDOW_ID` (integer window id,
  usable with remote control) and `KITTY_PID` (send SIGUSR1 to
  reload). `[upstream docs glossary]`
- Hyprland window rules match kitty by class: the repo floats any
  window with class `^dotfiles-control-center$` (centered, 860x560) —
  the class every repo caller passes via `--class
  dotfiles-control-center`. `[repo hyprland.lua:455-461; repo
  autostart.sh:97; repo dotfiles-control-center:301]` Match-prop
  semantics (`class`, `initial_class`, RegEx) are in `hyprland.md`.
- Waybar rewrites the focused-window title: initialTitle `kitty`
  displays as `Terminal`. `[repo waybar config.jsonc:80-90]`

## Environment variables

Variables that influence kitty behavior (selected; full list in the
upstream glossary):

| Var | Effect |
|---|---|
| `KITTY_CONFIG_DIRECTORY` | Override the config dir (default `~/.config/kitty`) |
| `KITTY_CACHE_DIRECTORY` | Cache dir (default `~/.cache/kitty`) |
| `KITTY_RUNTIME_DIRECTORY` | Runtime files (sockets); defaults: `XDG_RUNTIME_DIR`, else `/run/user/<uid>`, else the `run` dir inside the cache dir |
| `KITTY_WAYLAND_DETECT_MODIFIERS` | Non-empty: autodiscover XKB modifiers under Wayland (non-standard modifiers like hyper) |
| `KITTY_RC_PASSWORD` | Pass phrase for `kitten @` with `remote_control_password` |
| `KITTY_SIMD` | `128`/`256`/`512` force SIMD width; other values disable SIMD; overrides CPU detection (SIGILL risk) |
| `KITTY_DEVELOP_FROM` | Load Python code from a source tree (binary builds only) |

Variables kitty sets for child programs (selected):

| Var | Value |
|---|---|
| `TERM` | `xterm-kitty` (unless `term` changed) |
| `TERMINFO` | Path to kitty's terminfo (or base64-encoded database) |
| `KITTY_WINDOW_ID` | Integer id of the kitty window (remote control `--match id:`) |
| `KITTY_PID` | PID of the kitty process (SIGUSR1 = reload config) |
| `KITTY_PUBLIC_KEY` | Public key for encrypted remote control (`protocol:key data`) |
| `KITTY_LISTEN_ON` | Socket address when remote control listens on a socket (no `--to` needed) |
| `KITTY_INSTALLATION_DIR` | Installation directory |
| `KITTY_COMMON_OPTS` | Common option values passed to kittens |
| `KITTY_PIPE_DATA` | Screen layout data for `launch --stdin-source` piping |
| `KITTY_CHILD_CMDLINE` | Child command line when `command_on_bell` fires |
| `KITTY_SHELL_INTEGRATION` | Set when shell integration is active (removed by the scripts) |
| `KITTY_SI_RUN_COMMAND_AT_STARTUP` | Expression shell integration evals after shell start (set via `launch --env`) |
| `KITTY_HOLD` | `1` when running a shell because of `--hold` |
| `KITTY_OS` | `linux`/`macos`/`bsd`, for `include` in kitty.conf |
| `COLORTERM` | `truecolor` |
| `PATH` | kitty prepends its own directory |

`[upstream docs glossary (fetched 2026-12-17); man kitty.conf(5)]`

## Remote control (`kitty @` / `kitten @`)

`kitty @` and `kitten @` are the same tool; with no sub-command it
starts an interactive control shell. `[help kitty @; upstream docs
remote-control]`

- Gate: `allow_remote_control` (default `no`). Values: `yes` (accept
  everything), `no` (disabled), `password` (TTY + socket requests
  need a password), `socket` (socket accepted, TTY needs password),
  `socket-only` (socket accepted, TTY denied). `[man
  kitty.conf(5) allow_remote_control]`
- `listen_on` (default `none`): `unix:/path`, `unix:@abstract`
  (Linux), `tcp:localhost:PORT` (random port always). `{kitty_pid}`
  is substituted, otherwise the PID is appended with a hyphen.
  Ignored unless `allow_remote_control` is `yes`/`socket`/
  `socket-only`. Changing it via config reload is not supported.
  `[man kitty.conf(5) listen_on]`
- Example socket setup: `kitty -o allow_remote_control=yes
  --listen-on unix:/tmp/mykitty`, then
  `kitten @ --to unix:/tmp/mykitty ls`. `[upstream docs
  remote-control "Remote control via a socket"]`
- Address resolution for `kitten @`: `--to`, else `KITTY_LISTEN_ON`
  (set in children when a socket is used), else the controlling
  terminal — so commands run inside a kitty window work without any
  socket when `allow_remote_control` permits. `[help kitten @
  --to; upstream docs glossary KITTY_LISTEN_ON]`
- Passwords: `remote_control_password "passphrase" <actions...>`
  (repeatable; actions may be globs like `set-tab-*`; empty password
  = actions allowed without a password; a path to a Python module
  providing `is_cmd_allowed` gives fine-grained checks). Client side:
  `--password`, `--password-file` (default `rc-pass` in the config
  dir), `--password-env` (default `KITTY_RC_PASSWORD`). When a client
  presents a password that is not configured, kitty asks the user for
  permission. `[man
  kitty.conf(5) remote_control_password; help kitten @]`
- Keymap escape hatch: `map f1 remote_control <command>` runs one RC
  command without enabling remote control; `remote_control_script`
  does the same for scripts. `[man kitty.conf(5) remote_control,
  remote_control_script]`
- Commands (from `kitty @ --help`, 0.51.1): `action`, `close-tab`,
  `close-window`, `create-marker`, `detach-tab`, `detach-window`,
  `disable-ligatures`, `env`, `focus-tab`, `focus-window`,
  `get-colors`, `get-text`, `goto-layout`, `kitten`,
  `last-used-layout`, `launch`, `load-config`, `ls`, `new-window`,
  `remove-marker`, `resize-os-window`, `resize-window`,
  `resize-window-edge`, `run`, `screenshot`, `scroll-window`,
  `select-window`, `send-key`, `send-text`, `set-background-image`,
  `set-background-opacity`, `set-colors`, `set-enabled-layouts`,
  `set-font-size`, `set-os-window-title`, `set-spacing`,
  `set-tab-color`, `set-tab-title`, `set-user-vars`,
  `set-window-logo`, `set-window-title`, `signal-child`. Per-command
  help: `kitten @ <command> -h`.
- `--match` selectors use `field:query` expressions combined with
  `and`/`or`/`not`/parens. Window fields: `id`, `title`, `pid`,
  `cwd`, `cmdline`, `num`, `env`, `var`, `state`, `neighbor`,
  `session`, `recent` (numeric fields: `id`, `pid`, `num`, `recent`;
  `-1` = most recent; `state` values: `active`, `focused`,
  `needs_attention`, `parent_active`, `parent_focused`,
  `focused_os_window`, `self`, `overlay_parent`; `all` = everything).
  Tab fields add `index`, `window_id`, `window_title`. `kitten @ ls`
  prints the OS window/tab/window tree as JSON with ids, titles,
  cwd, pid, cmdline. `[upstream docs remote-control "Matching
  windows and tabs"]`
- The repo does not use remote control anywhere: the only kitty
  integration hook is the matugen `post_hook = 'pkill -SIGUSR1
  kitty'` config reload. `[repo grep 2026-12-17]`

## Kittens

Kittens are small helper programs shipped with kitty, run as
`kitty +kitten <name>` (or `kitten <name>`). The installed 0.51.1
lists 24: `[help kitty +kitten | 0.51.1 | 2026-12-17]`

| Kitten | Purpose |
|---|---|
| `ask` | Ask the user a question from a script (UI backend auto-selected) |
| `broadcast` | Send input to multiple kitty windows at once |
| `choose_files` | Fast file/directory picker (fzf-like, GPU UI) |
| `choose_fonts` | Font picker with previews, variable fonts, font features |
| `clipboard` | Copy/paste to the system clipboard from scripts |
| `command_palette` | Searchable palette of kitty actions (configurable) |
| `desktop_ui` | Use terminal programs as Linux desktop components (dialogs etc.) |
| `diff` | Side-by-side diff of files/directories, including `ssh:host:path` |
| `dnd` | Drag and drop for terminal programs |
| `hints` | Select text on screen with the keyboard (URLs by default, custom matchers/actions) |
| `hyperlinked_grep` | Grep with hyperlinks into a pager |
| `icat` | Display images in the terminal (kitty graphics protocol) |
| `notify` | Send desktop notifications from scripts |
| `panel` | GPU-accelerated dock panel on the desktop (controllable via remote control) |
| `pager` | Less-like pager for kitty output |
| `quick_access_terminal` | Quake-like drop-down terminal |
| `query_terminal` | Query terminal state (size, colors, etc.) from scripts |
| `remote_file` | Edit files on a remote machine locally |
| `resize_window` | Resize kitty windows to match content |
| `show_key` | Show the key sequence pressed (for mapping) |
| `ssh` | SSH with automatic terminfo bootstrap and askpass integration |
| `themes` | Change the kitty color theme (interactive or by name) |
| `transfer` | File transfer over a TTY connection (rsync-like delta mode) |
| `unicode_input` | Unicode character picker/input |

`[help kitty +kitten <name> --help spot checks; upstream docs
kittens index]`

`kitty +<name>` entry points (no `kitten` wrapper): `icat`,
`list-fonts`, `hold`, `complete`, `runpy`, `launch`, `open`, `kitten`,
`shebang`. `[host kitty +list-kittens error output | 0.51.1 |
2026-12-17]` (there is no `list-kittens` entry point; the list comes
from bare `kitty +kitten`).

The repo invokes no kittens. `[repo grep 2026-12-17]`

## Repo usage

- Packages: `kitty` (catalog: Terminal/main,
  `packages/catalog.tsv:245`). `modules/kitty/module.conf`:
  `PACKAGES=(kitty)`, no services, no requires. `[repo]`
- Config: `modules/kitty/.config/kitty/kitty.conf` is stowed to
  `~/.config/kitty/kitty.conf`. Contents: `font_family JetBrainsMono
  Nerd Font`, `font_size 13.0`, `initial_window_width 800`,
  `initial_window_height 600`, `window_padding_width 8`,
  `background_opacity 0.9`, `background_blur 1`, `cursor_trail 3`,
  `color16 #FFA066`, `color17 #FF5D62`, then
  `include themes/Matugen.conf` last. Deviations from man defaults:
  font_family (monospace -> JetBrainsMono Nerd Font), font_size
  (11.0 -> 13.0), initial window (640x400 -> 800x600),
  window_padding_width (0 -> 8), background_opacity (1.0 -> 0.9),
  background_blur (0 -> 1), cursor_trail (0 -> 3), color16/17 set
  explicitly. `[repo kitty.conf; man kitty.conf(5) defaults]`
- color16/17 exist because the matugen palette skips them: the
  template covers color0-15, color232-240, color243-245, color248-255
  (kitty.conf comment); the man documents no per-color defaults for
  16-255. The include stays last so generated colors win over the
  hand-set ones above it. `[repo kitty.conf:19-25; templates/kitty.conf]`
- Color pipeline: `modules/matugen/.config/matugen/templates/kitty.conf`
  (stowed) renders to `~/.config/kitty/themes/Matugen.conf` via
  `[templates.kitty]` in `config.toml.in` (input
  `~/.config/matugen/templates/kitty.conf`, output
  `~/.config/kitty/themes/Matugen.conf`, `post_hook = 'pkill -SIGUSR1
  kitty'`). The rendered file is generated output: gitignored by the
  `modules/kitty/.config/kitty/themes/Matugen.conf` pattern and listed in
  `lib/secrets.sh` (`is_generated_output_path`); the repo ships no
  `themes/` directory. Template sets background/foreground/
  cursor/cursor_text_color, selection, url_color, color0-15,
  color232-240/243-245/248-255, active/inactive tab colors,
  active/inactive border colors, mark1-3 colors (matugen surface/
  primary/secondary/tertiary/error families). `[repo config.toml.in:25-28;
  templates/kitty.conf; .gitignore Matugen.conf pattern;
  lib/secrets.sh is_generated_output_path]`
- Callers (all use the `--class dotfiles-control-center -e bash -lc`
  form; the `-e` shim, see above):

| Caller | Command |
|---|---|
| `autostart.sh` `run_in_terminal_wait` | `kitty --class dotfiles-control-center -e bash -lc "cd $workdir && $command"` (fzf add/remove flows; blocks until closed; `x-terminal-emulator` fallback, else notify) |
| `dotfiles-control-center` `run_terminal` | same form with `cd ... && $command`; `--hold` mode appends `[exit N] Press any key to close.` + `read -rsn1`; `x-terminal-emulator` fallback |
| `dotfiles-control-center` versions panel | `kitty --version \| awk '{print $2}'` -> "Terminal · kitty 0.51.1" |
| waybar `custom/units` | on-click `kitty --class dotfiles-control-center -e bash -lc 'systemctl --failed; read -rsn1'` |
| `lazydocker.desktop` | `Exec=kitty --class dotfiles-control-center -e lazydocker` |

`[repo autostart.sh:93-103; dotfiles-control-center:287-307,441,452;
waybar config.jsonc:164; lazydocker.desktop]`

- Window rule: every `dotfiles-control-center` window floats, centers
  and sizes 860x560 so fzf/package tools do not take over a workspace
  (`hyprland.lua` rule `dotfiles-control-center-float`, class regex
  `^dotfiles-control-center$`). `[repo hyprland.lua:455-461]`
- Terminal binding: `hyprland.lua` `local terminal = "kitty"` bound
  to `mainMod + T`; `local procsmng = "kitty btop"` bound to
  `mainMod + SHIFT + Escape`. `[repo hyprland.lua:43,51,129,131]`
- `TERMINAL=kitty` exported session-wide (`modules/uwsm/env.common:21`)
  for XDG desktop integration; the installer renders
  `kdeglobals` with `TerminalApplication=kitty`,
  `TerminalService=kitty.desktop` (`selected_terminal` prefers kitty
  when the module is selected or the binary exists; fallbacks foot,
  ghostty, alacritty, wezterm). `[repo env.common; lib/install.sh:253-276,518-522;
  modules/theming/.config/kdeglobals.in:9-10]`
- `binds-cheatsheet.sh` parses `local terminal = "kitty"` from
  hyprland.lua's `[VAR]` section to label the terminal keybind.
  `[repo binds-cheatsheet.sh:90-95]`
- Waybar window rewrite: initialTitle `kitty` -> `Terminal` (see
  Window identity). `[repo waybar config.jsonc:80-90]`
- Tests: `tests/binds.sh:113` expects the `mainMod + T` -> `kitty`
  bind; `tests/binds-broken.sh:75` checks kitty is on PATH for bind
  validation; `tests/lua-binds.sh:122` checks a host input.lua
  terminal command; `tests/mouse-sensitivity.sh` manipulates the
  `local terminal = "kitty"` line; `tests/hypr-float-titlebar.sh`
  uses `class: kitty` fixtures. `[repo grep 2026-12-17]`

## Disagreements and gotchas

Installed version wins on every item; sources checked 2026-12-17.

- **`-e` is undocumented and ignored**: the CLI spec has
  `--execute -e` (bool-set, empty description), absent from `--help`
  and kitty(1); since 0.9.1 it is ignored so xterm-style callers keep
  working. The repo's `kitty ... -e bash -lc ...` invocations rely on
  this. `[source simple_cli_definitions.py; changelog 0.9.1; help;
  man kitty(1)]`
- **`--hold` leaves at the configured shell prompt**: with `-e` one-shot
  commands the held window shows the user shell (`$SHELL`), here fish, whose
  interactive autostart (fastfetch via config.fish) covers the command
  output; callers that must show a finished command therefore append the
  run_terminal tail (`[exit N] Press any key to close.` + `read -rsn1`)
  instead of `--hold` alone. `[man kitty(1) --hold; repo
  dotfiles-control-center run_terminal | 0.51.1 | 2026-12-23]`
- **`kitty +list-kittens` does not exist**: the `+` entry points are
  `icat, list-fonts, hold, complete, runpy, launch, open, kitten,
  shebang`; the kitten list comes from bare `kitty +kitten`.
  `[host error output | 0.51.1 | 2026-12-17]`
- **`remember_window_size` defaults to `yes`**: with it on,
  `initial_window_width/height` apply only when nothing was
  remembered; the repo sets 800x600 but does not disable remembering,
  so the first-run size is not guaranteed on later starts.
  `[man kitty.conf(5) Window layout; repo kitty.conf]`
- **`background_blur` needs compositor support**: only macOS and
  Wayland with the background-blur extension; has no effect unless
  `background_opacity < 1`; high values (> 64) cause artifacts/perf
  issues. Hyprland support for the blur extension is compositor-side,
  not kitty-side. `[man kitty.conf(5) background_blur]`
- **`background_opacity` only affects cells using the default
  background color** (vim status bars, powerline prompts stay
  opaque); values below 1.0 are a performance hit; runtime changes
  need `dynamic_background_opacity` (off by default) in the original
  config. `[man kitty.conf(5) background_opacity]`
- **Theme files override cursor colors**: man warns themes set
  `cursor`/`cursor_text_color`, so overrides must come after the
  include; the repo keeps its hand-set colors (`color16/17`) above
  the include and relies on the matugen template not touching them.
  `[man kitty.conf(5) Text cursor customization; repo kitty.conf:19-25]`
- **`listen_on` cannot change on config reload**: setting it in
  kitty.conf and reloading does not open the socket; it applies at
  startup (or via `--listen-on`). `[man kitty.conf(5) listen_on]`
- **`--position` never works on Wayland**; placement is the
  compositor's job (`remember_window_position` likewise).
  `[man kitty.conf(5); man kitty(1)]`
- **`--grab-keyboard` on Wayland** works only if the compositor
  implements the keyboard-shortcuts-inhibit protocol. `[man
  kitty(1)]`
- **Remote control is off by default** (`allow_remote_control no`);
  enabling it lets other programs read window contents and inject
  text, so the repo leaves it off (no caller uses `kitty @`).
  `[man kitty.conf(5); repo grep 2026-12-17]`
- **`-c NONE` also disables auto-loaded files** (`*-theme.auto.conf`
  etc.), not just kitty.conf. `[man kitty(1)]`
- **Man page color table stops at color0-15 pairs**: no per-color
  defaults are documented for color16-255 ("You can set the remaining
  240 colors as color16 to color255"), so the repo's color16/17 have
  no documented default to compare against. `[man kitty.conf(5) The
  color table]`
- **Sandbox kitty runs fail at display connect, not at option
  parse**: `kitty -e true` in ai-box (no GPU/display) hangs retrying
  the connection; option errors (`Unknown flag: ...`) appear
  immediately, which is what the `-e` verification relied on.
  `[sandbox 2026-12-17]`
