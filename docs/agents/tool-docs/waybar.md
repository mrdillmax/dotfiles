# Waybar reference

Verified 2026-12-17 against the installed **Waybar 0.16.0-3**
(`pacman -Q waybar`; `waybar --version` prints `Waybar v0.16.0`).

Sources, by trust order when they disagree:

- **man**: the installed man pages — `man waybar(5)`, `waybar-custom(5)`,
  `waybar-states(5)`, `waybar-styles(5)`, `waybar-hyprland-language(5)`,
  `waybar-hyprland-window(5)`, `waybar-hyprland-workspaces(5)`,
  `waybar-hyprland-submap(5)`, plus the per-module pages
  (`waybar-clock(5)`, `waybar-mpris(5)`, ...). All dated 2026-11-24.
- **help**: `waybar --help` output.
- **wiki**: https://github.com/Alexays/Waybar/wiki/Module:-Hyprland,
  fetched 2026-12-17. The page is auto-generated from the **master**
  branch man sources, so it tracks master, not the installed version.
  A wiki fact that matters must be re-checked against the installed man
  page or source.
- **repo**: `modules/waybar/`, `modules/hypr-float/`,
  `modules/autostart/.local/bin/autostart.sh`, `lib/theme.sh`,
  `lib/install.sh`, `modules/matugen/.config/matugen/config.toml.in`
  (what this repo actually configures).
- **138**: verified facts from task 138 notes
  (`.tasks/done/138-waybar-reference.md`), 2026-12-17.

Stamp format: `[version | date | source]`, see `INDEX.md`.

## CLI and process control

- Options: `-c/--config <path>`, `-s/--style <path>`,
  `-l/--log-level <trace|debug|info|warning|error|critical|off>`,
  `-b/--bar <id>`, `-v/--version`, `-h/--help`. `[help | 0.16.0-3 | 2026-12-17]`
- There is no `waybar(1)` man page on the installed system;
  `man -f waybar` resolves to `waybar(5)` only. `[138]`
- Signals (`man waybar(5)`):
  - `SIGUSR1` — toggles bar visibility by default.
  - `SIGUSR2` — reloads (re-reads config and style) by default.
  - `SIGINT` — quits.
  - Config keys `on-sigusr1` / `on-sigusr2` remap them to
    `show`, `hide`, `toggle`, `reload` or `noop`
    (defaults `toggle` / `reload`).
- Multiple instances: find per-bar PIDs with `pgrep -a waybar` and send
  the signal to one process; `pkill` hits every instance.
  `[man waybar(5)]`
- Repo: the main bar starts via
  `uwsm app -- waybar -c ~/.config/waybar/config.jsonc -s ~/.config/waybar/style.css`
  (`modules/autostart/.local/bin/autostart.sh`); the paths are passed
  explicitly so a leftover legacy `~/.config/waybar/config` can never win.
  `[repo]`
- Repo reload paths: after matugen regenerates `colors.css` both
  `lib/theme.sh` and the matugen `post_hook` send `pkill -SIGUSR2 waybar`
  (`modules/matugen/.config/matugen/config.toml.in`
  `[templates.waybar]`). `refresh_waybar` in `lib/install.sh` sends
  SIGUSR2 when the running process already uses the managed config path,
  but **restarts** the process when it was started on a legacy path —
  a plain SIGUSR2 keeps the config path the process started with.
  `[repo | 2026-12-17]`

## IPC and update mechanisms

- Waybar has **no IPC server of its own**. Runtime control is signals
  (above). The `ipc` bar key only *subscribes* to Sway IPC bar
  configuration/visibility events (`swaymsg bar ...`) and needs a bar id
  via `-b` or the `id` key; it is Sway-specific and unused here.
  `[man waybar(5) | 0.16.0-3]`
- Custom modules refresh on `signal: N`, i.e. `SIGRTMIN+N`; trigger with
  `pkill -RTMIN+N waybar`. `[man waybar-custom(5)]`
