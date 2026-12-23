# Rofi reference

Verified 2026-12-17 against the installed **rofi 2.1.2-1**
(`pacman -Q rofi`). `rofi -v` prints `Version: 2.1.2-dirty` — the
upstream-embedded version string carries a dirty marker; the pacman
version wins per `INDEX.md` and the disagreement is noted here.
`rofi -info` reports the **wayland** backend selected (xcb also
compiled in) and detects modes `window, run, ssh, drun, combi, keys,
filebrowser, recursivebrowser`.

Sources, by trust order when they disagree:

- **man**: the installed man pages — `man rofi(1)`, `rofi-theme(5)`,
  `rofi-dmenu(5)`, `rofi-keys(5)` (files dated 2026-11-29; the pages
  carry no header dates).
- **help**: `rofi -h` output, plus `rofi -info`, `rofi -dump-config`,
  `rofi -list-keybindings`, `rofi -rasi-validate` runs.
- **upstream**: https://github.com/davatorium/rofi — its wiki says it
  is unmaintained (last edit 2024-11-24) and points to
  https://davatorium.github.io/rofi/ as the up-to-date docs. No wiki
  fact is used here; the installed man pages are authoritative.
- **repo**: `modules/rofi/` (config.rasi, launcher.rasi, powermenu.rasi,
  powermenu.sh, clipboard-menu.sh, dunst-history.sh),
  `modules/control-center/` (control-center.rasi,
  dotfiles-control-center), callers (`hyprland.lua`, `autostart.sh`,
  `binds-cheatsheet.sh`, `hypr-float-window.sh`, `record.sh`,
  `dotfiles-monitor-layout.sh`), `modules/matugen/.config/matugen/templates/rofi.rasi`,
  `tests/control-center-rofi.sh`, `tests/binds.sh`.
- **139**: headless checks run for task 139
  (`.tasks/unverified/139-rofi-reference.md`), 2026-12-17.

Stamp format: `[version | date | source]`, see `INDEX.md`.

## Modes and invocation

- Three entry points: `rofi -show <mode>`, `rofi -dmenu` (script
  integration, below), `rofi -e "msg"` (message dialog; multi-line
  allowed; `-e -` reads the message from stdin). `[man rofi(1)]`
- Modes: `window` (window switcher), `windowcd` (current desktop
  only), `run` ($PATH executables), `drun` (desktop files), `ssh`,
  `keys` (searchable keybinding list), `script` (custom, see
  `rofi-script(5)`), `combi` (merged list), `filebrowser`,
  `recursivebrowser`. `[man rofi(1) "Available Modes"]`
- Default enabled modes: `window,drun,run,ssh`. `[help | 2.1.2-1]`
- `-modes m1,m2,...` sets the ordered mode list; modes switch at
  runtime with `kb-mode-next` (Ctrl+Tab). Custom script modes:
  `-modes "name:script.sh"` (name may contain spaces; `#` can replace
  `,` as separator for i3-style exec). `[man rofi(1)]`
- `combi`: `-combi-modes` (default `window,run`) picks the merged
  modes; a `!bang` prefix in the query filters to modes matching the
  bang (e.g. `!w` → window modes); `-combi-display-format`
  (`{mode} {text}`) formats rows. `[man rofi(1)]`
- Mode-specific keybinding behavior `[man rofi(1)]`:
  - window: `kb-delete-entry` (Shift+Delete) closes the selected
    window; `kb-accept-alt` (Shift+Enter) runs `-window-command`;
    Ctrl+Enter or no match launches the typed input.
  - run/drun: Shift+Delete removes the entry from history;
    Ctrl+Enter runs the typed text as a command (`-run-command`);
    Shift+Enter runs it in a terminal (`-run-shell-command`);
    Ctrl+L (`kb-mode-complete`) opens the file browser to pass a file
    argument.
- `rofi` is meant to stay standalone; scripts integrate through
  dmenu mode, not by parsing `-show` output. `[man rofi(1) USAGE]`

## dmenu mode (script integration)

- `rofi -dmenu` reads newline-separated entries from stdin (or
  `-input file`), shows them, prints the selected row to stdout.
  `[man rofi-dmenu(5)]`
- Drop-in dmenu: if argv[0] is `dmenu` (symlink), rofi starts in
  dmenu mode. Not 100% dmenu-compatible: basic flags are obeyed,
  theme-related flags are not. `[man rofi-dmenu(5)]`
