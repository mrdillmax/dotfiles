# Input tools and pickers: wtype, hyprpicker, rofimoji, nwg-look, gum, fzf reference

Cluster file covering the typing helper, color picker, emoji picker, GTK
settings editor, and the terminal pickers the repo invokes. Verified
2026-12-17 against the installed versions: **wtype 0.4-2**, **hyprpicker
0.4.8-1**, **rofimoji 6.8.0-1**, **nwg-look 1.2.1-1**, **gum 2.0.2-1**,
**fzf 0.75.0-1** (`pacman -Q`, task notes).

Sources, by trust order when they disagree:

- **man**: `man wtype(1)` (0.4, 23 Nov 2020), `man hyprpicker(1)`
  (14 Nov 2022 — **older than the installed 0.4.8**, see Disagreements),
  `man rofimoji(1)` (6.8.0, 20 Jun 2026 — matches the package),
  `man fzf(1)`, `man gum(1)`, verified against the installed man pages,
  dumped 2026-12-17.
- **help**: `hyprpicker --help`, `wtype --help`, `rofimoji --help`,
  `nwg-look -h`, `gum --help`, `fzf --help`, run 2026-12-17.
- **upstream readme**: `fdw/rofimoji` README.md and `nwg-piotr/nwg-look`
  README.md, fetched 2026-12-18.
- **repo**: `modules/emoji/.config/hypr/emoji.lua`,
  `modules/hypr/.config/hypr/hyprland.lua` (picker bind, nwg-look float
  rule), `modules/theming/module.conf`,
  `modules/control-center/.local/bin/dotfiles-control-center` (appearance
  editor, fzf screens), `lib/tui.sh`,
  `modules/mouse-sensitivity/.local/bin/mouse-tune.sh`,
  `modules/theme-menu/.local/bin/theme-menu.sh`,
  `modules/idle/.local/bin/idle-tune.sh`,
  `modules/autostart/.local/bin/autostart.sh`,
  `modules/fish/.config/fish/config.fish`.

Stamp format: `[version | date | source]`, see `INDEX.md`. Stamps name the
tool they belong to, e.g. `[hyprpicker help | 0.4.8-1 | 2026-12-17]`.

## wtype — xdotool type for Wayland

- Simulates keyboard input via the **virtual-keyboard** Wayland protocol
  (the X11 `xdotool type` equivalent). `[wtype man DESCRIPTION | 0.4-2 |
  2026-12-17]`
- Usage: `wtype [TEXT]`, `wtype [OPTION_OR_TEXT]... -- [TEXT]...`,
  `wtype [OPTION_OR_TEXT] -` (stdin; `-` only once).
  `[wtype man SYNOPSIS]`
- Options: `-M MOD` press modifier, `-m MOD` release modifier, `-P KEY`
  press key, `-p KEY` release key, `-k KEY` type (press+release) key,
  `-d TIME` sleep ms between keystrokes (repeatable, default 0), `-s TIME`
  sleep ms before interpreting the following options (modifier sequences).
  Modifiers: `shift`, `capslock`, `ctrl`, `logo`, `win`, `alt`, `altgr`;
  they are released automatically when wtype terminates. Named keys are
  resolved by libxkbcommon (`Left`, `Home`, ...). `[wtype man OPTIONS]`
- **No `--help`**: `wtype --help` prints `Missing argument to --help`
  (observed in the sandbox 2026-12-17); the man page is the only doc.
  `[help run; wtype man]`
- Repo: no direct callers — installed via `modules/hypr/module.conf`
  PACKAGES as the Wayland typing backend rofimoji auto-selects (its
  `--typer` list includes `wtype`; on Wayland rofimoji types with
  wtype/ydotool/wl-ime-type, on X11 with xdotool).
  `[repo grep wtype; rofimoji readme Dependencies]`

## hyprpicker — wlroots color picker

- Turns the cursor into a magnifying lens; clicking a pixel prints its
  color to stdout. Exit 0 on success, >0 on error.
  `[hyprpicker man DESCRIPTION/EXIT STATUS | 0.4.8-1 | 2026-12-17]`
- **The 2022 man page is stale** — the installed 0.4.8-1 `--help` lists
  more options and reassigns letters (man `-n` = no-fancy, installed
  `-b` = no-fancy, installed `-n` = notify). Installed help wins; the
  table below is from it. `[help vs man | 0.4.8-1 | 2026-12-17]`