- The Hyprland modules (`hyprland/workspaces`, `hyprland/window`,
  `hyprland/language`) track the compositor live over Hyprland's event
  socket (Hyprland IPC), not by polling; listening to window title
  changes (needed by title-matching `window-rewrite` rules) is exactly
  what subscribes to those events. `[man waybar-hyprland-workspaces(5);
  repo float.jsonc comment]`
- Repo signal numbers: `8` = `custom/dunst` (the `on-click` toggles dunst
  with `dunstctl set-paused toggle`, then `pkill -RTMIN+8 waybar`),
  `9` = `custom/update` (`waybar-update.sh --refresh`, run daily by
  `waybar-update-refresh.timer` or in the background once the cache is older
  than the 6h refresh interval, recounts pacman + AUR + dotfiles into a cache
  and pings `pkill -RTMIN+9 waybar`; `--click` opens one kitty that pulls the
  repo, updates the system, recounts and waits for a key before closing).
  `[repo config.jsonc; modules/waybar/.local/bin/waybar-update.sh]`

## Config file layout (this repo)

- Config format is JSONC (`config` or `config.jsonc`). Search order:
  `$XDG_CONFIG_HOME/waybar/`, `~/.config/waybar/`, `~/waybar/`,
  `/etc/xdg/waybar/`. `[man waybar(5)]`
- Main bar: `modules/waybar/.config/waybar/{config.jsonc,style.css}`
  stowed into `~/.config/waybar/`. `[repo]`
- `style.css` does `@import "colors.css"`; `colors.css` is matugen-
  generated from `~/.config/matugen/templates/waybar.css` into
  `~/.config/waybar/colors.css`. `style.css` itself only maps palette
  colors onto widgets (`@define-color`). `lib/secrets.sh` classifies
  `modules/waybar/.config/waybar/colors.css` as generated output.
  `[repo | 2026-12-17]`
- Float taskbar (hypr-float module, task 083):
  `modules/hypr-float/.config/waybar/float.jsonc`. `hypr-float.sh on`
  starts a **second** waybar instance — `nohup waybar -c
  ~/.config/waybar/float.jsonc -s ~/.config/waybar/style.css` (directly,
  not through `uwsm app`, so the pidfile holds the bar's own pid for
  `off` to kill); `off` stops it. The float bar shares the main
  `style.css`, so matugen colors and the SIGUSR2 reload apply to both
  bars. `[repo hypr-float.sh, float.jsonc]`
- `include` key: string or array of extra config files; each holds one
  bar object; on duplicate options the first definition wins
  (including file first); nesting is allowed (avoid cycles); for
  multi-bar configs it affects only the current bar object.
  `[man waybar(5)]`

## Bar configuration keys (waybar(5))

Keys used by the repo plus the notable ones:

| Key | Repo value | Semantics |
|---|---|---|
| `position` | `top` (main), `bottom` (float) | `top`, `bottom`, `left`, `right`. `[man; repo]` |
| `height` | `44` (both bars) | int; blank = dynamic. `[man; repo]` |
| `margin`, `margin-<side>` | `margin-left/right: 0` | int per side, no units. `[man; repo]` |
| `modules-left/center/right` | see config.jsonc | arrays of `module`, `custom/<name>`, `group/<name>`, instances `name#suffix`. `[man; repo]` |
| `layer` | default `bottom` | `top` = in front of windows, `bottom` = behind. `[man]` |
| `exclusive` | default `true` | requests an exclusive zone from the compositor; `false` lets windows draw under/over the bar. `[man]` |
| `output`, `output-dimensions` | unused | sway-style output selection; `!` excludes; array with trailing `*` accepts the rest; dimensions like `"width > 1080"`. `[man]` |
| `expand-left/center/right`, `no-center`, `fixed-center` | unused | space consumption; `fixed-center` (default true) keeps the center block in the middle when possible. `[man]` |
| `spacing` | unused | gap between modules (px). `[man]` |
| `name` | unused | extra CSS class on the bar root; for styling multiple bars. `[man]` |
| `reload_style_on_change` | default `false` | auto-reload CSS when the stylesheet **or any imported file** changes — would cover matugen regenerations without the post_hook. `[man]` |
| `on-sigusr1`, `on-sigusr2` | defaults | see Signals above. `[man]` |
| `start_hidden`, `modifier-reset`, `passthrough`, `mode` | unused | hidden start; modifier press/release visibility reset; pointer events passthrough; `dock`/`hide`/`invisible`/`overlay`. `[man]` |
| `blur` | default `false` | requests blur-behind via ext-background-effect-v1; no effect if the compositor lacks it. `[man]` |