- Return values: `0` row selected, `1` user cancelled, `10-28` row
  accepted by a custom keybinding. `[man rofi-dmenu(5)]` Repo scripts
  rely on cancel being non-zero (`... | rofi -dmenu ... || exit 0`).
  `[repo]`
- Flags `[man rofi-dmenu(5)]`:
  - `-p <prompt>` (default `dmenu`), `-mesg <str>` (message line
    under the entry, Pango markup), `-l <n>` (max lines before
    scrolling, default 15), `-i` (case-insensitive).
  - `-only-match` (must return a selection), `-no-custom` (no custom
    entry), `-select <str>` (preselect first match), `-password`
    (masks input — *not secure*), `-multi-select` with
    `-ballot-selected-str` (☑) / `-ballot-unselected-str` (☐).
  - `-sep <char>` (default `\n`), `-format <fmt>`: `s` selected
    string (default), `i` 0-based index, `d` 1-based index, `q` quoted
    string, `p` markup-stripped, `f`/`F` filter/filter quoted.
  - `-a`/`-u <list>`: active/urgent rows, python-style indices and
    ranges (`5`, `-3:`, `7:11`, `2,0,-9`).
  - `-markup-rows` (input rows are Pango markup), `-dump` (print the
    filtered list and quit — works headless, verified `[139]`),
    `-sync` (read all stdin before showing; original dmenu
    behavior), `-window-title <str>`, `-w <windowid>` (X11 only),
    `-keep-right`, `-display-columns` + `-display-column-separator`,
    `-ellipsize-mode start|middle|end` (default `end`).
- Per-row options use the `rofi-script(5)` input syntax.
  `[man rofi-dmenu(5)]`

## Matching, filtering, sorting

- `-matching <method>`: `normal` (default, substring), `regex`,
  `glob`, `fuzzy`, `prefix`; a comma-separated list enables
  runtime cycling via `kb-matcher-up`/`kb-matcher-down`
  (Super+equal / Super+minus). Glob matching may be slow on large
  lists. `[man rofi(1)]`
- `-tokenize` (default true) splits the query into words matched
  separately; `-matching-negate-char` (default `-`) negates a query
  term. `[help]`
- Case: `-case-sensitive`, `-case-smart` (vim smartcase); toggle at
  runtime with `grave`. `[man rofi(1)]`