| Option | Meaning |
|---|---|
| `-a`, `--autocopy` | copy the output to the clipboard (requires wl-clipboard) |
| `-f`, `--format=fmt` | output format: `cmyk`, `hex` (default), `rgb`, `hsl`, `hsv` (case-insensitive) |
| `-o`, `--output-format=fmt` | wrap the color, e.g. `rgb({0}, {1}, {2})` with `--format=rgb` |
| `-n`, `--notify` | desktop notification on pick (requires notify-send + daemon) |
| `-b`, `--no-fancy` | disable colored output |
| `-r`, `--render-inactive` | render (freeze) inactive displays |
| `-z`, `--no-zoom` | disable the zoom lens |
| `-q`, `--quiet` | disable most logs (leaves errors) |
| `-v`, `--verbose` | more logs |
| `-t`, `--no-fractional` | disable fractional scaling support |
| `-d`, `--disable-preview` | disable live preview of the color |
| `-c`, `--cursor` | include the cursor in the frozen preview |
| `-l`, `--lowercase-hex` | lowercase hexcode |
| `-s`, `--scale=scale` | zoom scale 1-10 |
| `-u`, `--radius=radius` | circle radius 1-1000 |
| `-N`, `--name` | copy the standard color name instead of the format (requires `-a`) |
| `-V`, `--version` | print version info |

`[hyprpicker help | 0.4.8-1 | 2026-12-17]`
- Environment: `NO_COLOR` set disables colored output (man).
  `[hyprpicker man ENVIRONMENT]`
- Repo: `hyprland.lua:49` defines `picker = "hyprpicker -a"` (autocopy),
  bound to `SUPER + P` (line 153). grimblast `--freeze` runs
  `hyprpicker -rz` before area selection (see screenshots.md).
  `[repo hyprland.lua:49,153]`

## rofimoji — emoji/character picker for rofi

- Selects, inserts, or copies Unicode characters (emoji by default,
  fuzzy-searchable by keyword/description) through rofi or another
  selector. `[rofimoji man DESCRIPTION | 6.8.0-1 | 2026-12-17]`
- `--action`/`-a` (default `type`): `type` (type into the last active
  window), `copy` (clipboard), `clipboard` (insert via clipboard paste —
  the workaround for apps like Firefox where direct typing fails; rofimoji
  copies, the user hits shift+insert, rofimoji restores both selections
  afterwards), `type-numerical` (types the codepoints, simulating
  Ctrl+Shift+U), `unicode` (types codepoints), `copy-unicode`, `print`
  (stdout), `menu` (decide at selection time). Several actions can be
  space-separated (`-a type copy`). `[rofimoji man OPTIONS; upstream
  readme Actions | 6.8.0-1 | 2026-12-18]`
- Typer/clipboarder/selector are **auto-chosen for the session**: on
  Wayland the typer is wtype/ydotool/wl-ime-type and the clipboarder
  wl-copy; override with `--typer` (xdotool, wtype, ydotool, cliclick,
  wl-ime-type), `--clipboarder` (xsel, xclip, wl-copy, pbcopy),
  `--selector` (rofi, wofi, fuzzel, bemenu, tofi, dmenu, wmenu, choose,
  hyprlauncher) + `--selector-args`. `[upstream readme | 2026-12-18]`
- Character sets: `--files`/`-f` (default `emojis`; bare names resolve
  under `${XDG_DATA_HOME}/rofimoji/data`, globbing works; `all` = every
  shipped set — "a *lot*"). Extras: Unicode blocks, CJK, Font Awesome 6,
  Nerd Fonts, Gitmoji, Kaomoji, HTML named references. Custom files: one
  `character description...` per line; `<name>.additional.csv` in the
  data dir adds descriptions to a shipped set. `[upstream readme]`
- `--skin-tone` (default `ask`: prompts per emoji), `--max-recent` (0-10,
  default 10; recent chars in `~/.local/share/rofimoji/recent`, inserted
  with alt+1/alt+2...), `--no-frecency` (file order instead of frequency
  sort), `--hidden-descriptions` + `--use-icons` (rofi-only presentation),
  `--prompt`/`-r` (default `😀 `), `--keybinding-*` overrides.
  `[rofimoji man OPTIONS; upstream readme]`
- In-picker keybindings: enter = default action, shift+enter multi-select
  (rofi only), alt+c copy, alt+t type, alt+p clipboard-insert, alt+n
  type-numerical, alt+u type codepoint, alt+i copy codepoint. wofi
  supports enter only. `[rofimoji man KEYBINDINGS; readme]`