Other per-bar facts:

- **Multiple instances of a module**: suffix with `#` and a name
  (`clock#simple`), then configure the same suffixed key.
  `[man waybar(5)]`
- `rotate`: 0/90/180/270 per module. `fit-height: true` scales a
  multi-line label's font down instead of growing the bar (do not
  combine with `max-length`). `swap-icon-label` swaps label and icon.
  `[man waybar(5)]`
- Formats accept Pango markup (`<span ...>`, `<tt>`, `<small>`).
  `[man waybar(5)]`

## Groups, states, common module options

- **Groups**: `group/<name>` with `modules: [...]` and `orientation`
  (`horizontal`, `vertical`, `inherit`, `orthogonal` — default).
  Repo groups: `group/time` (clock + clock#simple), `group/zvuk`
  (pulseaudio#output, pulseaudio#input, custom/brightness),
  `group/hardware` (power-profiles-daemon, custom/battery, cpu, memory,
  temperature), `group/link` (custom/network, bluetooth).
  `[man waybar(5); repo]`
- **Group drawers**: a `drawer` object hides all but the leader until
  hover/click. Keys: `transition-duration` (500), `children-class`
  (`drawer-child`), `always-visible-class` ("" = leader),
  `reveal-delay` (0), `click-to-reveal` (false), `start-expanded`
  (false), `hide-leader-when-expanded` (false),
  `transition-left-to-right` (true), `empty-if-drawer-empty` (false),
  `reveal-by-default` (false). Expanded drawers get the `.expanded`
  CSS class; the first module is the leader and never hidden. Unused by
  the repo. `[man waybar(5)]`
- **States** (`waybar-states(5)`): `{ "states": { "<name>": <value> } }`
  turns the name into a CSS class and enables `format-<name>` /
  `format-<status>-<state>`. The class activates when the value is
  **at or below** the threshold for battery and pulseaudio, and **at or
  above** it for every other module (including wireplumber). The repo
  does not use `states`: its custom scripts emit `class` in their JSON
  directly, and `#temperature.critical` comes from the built-in
  `critical-threshold`. `[man waybar-states(5); repo]`
- **`cursor` option** (most modules): `false` = no pointer cursor on
  hover; a string = a cursor-shape-v1 name (`"pointer"`, `"grab"`,
  `"text"`, ...). Before 0.16.0 numeric `Gdk::CursorType` values were
  accepted; deprecated but still honored. `[man waybar-styles(5) |
  0.16.0-3]`
- Common module keys: `on-click`, `on-click-middle`, `on-click-right`,
  `on-scroll-up`, `on-scroll-down`, `on-update`, `tooltip` (bool,
  default true), `tooltip-format`, `expand`, `max-length`, `min-length`,
  `align`, `justify`, `rotate`, `menu`/`menu-file`/`menu-actions`
  (GtkMenu descriptor with id `menu`). `[man waybar-custom(5),
  waybar(5)]`
- CSS id per module = module name with `/` → `-`: `#custom-dunst`,
  `#pulseaudio`, `#clock`, `#workspaces`, `#window`, `#tray`,
  `#privacy`, `#language`, `#mpris`, `#cpu`, `#memory`, `#temperature`,
  `#bluetooth`, `#power-profiles-daemon`, `#custom-network`,
  `#custom-battery`, `#custom-brightness`, `#custom-units`,
  `#custom-update`, `#custom-start`; a group `group/x` styles as `#x`
  (repo: `#time`, `#zvuk`, `#hardware`, `#link`). Classes append:
  `#custom-dunst.paused`, `#pulseaudio.output.muted`,
  `#custom-network.offline`. `[repo style.css; man per-module STYLE
  sections]`

## Hyprland modules

### hyprland/workspaces

- Placeholders: `{id}` (compositor address; number for numbered
  workspaces, `special:magic`-style strings for named/special),
  `{name}`, `{icon}` (from `format-icons`), `{windows}` (windows
  formatted by `window-rewrite`, joined with `format-window-separator`).
  `[man waybar-hyprland-workspaces(5)]`
- `format-icons`: keyed by workspace id and by state — `default`,
  `active`, `special`, `empty`, `visible`, `persistent`, `urgent`.
  `[man]`
- **Text mode** (`window-rewrite*`): regex rules with four categories —
  vague (`something`), class-only (`class<...>`), title-only
  (`title<...>`), hybrid (`class<...> title<...>`). Vague rules match
  **class only** unless at least one title rule exists (title matching
  subscribes to Hyprland title events — a performance choice); with any
  title rule present, vague rules match class *and* title. Values may
  use `{class}`/`{title}` and captures. `window-rewrite-default` is
  `"?"`; `format-window-separator` defaults `" "`; grouping via
  `window-rewrite-group-threshold`/`-format` (`{icon}×{count}`).
  **All of these are ignored when `workspace-taskbar.enable` is
  true.** `[man]`
- **Taskbar mode** (`workspace-taskbar` object): `enable` (false),
  `update-active-window` (false; focused window gets `.active`, more
  redraws), `reverse-direction`, `active-window-position`
  (`none`/`first`/`last`, needs `update-active-window`), `format`
  (default `{icon}`; placeholders `{icon}` `{title}`), `icon-size`
  (16), `max-icons` (0 = unlimited; when set, duplicate same-class
  windows are removed **first**, then trimmed), `icon-theme` (string or
  array; first theme found wins, empty/missing = default theme),
  `orientation`, `ignore-list` (regexes matched against window class
  **OR** title), `on-click-window` (placeholders `{address}` = Hyprland
  window address, `{button}` = GDK button number). `[man]`
- `{windows}` in taskbar mode: the man page ignores
  `format-window-separator` when the taskbar is enabled; the repo
  comments record that in taskbar mode only the icon buttons are
  inserted and the text `{windows}` substitution stays empty (waybar
  only computes it when the taskbar is disabled) — checked against the
  0.16.0 source (`workspace.cpp`), where the separator applies to the
  text substitution. Both configs keep `"format": "{name} {windows}"`
  and the main bar sets `"format-window-separator": ""`.
  `[man; repo config.jsonc/float.jsonc comments, 138]`
- Selection/visibility keys: `max-windows` (0 = unlimited; newest
  beyond the limit hidden), `show-special`, `special-visible-only`,
  `persistent-only`, `persistent-workspaces` (e.g. `{"*": 5}` or
  `{"*": [2,3,4,5], "HDMI-A-1": [1]}`; the workspaces must also be
  declared persistent in the Hyprland config), `all-outputs`,
  `active-only`, `hide-active`, `move-to-monitor` (open on the current
  monitor like `focusworkspaceoncurrentmonitor`), `unique-icons`,
  `enable-bar-scroll`, `on-scroll-up`/`on-scroll-down` (replace the
  default workspace cycling), `ignore-workspaces` (takes precedence
  over `show-special`, `all-outputs`, `active-only`), `sort-by`
  (`default`, `number`, `name`, `id`, `special-centered`), `tooltip`,
  `tooltips`. `[man]`
- CSS: `#workspaces button` with `.active`, `.empty`, `.visible`,
  `.persistent`, `.special`, `.urgent`, `.workspace-hover`,
  `.hosting-monitor` (workspace-monitor == waybar-monitor),
  per-workspace `.ws-<name>` (sanitized) and the raw name class for
  specials; `#workspaces .workspace-label`; in taskbar mode
  `#workspaces .taskbar-window` (+ `.active` with
  `update-active-window`). `[man; repo style.css]`
- Repo main bar: taskbar enabled, `max-icons: 4`, `icon-theme:
  "breeze-dark"`, `ignore-list` = `xdg-desktop-portal-gtk`,
  `hyprland-share-picker`; `on-click-window` runs
  `hyprctl dispatch 'hl.dsp.focus({ window = "address:{address}" })'`
  — the **Lua dispatcher form**, because Hyprland 0.57+ with a Lua
  config parses `hyprctl dispatch` as Lua, so the classic
  `focuswindow address:...` syntax does nothing. `[repo config.jsonc
  comment]`
- Repo float bar: taskbar `format: "{icon} {title}"` (also makes the
  module follow title changes), `max-icons: 0` (no dedup, no cap),
  `ignore-list` adds `"^$"` for empty-class windows (Xwayland drag
  proxies; the list matches the whole class or title via regex_match),
  `on-click-window: "hypr-float-window.sh {address} {button}"` —
  addresses the clicked window by address, never by focus.
  `[repo float.jsonc]`

### hyprland/window

- Placeholders: `{title}`, `{initialTitle}`, `{class}`,
  `{initialClass}` (see `hyprctl clients`); `format` defaults
  `{title}`; `{}` = current title. `[man waybar-hyprland-window(5)]`
- `rewrite`: object of ECMA-script regex → replacement (captures like
  `$1`); unmatched titles unchanged; invalid expressions skipped.
  `max-length` caps characters. `separate-outputs`: show the active
  window of the bar's monitor instead of the globally focused one.
  `fallback`: text when the title is empty. `tooltip-format` (falls
  back to the label). `icon` (bool) / `icon-size` (24). `[man]`
- Repo: `format: "{initialTitle}"`, `max-length: 24`,
  `rewrite: {"": "Hyprland", "kitty": "Terminal"}`,
  `separate-outputs: false`. `[repo]`
- Whole-bar CSS classes (on `window#waybar`, not just `#window`):
  `.empty` (no windows), `.solo` (one tiled window), `.<app_id>`
  (class of the solo tiled window), `.floating` (only floating
  windows), `.fullscreen`, `.swallowing`. `[man]`

### hyprland/language

- `format` default `{}`; `format-<lang>` and `format-<lang>-<variant>`
  (variant wins over plain lang); `keyboard-name` selects a keyboard
  from `hyprctl devices` (the `at-translated-set...` option is
  recommended); `tooltip` (true) and `tooltip-format` (default
  `{long}`), incl. per-lang/per-variant variants.
  `[man waybar-hyprland-language(5)]`
- Repo: `format: "  {}"`, `format-en: "EN"`, `format-uk: "UK"`,
  `on-click: "hyprctl switchxkblayout all next"` (cycles every device).
  `[repo]`

### hyprland/submap

- Shows the active submap (like `sway/mode`): `format` with
  `{submap}` and `{icon}`; `icons` object keyed by submap name;
  `always-on` (show even with no submap); `default-submap` ("Default").
  Standard click/scroll keys. CSS `#submap`, `#submap.<name>`. Unused
  by the repo. `[man waybar-hyprland-submap(5)]`

### hyprland/windowcount — not in the installed version

- The wiki (auto-generated from master) documents
  `hyprland/windowcount`, but the installed 0.16.0-3 has no
  `waybar-hyprland-windowcount(5)` man page and it is absent from the
  `waybar(5)` SUPPORTED MODULES list. Installed version wins: do not
  configure it on this host. `[wiki vs man | 0.16.0-3 | 2026-12-17]`

## custom modules (`custom/<name>`)

- `exec`: script path (any shell). At most 256 KiB of output **per
  line** is used, the rest discarded. `exec-if`: run `exec` only when
  this exits 0. `exec-on-event` (default true): re-run `exec` after an
  event command (`on-click`, ...). `[man waybar-custom(5)]`
- `return-type: "json"`: the script prints one JSON object **per line**:
  `{"text": ..., "alt": ..., "tooltip": ..., "class": ...,
  "percentage": ...}`; `class` also accepts an array of strings;
  multiline tooltips use `\r` separators. Without a valid
  `return-type`, output is i3blocks-style: newline-separated
  `$text\n$tooltip\n$class*`. `[man]`
- `interval`: seconds (min 0.001) or `"once"` (startup only). No
  `interval` and no `signal` → the script must loop itself. Both
  `interval` and `signal` → periodic runs plus extra updates on the
  signal. `restart-interval`: re-exec after exit; continuous scripts
  only, incompatible with `interval`. `[man]`
- `signal: N` → `SIGRTMIN+N` (see IPC above). `[man]`
- `format` default `{text}`; placeholders `{}` == `{text}`, `{alt}`,
  `{percentage}`, `{icon}`. `{}` cannot be combined with other
  placeholders — use `"{icon} {text}"`. `[man]`
- `format-icons`: array = pick by percentage (low→high), object = pick
  by `alt`, string = literal; arrays nest inside objects (alt first,
  then percentage). `[man]`
- `hide-empty-text`: disables the module when output is empty.
  `escape`: escape markup in script output. `image-path`/`image-name`/
  `icon-size`: images in the module. `[man]`
- **Continuous scripts**: each stdout line updates the display;
  `interval` does not apply. Watch output buffering (flush per line;
  a self-looping module that never shows up = missing flush or a stray
  `interval`). A custom JSON `class` that "does not apply" usually
  means a later, richer line overwrote it — emit the line carrying the
  most variables **first**. The exec script runs with
  `WAYBAR_OUTPUT_NAME` set to the bar's output. `[man]`
- Repo helpers (`modules/waybar/.local/bin/`):
  - Event-driven, continuous, no `interval`: `waybar-battery.sh`
    (`udevadm monitor --subsystem-match=power_supply`),
    `waybar-brightness.sh` (udev backlight events),
    `waybar-network.sh` (`nmcli monitor` events + a 60 s
    `nmcli networking connectivity` probe, because a connected link is
    not working internet). Each prints one JSON line per change with
    `class` values the stylesheet colors (`critical`, `warning`,
    `offline`, `no-internet`). `--once` prints a single status (tests).
    `[repo | 2026-12-17]`
  - Polled: `custom/dunst` (`interval: 30`, `signal: 8`, inline bash
    `dunstctl is-paused`), `custom/units` (`interval: 30`,
    `systemctl --failed` system+user), `custom/update` (`interval:
    21600`, `signal: 9`, cached GitHub check via
    `dotfiles-update-check.sh`). `[repo]`
  - Static text: `custom/start` (float bar) — `format` only,
    `on-click: "rofi -show drun"`. `[repo float.jsonc]`

## Built-in modules used by the repo (verified keys)

- **clock** (`waybar-clock(5)`): `format` with `{:%...}` strftime and
  `{:L%...}` (locale-aware); `format-alt` (click toggles);
  `tooltip-format` with `{calendar}`; `calendar` object (`mode`,
  `mode-mon-col`, `weeks-pos`, `on-scroll`, `format.months/days/weeks/
  weekdays/today`); `actions` maps clicks/scrolls to `mode`,
  `shift_up`, `shift_down`, ...; `interval` default 60. Repo: `clock`
  (date + month calendar) and `clock#simple` (`{:%H:%M:%S}`,
  `interval: 1`) inside `group/time`. `[man; repo]`
- **mpris** (`waybar-mpris(5)`): talks to MPRIS players through
  `playerctld` (default `player`); `status-icons` map → `{status_icon}`
  placeholder; `title-len`/`dynamic-len` cap tags;
  `enable-tooltip-len-limits` defaults **false** — the default tooltip
  `{player} ({status}): {dynamic}` ignores all length limits, so a long
  title stretches across the screen; the repo sets it true with
  `title-len: 40`, `dynamic-len: 64` and `tooltip-format: "{dynamic}"`.
  Default clicks: left play-pause, middle previous, right next (the
  repo relies on them, no overrides). Repo comments verified these
  against the 0.16.0 source (`mpris.cpp`). `[man; repo comment, 138]`
- **pulseaudio** (`waybar-pulseaudio(5)`): `format`, `format-muted`,
  `format-source`, `format-source-muted`, `{format_source}`
  placeholder, `format-icons` (`headphone`, `default`),
  `tooltip-format`; scroll handlers for volume. Repo instances
  `pulseaudio#output` / `pulseaudio#input` drive mute with
  `wpctl set-mute @DEFAULT_AUDIO_SINK@/@DEFAULT_AUDIO_SOURCE@`.
  `[man; repo]`
- **cpu** `{usage}`%, **memory** `{percentage}%` — trivial formats.
  `[repo; man waybar-cpu(5), waybar-memory(5)]`
- **temperature** (`waybar-temperature(5)`): `hwmon-path-abs` +
  `input-filename` (e.g. coretemp `temp1_input`), `warning-threshold`
  and `critical-threshold` (Celsius) → `format-warning` /
  `format-critical` and the `#temperature.warning` /
  `#temperature.critical` CSS classes once the thresholds are
  exceeded; `interval` defaults to 10 s, `disable-on-sleep` pauses
  polling while the bar is unmapped. Repo: `critical-threshold: 80`.
  `[man; repo]`
- **power-profiles-daemon** (`waybar-power-profiles-daemon(5)`):
  `format: "{icon}"` with `{profile}`; `format-icons` object keyed by
  profile (`performance`, `balanced`, `power-saver`). Stays empty on
  machines without PPD, so one config covers desktops and laptops.
  `[man; repo]`
- **bluetooth** (`waybar-bluetooth(5)`): `format-icons` (`on`, `off`,
  `connected`), `format-disabled`, `format-no-controller` (empty string
  hides the module without an adapter), `tooltip-format` with
  `{controller_alias}` etc. `[man; repo]`
- **tray** (`waybar-tray(5)`): `icon-size`, `spacing`; CSS
  `#tray > .passive` (`-gtk-icon-effect: dim`) and
  `#tray > .needs-attention` (`highlight`). `[man; repo]`
- **privacy** (`waybar-privacy(5)`): screen-sharing/recording
  indicators; `icon-size`, `icon-spacing`. `[man; repo]`

## style.css and CSS nodes (waybar-styles(5))

- Stylesheet search per name: light appearance prefers
  `style-light.css`, dark prefers `style-dark.css`, each falling back
  to `style.css`, searched in `$XDG_CONFIG_HOME/waybar/`,
  `~/.config/waybar/`, `~/waybar/`, `/etc/xdg/waybar/`. The repo ships
  only `style.css`, so it is always the one loaded. `[man; repo]`
- Reload: SIGUSR2 (default `on-sigusr2: reload`) re-reads config and
  style; `pkill -SIGUSR2 waybar` reaches every instance (both bars).
  `reload_style_on_change: true` additionally watches the stylesheet
  and its `@import`s. `[man waybar(5); repo]`
- Root node `window#waybar`; section boxes `.modules-left` /
  `.modules-right`; module ids as listed above; `tooltip` is a separate
  node (not `window`), so GTK-theme tooltip backgrounds must be reset
  explicitly — the repo zeroes `tooltip`, `tooltip > box`,
  `tooltip > box > label` and styles `tooltip` itself.
  `[repo style.css comments; man per-module STYLE sections]`
- Font gotcha (repo comment): the text font carries no icons; a Nerd
  Font supplies every glyph. Do **not** name an icon font that is only
  installed as woff2 — Pango cannot load it and glyphs turn into tofu
  boxes. Repo stack: `Inter, "JetBrainsMono Nerd Font Propo",
  "JetBrainsMono Nerd Font", Roboto, ...`. `[repo style.css]`
- `#module:hover` works on any module. `[man waybar-styles(5)]`
- `cursor` option (config, not CSS): see Groups/states above.
  `[man waybar-styles(5)]`

## Headless rendering (gamescope)

- waybar 0.16 cannot render under headless gamescope 3.17: it requires
  `zxdg_output_manager_v1`, which gamescope does not advertise, and dies
  at startup with `Failed to acquire required resources.` Separately, no
  layer-shell client's pixels reach a gamescope capture at all — the
  frame-presentation gap and its stamps live in `gamescope.md`.
  `[repo tests/gamescope-render.sh; gamescope.md | 0.16.0-3 |
  2026-12-19]`
- Fallback for waybar layout work: property-level checks — module order
  and keys in `config.jsonc`, margins/spacing and CSS node ids in
  `style.css` — and `scripts/ui-shot.sh`'s FAIL line (waybar dies during
  settle, before any capture) as the report's one-line gap statement.
  `[2026-12-19 | task 168]`