- Sorting: `-[no-]sort` (default false), `-sorting-method`
  `normal`/levenshtein (default), `fzf`, `fzf-v2` (fzf's
  Fuzzy-MatchV2 port; prefers contiguous matches and word-boundary /
  camelCase starts). Toggle with Alt+grave. The top-right indicator
  icon shows case/sort state (`` ` `` insensitive+unsorted … `±`
  both on). `[man rofi(1)]`
- `-normalize-match` strips accents before matching (disables match
  highlighting). `[man rofi(1)]`
- `-filter <str>` presets the input; `-auto-select` selects the last
  remaining entry; `-selected-row <n>`; `-refilter-timeout-limit`
  (default 300 ms) switches to delayed filtering when filtering is
  slow. `[man rofi(1)]`

## drun, run, window, ssh details

- drun matches Desktop Entry fields `-drun-match-fields` (default
  `name,generic,exec,categories,keywords`); `-drun-categories` /
  `-drun-exclude-categories` filter by category;
  `-drun-display-format` formats rows (Pango markup allowed; only
  fields enabled in `-drun-match-fields` are usable);
  `-drun-show-actions` lists desktop actions. `[man rofi(1)]`
- drun launches via GIO by default and sets `DESKTOP_ENTRY_ID`,
  `DESKTOP_ENTRY_PATH`, `DESKTOP_ENTRY_NAME`, `DESKTOP_ENTRY_NAME_L`,
  `DESKTOP_ENTRY_GENERICNAME_L`; on GIO failure (or when disabled) it
  falls back to the run-mode launch settings. Invalid desktop files
  are discarded (see `rofi-debugging(5)`). `[man rofi(1)]`
- `-drun-use-desktop-cache` / `-drun-reload-desktop-cache` cache
  desktop file content; `-drun-url-launcher` (default `xdg-open`)
  opens Link-type entries. `[man rofi(1)]`
- run: `-run-command` (default `{cmd}`), `-run-shell-command`
  (default `{terminal} -e {cmd}`), `-run-list-command` (extra
  targets). `[man rofi(1)]`
- window: `-window-format` (default `{w} {c} {t}`; fields `w` desktop
  name, `t` title, `n` name, `r` role, `c` class, `{field[:len]}`
  truncation); `-window-match-fields` (X11: title, class, role,
  name, desktop; **Wayland: only `title`, `app-id`, `class`**);
  `-window-thumbnail`; theme-level `window { close-on-delete, hide-active-window, prefer-icon-theme }`. `[man rofi(1)]`
- `-window-command` (default `wmctrl -i -R {window}`) runs on
  Shift+Enter. Under Wayland `{window}` is a compositor-specific
  "stable identifier" (ext-foreign-toplevel-list), not an X window
  id. `[man rofi(1) PATTERN]`
- ssh: hosts from the ssh config; `-parse-known-hosts` (default
  true), `-parse-hosts` (default false, /etc/hosts), `-ssh-client`
  (default `ssh`), `-ssh-command` (man: `{terminal} -e {ssh-client}
  {host}`; the installed `-h` prints the default with `[-p {port}]`
  appended — runtime wins). `[man rofi(1); help | 2.1.2-1]`
- PATTERN placeholders in command options: `{host}`, `{terminal}`,
  `{ssh-client}`, `{cmd}`, `{window}`; unset keys are removed, and
  `[...{key}...]` blocks are removed entirely when the key is unset
  (e.g. `{ssh-client} [-p {port}] {host}`). `[man rofi(1)]`
- History (run/ssh): `-[no-]disable-history`, `-max-history-size`
  (default 25; too high causes slowdowns), `-cache-dir`; per-entry-box
  history via theme `entry { max-history: N; }` stored as
  `rofi-entry-history.txt` in the cache dir. `[man rofi(1)]`

## Theme system (rasi format)

- File format `rasi` ("rofi advanced style information"); include
  files may use `rasinc`. UTF-8; C (`//`, `/* */`) comments, which
  may be nested. `[man rofi-theme(5)]`
- Sections: a global properties section `* { ... }` defines defaults
  referenceable as `@identifier`; element sections name a widget path
  (space- or dot-separated, optional leading `#`, comma-separated
  lists), e.g. `window { }`, `element selected.normal { }`.
  Multiple sections with the same name merge; duplicate properties —
  last parsed wins. `[man rofi-theme(5)]`
- Widget tree: `window` > `mainbox` > children (`inputbar` with
  `prompt`+`entry`, `listview`, `message`, `prompt`, ...); list rows
  are `element` containing `element-text` + `element-icon`; stateful
  selectors address `normal.normal`, `selected.normal`,
  `selected.active`, `selected.urgent`. The repo theme styles exactly
  these states (`element selected.normal` → `@primary-container`).
  `[man rofi-theme(5); repo launcher.rasi]`
- A `configuration { ... }` block inside a rasi file sets regular
  config options (types: string, integer, char, boolean, lists), e.g.
  `modes`, `show-icons`, `icon-theme`, `display-drun`. `[man rofi(1);
  repo launcher.rasi]`
- Includes `[man rofi-theme(5)]`:
  - `@import "file"` — parse and merge a second file.
  - `@theme "file"` — discard the current theme, load a fresh one.
  - `?import "file"` — optional import (no error when missing;
    syntax errors still abort).
  - The default theme is always loaded first; an `@theme` statement
    replaces it. `rofi -no-config -dump-theme` prints the default.
- Theme overrides without editing files: `-theme-str '<section>'`
  (repeatable, merged into the theme), the
  `-theme+<section>+<property> <value>` syntax, or appending
  overriding sections at the end of the config file. Most old
  theming CLI options are deprecated in favor of these.
  `[man rofi(1); man rofi-theme(5)]`
- `rofi -dump-theme` prints the effective theme (with overrides);
  `rofi -dump-config` prints all config options as commented rasi.
  `[man rofi(1)]`
- Installed stock themes live in `/usr/share/rofi/themes/`
  (Adapta-Nokto, Arc-Dark, dmenu, ... — verified with `ls` `[139]`).

## Theme and config resolution order

- Config sources, evaluated in order `[man rofi(1)]`:
  1. System config file (`/etc/rofi.rasi`): first found in
     `XDG_CONFIG_DIRS`, then the compile-time `SYSCONFDIR`; no
     merging of several system files.
  2. Rasi theme file: `~/.config/rofi/config.rasi` (the repo's
     `config.rasi` does `@theme "./launcher.rasi"` `[repo]`).
  3. Command-line options.
- `-theme <name-or-path>` is handled like `@theme`. Resolution
  order for a bare filename `[man rofi-theme(5)]`:
  1. absolute path (with `~`/`~user` expansion), if it exists;
  2. the directory of the file doing the including;
  3. `$XDG_CONFIG_HOME/rofi/themes/`;
  4. `$XDG_CONFIG_HOME/rofi/`;
  5. `$XDG_DATA_HOME/rofi/themes/`;
  6. `$INSTALL_PREFIX/share/rofi/themes/`.
  A name without a valid extension gets `.rasi` tried first, then
  `.rasinc`.
- `-config <file>` loads an alternative configuration file;
  `-no-config` uses defaults only. `[man rofi(1); help]`

## Keybindings and mouse

- Set on the command line (`-kb-accept-entry 'Control+Shift+space'`)
  or in the config file (`configuration { kb-accept-entry: "..."; }`).
  Multiple keys: comma-separated list. `!` prefix = act on key
  release. Empty string unbinds. Keys by name or keycode
  (`"Control+Shift+[65]"`, look up with `xev(1)`). `[man rofi-keys(5)]`
- `rofi -list-keybindings` prints all known bindings without parsing
  them (useful to spot duplicates). `[man rofi(1)]`
- Defaults relevant to this repo `[help | 2.1.2-1]`:
  `kb-accept-entry` Return/KP_Enter; `kb-accept-custom` Ctrl+Return;
  `kb-accept-alt` Shift+Return; `kb-delete-entry` Shift+Delete;
  `kb-cancel` Escape/Ctrl+g/Ctrl+bracketleft/MouseSecondary;
  `kb-mode-next` Shift+Right/Ctrl+Tab; `kb-mode-previous`
  Shift+Left/Ctrl+ISO_Left_Tab; `kb-row-up` Up/Ctrl+p; `kb-row-down`
  Down/Ctrl+n; `kb-row-first`/`kb-row-last` Home/End;
  `kb-entry-history-up`/`-down` Ctrl+Up/Ctrl+Down; `kb-clear-line`
  Ctrl+w; `kb-mode-complete` Ctrl+l; `kb-screenshot` Alt+S;
  `kb-ellipsize` Alt+period; `kb-toggle-case-sensitivity`
  grave/dead_grave; `kb-toggle-sort` Alt+grave; `kb-matcher-up`/
  `-down` Super+equal/Super+minus; `kb-custom-1..12` Alt+1..Alt+at;
  `kb-select-1..10` Super+1..Super+0.
- Mouse `[man rofi-keys(5)]`: `me-select-entry` MousePrimary (hover
  select), `me-accept-entry` MouseDPrimary (= primary-button double
  click), `me-accept-custom` Control+MouseDPrimary; scroll bindings
  `ml-row-up/down/left/right` (ScrollUp/Down/Left/Right).
  Single-click select-and-accept recipe:
  `-hover-select -me-select-entry '' -me-accept-entry MousePrimary`.
  `[man rofi(1)]`
- Timed/input actions in the config file `[man rofi(1)]`:
  `configuration { timeout { delay: 15; action: "kb-cancel"; } }` and
  `inputchange { action: "kb-row-first"; }`.

## Wayland, monitors, window behavior

- `-wayland-layer <background|bottom|top|overlay>` (default
  `overlay`). `[man rofi(1)]`
- `-global-kb` (default off) overrides compositor keybindings so
  rofi can reuse them (Wayland). `[man rofi(1)]`
- `-touch-scroll-step <px>` (default 0 = one list element per swipe
  distance). `[man rofi(1)]`
- Monitor selection `-m`/`-monitor`: `primary`, an output name, or a
  detection-order number; negative values: `-1` focused monitor,
  `-2` focused window (rofi shows over it), `-3` mouse position
  (context-menu behavior), `-4` monitor of the focused window,
  `-5` monitor with the pointer (**default**). `[man rofi(1)]`
- `-location` maps to a 3x3 grid (`1 2 3 / 8 0 4 / 7 6 5`, default
  0 = center); `-xoffset`/`-yoffset` are deprecated in favor of the
  theme's `x-offset`/`y-offset`. `[man rofi(1); help]`
- `-dpi <n>`: on Wayland, 0 or 1 auto-detects when there is one
  monitor or a named `-monitor`. `[man rofi(1)]`
- `-normal-window`, `-transient-window` (both experimental),
  `-[no-]steal-focus` (default off), `-[no-]click-to-exit` (default
  on: click outside closes). `[man rofi(1); help]`
- `-pid <path>` writes a pidfile checked at startup (prevents
  multiple instances; default `/tmp/xdg-runtime/rofi.pid`);
  `-replace` kills a running instance via the pidfile. `[man rofi(1);
  help]`
- Hyprland tip from the man page: animations make rofi feel slow;
  add a no-animation layer rule for namespace `rofi`. The repo does
  **not** set such a rule (grep over `modules/hypr/.config/hypr/`
  finds none). `[man rofi(1); repo | 2026-12-17]`
- `-w <windowid>` (dmenu positioning) is X11-only. `[man rofi-dmenu(5)]`

## Diagnostics and helper flags

- `-version` / `-v`; `-info` (compile-time options, monitors,
  backends — check for personal info before posting). `[man rofi(1)]`
- `-dump-config`, `-dump-theme`, `-rasi-validate <file>` (parses the
  file; exit 0 ok, non-zero with a parser error pointing at the
  line/column — verified `[139]`), `-list-keybindings`. `[man rofi(1)]`
- `-threads <n>` (0 = autodetect); `-display <name>` (X11);
  `-no-plugins`, `-plugin-path` (deprecated). `[man rofi(1); help]`
- `-markup` enables Pango markup in `-e` messages. `[man rofi(1)]`
- `-[no-]imdkit` (default true), `-completer-mode` (default
  `filebrowser`), `-application-fallback-icon`, `-fallback-icon-themes`
  (default `Adwaita,gnome`). `[help]`

## Repo usage (modules/rofi)

Theme files (all `@import "colors.rasi"` for the matugen palette):

- `config.rasi`: one line, `@theme "./launcher.rasi"` — the default
  config loads the launcher theme. `[repo]`
- `launcher.rasi`: `configuration { modi: "drun,run,window";
  show-icons: true; icon-theme: "breeze-dark"; display-drun/run/
  window: Nerd Font glyphs; drun-display-format: "{name} [<span
  weight='light'...>({generic})</span>]"; window-format: "{w} · {c} ·
  {t}" }`; window 620px, centered, 14px radius, 2px `@outline`
  border; listview 1 column / 10 lines; selection =
  `@primary-container`/`@on-primary-container`. The font must
  resolve Nerd Font glyphs for icons. `[repo]`
- `powermenu.rasi`: three glyph buttons — listview `columns: 3;
  lines: 1`, `element-text` in `JetBrainsMono Nerd Font 28`,
  `textbox-prompt-colon`  on `@error`; `mainbox` children are
  `[ "message", "listview" ]`, so the (defined) inputbar stays out
  of the layout. `[repo]`
- `control-center.rasi` (modules/control-center): same width, font
  and row treatment as launcher.rasi so the menus feel like one
  surface. `[repo]`
- `colors.rasi` is generated, not shipped: matugen renders
  `modules/matugen/.config/matugen/templates/rofi.rasi` (a `* { ... }`
  block of M3 palette properties) to `~/.config/rofi/colors.rasi`
  (`modules/matugen/.config/matugen/config.toml.in`
  `[templates.rofi]`). `[repo]`

Callers and their rofi invocations `[repo | 2026-12-17]`:

| Caller | Invocation |
|---|---|
| `hyprland.lua` | `SUPER+R` → `rofi -show drun`; `SUPER+SHIFT+R` → `rofi -show run`; `SUPER+Escape` → `powermenu.sh`; `SUPER+V` → `clipboard-menu.sh`; `SUPER+SHIFT+A` → `autostart.sh pick`; `SUPER+SHIFT+K` → `binds-cheatsheet.sh --rofi` |
| `powermenu.sh` | `rofi -dmenu -p/-mesg "Uptime: ..."` + `-theme-str` overrides (400px, `columns: 3; lines: 1`; confirm dialog 350px, `columns: 2`) + `-theme ~/.config/rofi/powermenu.rasi` |
| `clipboard-menu.sh` | `cliphist list \| rofi -theme launcher.rasi -dmenu -i -p "" -no-fixed-num-lines -theme-str 'entry { placeholder: "Clipboard"; }'`; missing cliphist/wl-copy → `rofi -theme ... -e "..."` |
| `dunst-history.sh` | `dunstctl history \| jq` → `rofi -dmenu -i -p "" -no-fixed-num-lines` (theme arg only when `launcher.rasi` is readable); errors via `-e` with stdout fallback |
| `autostart.sh` | `ask_line`/`choose_line`: rofi (theme `launcher.rasi`, `-theme-str` placeholder; `ask_line` adds `-l 0`) → gum → whiptail → dialog fallback chain; guarded by `command -v rofi` and `WAYLAND_DISPLAY`/`DISPLAY` |
| `dotfiles-control-center` | `rofi_pick`: width computed from the longest row (`max*9+140`, clamped 440–760px; 640 with icons), `-dmenu -i -p "" -no-custom -no-fixed-num-lines`, `-theme-str` sets window width, disables `prompt`, sets `entry` placeholder and `listview` lines; `rofi_index` adds `-markup-rows -format i` (returns the row index); `rofi_loading_start` shows a background placeholder while a scan runs; theme `control-center.rasi` when readable |
| `dotfiles-monitor-layout.sh` | best-effort keep-question via rofi with `control-center.rasi` when readable |
| `hypr-float-window.sh` | right-click window menu (minimize/maximize/close) via `rofi -theme launcher.rasi -dmenu` |
| `record.sh` | monitor picker `rofi -dmenu -i -p "Monitor" -no-fixed-num-lines -format i` |
| `binds-cheatsheet.sh` | `--rofi` table menu, `--rofi-edit` (prints `<config>:<line>`), `--rofi-delete` (pick, confirm, delete); theme `launcher.rasi` |
| `control-center.lua.in` | binds `dotfiles-control-center` — the control center itself is a rofi dmenu app |

Repo flag patterns `[repo]`:

- Prompt via `-p ""` plus `entry { placeholder: "..."; }` through
  `-theme-str` (the prompt widget is disabled in the themes).
- `-no-fixed-num-lines` on every dmenu call so the window height
  follows the item count (the control center also re-pins
  `listview { fixed-height: true; lines: 14; }` for long lists).
- `-i` (case-insensitive) on picker menus.
- `-theme` with an explicit path, guarded by a readability check in
  `dunst-history.sh` and `dotfiles-control-center`.
- Cancel handling: `|| exit 0` / `|| return 1` relying on dmenu exit
  code 1.
- Emoji picking is a separate tool: `rofimoji --action type` bound to
  `SUPER+period` (`modules/emoji/.config/hypr/emoji.lua`), not rofi.

Tests that touch rofi `[repo]`:

- `tests/control-center-rofi.sh` keeps `rofi_pick`/`rofi_index`/
  `message` real and stubs only the `rofi` binary, which logs every
  invocation (args + stdin rows); its cancel mode exits 1 like Esc.
- `tests/binds.sh` stubs `rofi` to drive `binds-cheatsheet.sh
  --rofi-delete` (pick → confirm → delete).

## Gotchas and disagreements

- `-terminal` default: `man rofi(1)` says `x-terminal-emulator`,
  but the installed `rofi -h` prints `rofi-sensible-terminal` —
  runtime wins. `[139 | 2026-12-17]`
- `rofi -v` prints `2.1.2-dirty` while `pacman -Q rofi` is
  `2.1.2-1`; trust pacman. `[139]`
- Smart quotes in `-theme-str` (e.g. `“` instead of `"`) break
  parsing — the man FAQ calls this out as the cause of a black
  window. `[man rofi(1) FAQ]`
- Deprecated options still accepted: `-plugin-path`, `-yoffset`,
  `-xoffset`, `-combi-hide-mode-prefix` (use `-combi-display-format`),
  and all old theming CLI options (use `-theme-str`). `[help]`
- `-password` masks input but is *not* secure. `[man rofi-dmenu(5)]`
- `-max-history-size` set too high causes slowdowns. `[man rofi(1)]`
- Window-switcher text alignment: use a mono font or `tab-stops`
  (man FAQ); the repo instead formats window rows with
  `"{w} · {c} · {t}"`. `[man rofi(1); repo]`
- Headless testing: `rofi -dmenu -dump -i -filter <text>` and
  `rofi -rasi-validate` work without a display (verified `[139]`);
  anything that draws a window needs a compositor.
- `-w <windowid>` and `-window-command`'s `wmctrl` default are X11
  assumptions; on Wayland `{window}` is a stable identifier the
  compositor understands, not an XID. `[man rofi(1)]`

## Headless rendering (gamescope)

- rofi's Wayland window is layer-shell, and headless gamescope 3.17
  presents no frames in a session without an xdg-toplevel window, so
  rofi's pixels cannot be captured there; the frame-presentation gap,
  its stamps and the upgrade re-check live in `gamescope.md`. Fallback:
  property-level theme checks (`rofi -rasi-validate`, selector review)
  plus `scripts/ui-shot.sh`'s capture-timeout FAIL line in the report.
  `[gamescope.md | 3.17.1 | 2026-12-19]`