- Config: `~/.config/rofimoji.rc` (or `/etc/xdg/xdg-i3/rofimoji.rc`):
  long option names **without** double dashes; `key=value`, `flag=True`,
  `stuff=[a,b,c]`; CLI overrides config. Repo ships none.
  `[rofimoji man CONFIGURATION/FILES]`
- As a rofi mode (`rofi -modi "emoji:rofimoji" -show emoji`) rofi is the
  main process, so rofimoji **cannot type** — only copy works; single
  selection; custom shortcuts remap to Alt+Shift+N. `[upstream readme
  Caveats]`
- Repo: `modules/emoji` — `emoji.lua:14` binds `SUPER + period` to
  `rofimoji --action type --prompt 'Emoji '` (types into the focused
  window; the ENABLED=0 state file skips the bind). Control-center lists
  it as the "emoji picker" feature when installed
  (`dotfiles-control-center:1102`). Catalog row is opt-in
  (`tests/optional-modules.sh:150`). `[repo emoji.lua; grep]`

## nwg-look — GTK settings editor

- GTK look-and-feel editor built for wlroots Wayland (nwg-shell project):
  applies **gsettings directly** (`org.gnome.desktop.interface`:
  gtk-theme, icon-theme, cursor-theme, font-name, color-scheme), no
  XWayland or import-gsettings workaround needed.
  `[upstream readme | 1.2.1-1 | 2026-12-18]`
- CLI (complete, from the installed `-h`): `-a` apply stored gsetting and
  quit, `-d` debug messages, `-r` restore defaults and quit, `-v` version,
  `-x` eXport config files and quit. The GUI's Apply button also writes a
  backup; `-a` re-applies without the GUI. `[nwg-look -h | 1.2.1-1 |
  2026-12-17]`
- nwg-look loads/saves gsettings directly and does not read
  `~/.config/gtk-3.0/settings.ini` — it only **exports** to it (the readme
  mentions a `-n` flag to suppress the export; the installed 1.2.1 `-h`
  does not list `-n`, so treat it as unverified).
  `[upstream readme vs -h | 1.2.1-1 | 2026-12-18]`
- Dependencies: gtk3, xcur2png, gsettings, canberra-gtk-play.
  `[upstream readme]`
- Repo: `modules/theming` PACKAGES; `hyprland.lua:472-475` window rule
  keeps class `^nwg-look$` floating ("a settings window"); control-center
  appearance page launches it (`appearance_editor`,
  `dotfiles-control-center:1512-1518`) and its "Fonts and icons" info
  reads the same gsettings keys (lines 1500-1509). Note the interaction:
  the installer renders `gtk-3.0/settings.ini.in` (see gtk-theming.md);
  an nwg-look export writes the same settings.ini path, so the rendered
  file is authoritative again after the next install run.
  `[repo grep nwg-look; hyprland.lua:472-475]`

## gum — glamorous shell UI prompts

- Terminal UI toolkit for scripts; subcommands: choose, confirm, file,
  filter, format, input, join, pager, spin, style, table, write, log,
  version-check. `[gum help | 2.0.2-1 | 2026-12-17]`
- `gum choose` reads one item per line from stdin (or args): `--header`,
  `--limit`/`--no-limit` (multi-select), `--ordered`, `--selected`
  (comma-separated preselection — **a comma inside a label splits it**,
  see lib/tui.sh), `--select-if-one`, `--timeout`, `--height`,
  `--strip-ansi`, prefix flags (`--cursor-prefix`, `--selected-prefix`,
  `--unselected-prefix`), delimiter flags (`--input-delimiter`,
  `--label-delimiter`, `--output-delimiter`). `[gum man choose |
  2.0.2-1 | 2026-12-17]`
- `gum confirm`: `--affirmative` (default "Yes"), `--negative` (default
  "No"), `--default` (the repo passes `--default=true`/`--default=false`),
  `--show-output`, `--timeout`; exit status signals the answer (0 = yes;
  the man documents no exit codes — the repo relies on `$?`).
  `[gum man confirm; repo lib/tui.sh:91-98]`
- `gum input`: `--prompt`, `--value` (pre-filled), `--placeholder`,
  `--password`, `--char-limit`, `--width`, `--timeout`, `--show-help`.
  `[gum man input]`
- `gum style`: colors/borders/margins/padding for plain text —
  `--border normal`, `--border-foreground 6`, `--padding "0 1"`,
  `--margin "0 0"` (the lib/tui.sh header pattern). `[gum help command
  list; repo lib/tui.sh:65]`
- Every element (cursor/item/selected/header/prompt/...) carries style
  sub-flags (`align`, `background`, `bold`, `border*`, `foreground`,
  `height`, `width`, ...); the man page is mostly these — `gum <command>
  --help` is context-sensitive. `[gum man]`
- Repo: `lib/tui.sh` is the fallback chain **gum → whiptail → dialog →
  plain read**: `tui_confirm` (gum confirm), `tui_input` (gum input
  `--prompt "$prompt: " --value "$default"`), `tui_radio_index`/`tui_menu`
  (gum choose `--header`), `tui_checklist_indexes` (gum choose `--no-limit
  --header --selected`), `tui_header` (gum style). Callers: control-center
  menus, packages.sh, menu.sh, idle-tune.sh (`gum input --value`),
  theme-menu.sh (choose/input), mouse-tune.sh (choose/confirm),
  autostart.sh (menu). Output may carry ANSI codes and the cursor/selected
  prefix — `tui_normalize_choice` strips both before matching.
  `[repo lib/tui.sh; grep gum modules/ lib/]`

## fzf — interactive fuzzy finder

- Interactive filter for any list; fuzzy matching with omitted characters.
  `fzf --man` shows the man page from the binary. `[fzf help | 0.75.0-1 |
  2026-12-17]`
- Search: `--extended` (default) / `+x` to disable, `--exact`, smart-case
  default (`+i`/`--ignore-case`), `--scheme default|path|history`,
  field scope `--nth`, presentation `--with-nth`, output fields
  `--accept-nth`, `--delimiter` (default AWK-style), `+s/--no-sort`,
  `--tiebreak length|chunk|pathname|begin|end|index` (default length).
  `[fzf help SEARCH]`
- Layout/display: `--height=[~][-]N[%]` (below-cursor window; `~` sizes to
  input; negative = from bottom), `--layout
  default|reverse|reverse-list` (`--reverse` shorthand), `--border[=STYLE]`
  (default rounded), `--margin`, `--padding`, `--style` preset,
  `--color`/`--no-color`, `--cycle`, `--wrap`, multi-select
  `-m/--multi[=MAX]` (tab/shift-tab), `--tac`, `--gap`.
  `[fzf help DISPLAY MODE/LAYOUT/LIST SECTION]`
- Preview: `--preview=COMMAND` (`{}` = highlighted line, `{1}`.. fields),
  `--preview-window=OPT` (default `right:50%`; position, size,
  `[no]wrap`, `[no]follow`, `[no]hidden`, `border-STYLE`, `~HEADER_LINES`),
  `--header`, `--footer`, `--info` style. `[fzf help PREVIEW WINDOW]`
- Scripting: `-q/--query`, `-1/--select-1`, `-0/--exit-0`,
  `-f/--filter=STR` (non-interactive filter mode), `--print-query`,
  `--expect=KEYS` (extra exit keys). `[fzf help SCRIPTING]`
- Exit status: **0** normal, **1** no match, **2** error, **130**
  CTRL-C/ESC interrupt (also 126/127 for become-action errors).
  `[fzf man EXIT STATUS | 0.75.0-1 | 2026-12-17]`
- Environment: `FZF_DEFAULT_COMMAND` (input when stdin is a tty),
  `FZF_DEFAULT_OPTS`, `FZF_DEFAULT_OPTS_FILE`. Directory traversal
  (`--walker*`) only applies when `FZF_DEFAULT_COMMAND` is unset. Shell
  integration scripts: `--bash/--zsh/--fish/--nushell`.
  `[fzf help ENVIRONMENT/DIRECTORY TRAVERSAL]`
- HTTP/socket API: `--listen[=[ADDR:]PORT]` / `--listen=SOCKET_PATH`
  (remote execution via `--listen-unsafe`), `FZF_API_KEY`.
  `[fzf help ADVANCED]`
- Repo: terminal-only pickers (fzf needs a tty): autostart.sh
  `add-fzf`/`remove-fzf` (`fzf --height=100% --reverse --border=rounded
  --info=inline --prompt --preview --preview-window='down,60%,wrap'
  --multi`, spawned via `run_in_terminal_wait` when stdin is not a tty);
  control-center package screens (`fzf_install_script`/`fzf_remove_script`
  emit scripts run in a floating kitty — `hyprland.lua:453` comment;
  `--preview='pacman -Qi {1}'`); fish `rmpkg` alias
  (`pacman -Qq | fzf -m --preview 'pacman -Qi {}' | xargs -ro sudo pacman
  -Rns`). `[repo autostart.sh:494-590; dotfiles-control-center:2698-2846;
  fish config.fish:83]`
