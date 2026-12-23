# dunst reference

Verified 2026-12-17 against the installed **dunst 1.13.2-3**
(`pacman -Q dunst`; `dunst --version` prints
`Dunst - A customizable and lightweight notification-daemon 1.13.2
(2026-03-18)`, compiled 2026-10-04, X11+Wayland support enabled,
SYSCONFDIR=/etc) and **libnotify 0.8.9-1** (`notify-send --version`
prints `notify-send 0.8.9`). `dunstify` ships with the dunst package
(`dunstify --version`: "shipped with Dunst 1.13.2").

Sources, by trust order when they disagree:

- **man**: dunst(1), dunst(5), dunstify(1), dunstctl(1) shipped with
  dunst 1.13.2-3; notify-send(1) shipped with libnotify 0.8.9-1.
  Extracted and read 2026-12-17.
- **help**: `dunst --help`, `dunstify --help`, `dunstctl --help`,
  `notify-send --help`, run 2026-12-17 (dunstify/notify-send help is
  localized on this host; flag lists identical to the man pages).
- **source**: upstream `dunst-project/dunst` master — `dunstctl`,
  `dunstify.c`, `src/notification.c`, `src/dbus.c`, `src/queues.c`,
  `src/settings_data.h` — re-checked at tag `v1.13.2` wherever behavior
  matters; libnotify `tools/notify-send.c` at tag `0.8.9`. Fetched
  2026-12-17. Where man/help/changelog and the installed code
  disagree, the installed code wins; see Disagreements below.
- **changelog**: upstream CHANGELOG.md, fetched 2026-12-17 (used for
  version history only).
- **host**: `pacman -Ql dunst libnotify` (shipped files), sample
  `/etc/dunst/dunstrc`, `/usr/lib/systemd/user/dunst.service`,
  `/usr/share/dbus-1/services/org.knopwob.dunst.service`, exit codes
  observed without a D-Bus session on 2026-12-17.
- **repo**: `modules/matugen/.config/matugen/templates/dunstrc`,
  `modules/matugen/.config/matugen/config.toml.in`,
  `modules/dunst/module.conf`, `packages/catalog.tsv`,
  `modules/autostart/.local/bin/autostart.sh`,
  `modules/rofi/.local/bin/dunst-history.sh`,
  `modules/waybar/.config/waybar/config.jsonc`,
  `modules/control-center/.local/bin/dotfiles-control-center`,
  `modules/control-center/.local/bin/dotfiles-monitor-layout.sh`,
  `modules/hypr/.config/hypr/hyprland.lua`,
  `scripts/audit.sh`, `lib/secrets.sh`, `tests/control-center.sh`.

Stamp format: `[version | date | source]`, see `INDEX.md`.

## What dunst is

- Configurable, lightweight notification daemon implementing
  `org.freedesktop.Notifications` (freedesktop spec); BSD 3-Clause.
  `[man dunst(1)]`
- The dunst package ships three binaries: `dunst` (daemon), `dunstify`
  (notify-send-alike client), `dunstctl` (control). `notify-send`
  comes from the separate libnotify package. `[host pacman -Ql]`
- On Wayland dunst creates a layer-shell "desktop layer" surface, not a
  regular window: no window title/class, no global hotkeys (bind
  `dunstctl` commands in the WM instead). xdg-shell fallback since
  1.13.0. `[man dunst(5) WAYLAND; changelog 1.13.0]`
- Notifications are placed relative to the status bar and never cover
  it: with waybar at `top` (this repo), `origin = top-right`
  notifications appear pushed down by the bar height.
  `[man dunst(5) WAYLAND; repo waybar config.jsonc]`

## Starting dunst

- The repo starts dunst from `autostart.sh`: DEFAULTS entry
  `dunst|uwsm app -- dunst` (no `-conf`, so dunst searches the XDG
  config dirs). `[repo autostart.sh:32]`
- No systemd service is enabled: `modules/dunst/module.conf` has
  `SERVICES=()`. `[repo module.conf]`
- The package still ships `dunst.service` (Type=dbus,
  BusName=`org.freedesktop.Notifications`, `ExecReload=dunstctl
  reload`, PartOf/After=graphical-session.target,
  Slice=session.slice) and D-Bus activation
  `org.knopwob.dunst.service` (Exec=`/usr/bin/dunst`,
  SystemdService=dunst.service): D-Bus can autostart dunst on the
  first notification. The man discourages relying on that when
  multiple notification daemons are installed. `[host; man dunst(1)
  Autostarting]`
- `dunstctl reload` is wired to systemd service reload since 1.13.1;
  the unit's ExecReload runs it. `[changelog 1.13.1; host
  dunst.service]`

### dunst CLI flags

From `dunst --help` and dunst(1):

| Flag | Effect |
|---|---|
| `-h`, `-help`, `--help` | show help |
| `-v`, `-version`, `--version` | version; since 1.12.0 also prints compile-time options |
| `-conf`, `-config`, `--config FILE` | explicit config; disables the search; if it cannot be opened dunst warns and falls back to internal defaults. `dunst -conf - </dev/null` forces the defaults (handy for testing) |
| `-verbosity`, `--verbosity LEVEL` | `crit`/`warn`/`mesg` (default)/`info`/`debug` log level |
| `-print`, `--print` | print notifications to stdout (logging, writing rules, piping into scripts) |
| `-startup_notification`, `--startup_notification` | display a notification on startup |

`[help; man dunst(1); changelog 1.12.0]`

- SIGUSR1 pauses, SIGUSR2 unpauses; prefer `dunstctl set-paused` —
  the signal meanings are not stable. While paused, notifications are
  queued, not shown; wrapping the pause around a screen locker
  prevents flicker through the lock, and the queued notifications
  appear after unpause. `[man dunst(1) MISCELLANEOUS]`

## Config file lookup and reload

Search order, most important first; each base directory contributes
`dunst/dunstrc` plus drop-ins:

1. `$XDG_CONFIG_HOME` (`~/.config` if unset or empty)
2. `$XDG_CONFIG_DIRS` (`/etc` if unset or empty; `:`-separated list)

`[man dunst(1) FILES]`

- `dunstrc.d/*.conf` drop-ins (since 1.8.0) override the base
  `dunstrc` of the same base directory; the last in lexical order wins
  (commonly numbered `00-`..`99-`); only `.conf` files are read.
  Drop-ins apply only to the last base config found.
  `[man dunst(1) FILES; changelog 1.8.0]`
- System-wide sample: `/etc/dunst/dunstrc` (shipped; least important).
  On Arch the path is `/etc/dunst/dunstrc`, not the wiki's
  `/etc/xdg/dunst/dunstrc`. `[host pacman -Ql dunst; man dunst(1)]`
- `--config FILE` overrides the search; a nonexistent explicit path
  warns and falls back to internal defaults (not fatal).
  `[man dunst(1)]`
- `dunstctl reload [dunstrc ...]` reloads the running instance;
  arguments are space/comma-separated file lists, defaulting to the
  config of dunst's first invocation. On reload all rules are
  re-applied to the original notifications, so modifications made by
  previous rules are not taken into account. `[man dunst(1/5);
  source dunstctl]`

## dunstrc format

Ini-like: `[section]` headers, `key = value` pairs; whitespace is
purely cosmetic. `[man dunst(5)]`

Section kinds:

| Section | Filter | Purpose |
|---|---|---|
| `[global]` | none — matches all notifications | general settings; rule-style keys also work here and apply to all notifications (since 1.7.0) |
| `[urgency_low]`, `[urgency_normal]`, `[urgency_critical]` | implied urgency | per-urgency defaults |
| `[experimental]` | none | unstable options; may break between releases |
| any other name | whatever filter keys it defines | a rule (see Rules) |

`[man dunst(5); changelog 1.7.0]`

Value formats:

- Colors: `#RGB`/`#RRGGBB`, optionally with alpha (`#RGBA`/
  `#RRGGBBAA`). `#` starts a comment, so quote any value containing
  it: `separator_color="#123456"`. `[man dunst(5) COLORS]`
- Booleans: `true`/`false` and `yes`/`no` both parse (the shipped
  sample uses `yes`/`no`, e.g. `indicate_hidden = yes`).
  `[source settings_data.h yes/no enum | 1.13.2 | 2026-12-17]`
- Time: decimal integer + unit `ms`, `s`, `m`, `h`, `d` (no unit =
  seconds), e.g. `1000ms`, `10m`; `timeout = 0` never expires.
  `[man dunst(5) TIME FORMAT]`
- dunst warns about non-existing/invalid settings (since 1.7.0).
  `[changelog 1.7.0]`

## global options

Defaults from dunst(5) at 1.13.2-3 (width/height/font cross-checked
against `settings_data.h`). Options marked *rule* are rule-style
attributes that also work in `[global]`. X11-only / Wayland-only
options are marked.

Display and monitor:

| Option | Default | Notes |
|---|---|---|
| `monitor` | `0` | monitor name or index from 0; overridden by `follow` != none |
| `follow` | `none` | `none`/`mouse`/`keyboard`; on Wayland mouse and keyboard are identical — the compositor picks the output last interacted with |
| `layer` | `overlay` | Wayland only; `bottom`/`top`/`overlay`; overlay shows above fullscreen windows (compositor-dependent) |
| `force_xwayland` | `false` | Wayland only; force X11 output |
| `force_xinerama` | `false` | X11 only; legacy multi-monitor |
| `scale` | `0` | X11 only; 0 = auto-detect; avoid fractional factors |
| `transparency` | `0` | X11 only; 0-100, whole window |
| `per_monitor_dpi` | `false` | `[experimental]`, X11 only |

Geometry and layout:

| Option | Default | Notes |
|---|---|---|
| `width` | `300` | constant, or `(min, max)`; values above the screen width are clamped |
| `height` | `(0, 300)` | dynamic since 1.12.0 (BREAKING); on <= 1.11 a single value meant `(0, value)` |
| `origin` | `top-right` | top-left/top-center/top-right/bottom-left/bottom-center/bottom-right/left-center/center/right-center |
| `offset` | `(10, 50)` | `(horizontal, vertical)` px from the origin corner; old `NxN` syntax still accepted; negative offsets allowed since 1.8.0 |
| `notification_limit` | `20` | 0 = no limit; with `indicate_hidden` the last slot shows the hidden count |
| `indicate_hidden` | `true` | reduces the visible limit by 1 for the "+N more" message |
| `idle_threshold` | `0` | 0 disables; does not work on xwayland; transient notifications bypass it |
| `gap_size` | `0` | > 0: `separator_height` ignored, a `frame_width` border is drawn around each notification instead; needs a compositor; gaps are not clickable |
| `separator_height` | `2` | 0 = no separating line |
| `padding` | `8` | vertical content padding |
| `horizontal_padding` | `8` | horizontal content padding |
| `text_icon_padding` | `0` | text-to-icon gap; non-zero overwrites `horizontal_padding` between text and icon |
| `frame_width` | `3` | 0 disables |
| `separator_color` | `frame` | `auto`/`foreground`/`frame`/color |
| `corner_radius` | `0` | whole window shaped; auto-lowered to half the notification height if it would clip content |
| `corners` | `all` | none/all/single corners or list; ignored when radius is 0 |

Text:

| Option | Default | Notes |
|---|---|---|
| `font` | `Monospace 8` | Pango font description; comma-separated font sets allowed |
| `line_height` | `0` | extra spacing between text lines |
| `format` | `<b>%s</b>\n%b` | see format specifiers below |
| `vertical_alignment` | `center` | top/center/bottom |
| `alignment` *rule* | `left` | left/center/right |
| `markup` *rule* | `no` | `full` (small HTML subset)/`strip` (discouraged outside broken-client rules)/`no`; markup in `format` is always parsed |
| `word_wrap` *rule* | `true` | wrap long lines, growing height |
| `ellipsize` *rule* | `middle` | start/middle/end, for non-wrapped or overflowing lines |
| `ignore_newline` | `false` | replace newlines with whitespace |
| `show_age_threshold` | `60` | show age after this time; -1 disables |
| `stack_duplicates` | `true` | duplicate = same appname, summary, body, icon, urgency (appid must also match since 1.7.0) |
| `hide_duplicate_count` | `false` | hide the stacked-duplicate counter |
| `show_indicators` | `true` | prepend `(A)` for actions, `(U)` for URLs |
| `ignore_dbusclose` | `false` | ignore the client's dbus Close (enforce the dunst timeout) |

Icons:

| Option | Default | Notes |
|---|---|---|
| `icon_path` | gnome 16x16 status/devices | colon-separated search paths; legacy lookup only |
| `icon_theme` | `Adwaita` | comma-separated theme *directory* names; used by recursive lookup |
| `enable_recursive_icon_lookup` | `false` | new lookup: set `icon_theme`, forget `icon_path` |
| `icon_position` *rule* | `left` | left/right/top/off |
| `min_icon_size` *rule* | `32` | scale smaller icons up |
| `max_icon_size` *rule* | `128` | scale larger icons down; 0 disables; wins over min |
| `icon_corner_radius` | `0` | icon rounding |
| `icon_corners` | `all` | which corners to round |

Progress bar (drawn when a `value` hint arrives and `progress_bar` is
true):

| Option | Default |
|---|---|
| `progress_bar` | `true` |
| `progress_bar_height` | `10` (incl. frame; keep > 2x frame width) |
| `progress_bar_min_width` | `150` |
| `progress_bar_max_width` | `300` |
| `progress_bar_frame_width` | `1` |
| `progress_bar_corner_radius` | `0` |
| `progress_bar_corners` | `all` |
| `progress_bar_horizontal_alignment` | `center` (left/center/right) |

The `highlight` color (or a comma-separated list of colors = linear
gradient since 1.12.0) colors the progress bar. `[man dunst(5);
changelog 1.12.0]`

History, menus, scripts, misc:

| Option | Default | Notes |
|---|---|---|
| `sticky_history` | `true` | history-recalled notifications do not time out |
| `history_length` | `20` | in-memory history cap |
| `dmenu` | `/usr/bin/dmenu -p dunst` | context-menu command (dmenu-compatible) |
| `browser` | `/usr/bin/xdg-open` | URL opener; the URL is appended |
| `always_run_script` | `true` | run rule scripts even when `format = ""` suppresses the notification |
| `title` / `class` | `Dunst` | X11 only: `_NET_WM_NAME` / WM_CLASS |
| `sort` | `true` | `true`/`urgency_descending` (critical first), `false`/`id`, `urgency_ascending`, `update` (most recent on top); reversed automatically when the window is at the screen bottom |
| `default_pause_level` | `0` | 0-100 pause level set on startup |
| `override_pause_level` *rule* | `0` | 0-100; see Pause |
| `frame_color` *rule* | `#888888` | frame color (shipped sample sets `#aaaaaa` in `[global]`) |
| `highlight` *rule* | unset | progress-bar color; gradient type — a single color or a comma-separated list; also settable via the `hlcolor` hint |

`[man dunst(5); source settings_data.h | 1.13.2-3 | 2026-12-17]`

Mouse bindings (Wayland touch acts as left click; comma-separated
lists run in sequence):

| Option | Built-in default | Shipped sample / repo |
|---|---|---|
| `mouse_left_click` | `close_current` | same |
| `mouse_middle_click` | `do_action, remove_current` | `do_action, close_current` |
| `mouse_right_click` | `close_all` | same |

Action values: `none`, `do_action` (invoke `action_name` rule's
action, else context menu), `open_url`, `close_current`, `close_all`,
`context`, `context_all`, plus `remove_current` (close and remove from
history, added 1.13.0 — missing from the man's value list; see
Disagreements). `[man dunst(5); host /etc/dunst/dunstrc; changelog
1.13.0]`

Keyboard shortcuts exist for X11 only, in `[global]`: `close`,
`close_all`, `history`, `context` ("Modifier+key", modifiers
ctrl/mod1-mod4). The standalone `[shortcuts]` section was removed in
1.7.0; bind `dunstctl` commands in the WM instead (what the repo
does). `[man dunst(5); changelog 1.7.0]`

### format specifiers

`format` placeholders (verified in `notification.c` at 1.13.2 —
unknown `%X` logs "format_string %X is unknown" and is left as-is):

| Spec | Replaced with |
|---|---|
| `%a` | appname |
| `%s` | summary |
| `%b` | body (respects the `markup` setting) |
| `%c` | category |
| `%S` | stack_tag |
| `%i` | iconname including path |
| `%I` | iconname without path |
| `%p` | progress as `[N%]` |
| `%n` | progress as `N` |
| `%%` | literal `%` |

Missing attributes remove the placeholder. Markup tags inside
`format` are always parsed regardless of `markup`; escape a literal
`&` as `&amp;`. `\n`/`\t` in `format` become newline/tab. There is no
`%U` in 1.13.2 despite the 1.13.0 changelog mention (see
Disagreements). `[source notification.c format_string | 1.13.2 |
2026-12-17; man dunst(5)]`

## Rules

A rule is any section that is not `global`, `urgency_*`, or
`experimental`. Filter keys decide what matches; all present filters
must match (logical AND); no filters = matches everything. Rules are
applied in order of appearance — a rule's modification can change
whether later rules match. `[man dunst(5) RULES]`

Filter attributes: `appname` (locale-dependent; prefer
`desktop_entry`), `body`, `category`, `desktop_entry`, `icon`,
`match_transient`, `match_dbus_timeout`, `msg_urgency` (urgency as set
by client or earlier rule), `stack_tag`, `summary`. String matching
supports shell-like globbing; regex via `enable_posix_regex` (default
`false` -> `fnmatch(3)` without flags: `*` wildcard, no partial
matches) or experimental `enable_pcre_regex` (overrides the posix
setting). `[man dunst(5)]`

Modifying attributes (selected; full list in dunst(5) RULES):
`background`, `foreground`, `highlight`, `format`, `frame_color`,
`fullscreen` (`delay`/`show` (default)/`pushback`/`suppress` — how
notifications behave while a fullscreen window is focused),
`min_icon_size`, `max_icon_size`, `new_icon` (overrides the sent
icon; wordexp expansion), `default_icon` (only when no icon was
sent), `icon_position`, `set_stack_tag`, `set_transient`,
`set_category`, `timeout`, `override_dbus_timeout` (takes precedence
over `timeout`), `urgency`, `override_pause_level`, `skip_display`
(history only, not displayed), `history_ignore` (displayed but not
recalled), `action_name` (default action for `do_action`, default
`default`), `word_wrap`, `ellipsize`, `alignment`, `hide_text` (icon
and progress bar only), `markup`. `[man dunst(5)]`

Gotcha: the `urgency` modifying attribute does NOT re-apply the
`urgency_*` section attributes — the new urgency is only visible to
rules defined later; match it with `msg_urgency`. `[man dunst(5)
IMPORTANT NOTE]`

Runtime control: `dunstctl rule <name> enable|disable|toggle`,
`dunstctl rules [--json]` (1.7.2 / 1.12.0). `[man dunstctl(1);
changelog]`

Example rule (from the man): match only notify-send messages —

```ini
[notify-send-only]
appname = "notify-send"
```

### Scripting

A rule can run a script on every match via `script = <command>`.
Environment passed to the script: `DUNST_APP_NAME`, `DUNST_SUMMARY`,
`DUNST_BODY`, `DUNST_ICON_PATH`, `DUNST_URGENCY` (`LOW`/`NORMAL`/
`CRITICAL`), `DUNST_ID`, `DUNST_PROGRESS`, `DUNST_CATEGORY`,
`DUNST_STACK_TAG`, `DUNST_URLS` (newline-separated), `DUNST_TIMEOUT`,
`DUNST_TIMESTAMP`, `DUNST_DESKTOP_ENTRY` (1.7.1). Some may be empty.
Legacy positional arguments: appname, summary, body, icon_path,
urgency. `[man dunst(5) SCRIPTING; changelog 1.7.1]`

- The `script` value is expanded with wordexp(3) (command
  substitution disabled); a relative name is searched in `PATH`.
- Suppressed notifications (`format = ""`) only run the script when
  `always_run_script = true`. `[man dunst(5)]`
- To see what a notification carries (for writing rules), run
  `dunst -print`. `[man dunst(1)]`

## urgency sections

`urgency_low`, `urgency_normal`, `urgency_critical` set per-urgency
defaults. The man lists background, foreground, highlight, timeout,
frame_color and icon as modifiable there; the shipped sample (and the
repo template) also use `default_icon` and `override_pause_level` in
these sections. The old command-line per-urgency color options were
removed long ago in favor of rules (upstream issue #328).
`[man dunst(5); host /etc/dunst/dunstrc; repo templates/dunstrc]`

## dunstify

`dunstify [OPTION...] SUMMARY [BODY]` — notify-send alternative
shipped with dunst. Defaults: app-name `dunstify`, urgency `normal`,
timeout = server default (dunst applies the urgency-section
`timeout`). `[source dunstify.c | 1.13.2 | 2026-12-17]`

| Flag | Effect |
|---|---|
| `-a`, `--app-name=NAME` | app name (legacy alias `--appname`) |
| `-u`, `--urgency=URG` | `low`/`normal`/`critical`; the first character decides (l/L, n/N, c/C) and `0`/`1`/`2` also work; unknown value warns and assumes normal |
| `-h`, `--hint=TYPE:NAME:VALUE` | hint; implemented types: `int`, `double`, `string`, `byte` (the man also lists BOOLEAN/VARIANT — not implemented in dunstify.c, see Disagreements); legacy alias `--hints` |
| `-A`, `--action=ACTION` | action; format `name,label` (comma-separated, both parts required, else "Malformed action"); repeatable. Note: NOT notify-send's `NAME=Text` form; the man documents no format |
| `-e`, `--transient` | set the `transient` hint to boolean true |
| `-t`, `--expire-time=MS` | expiry in ms (legacy alias `--timeout`) |
| `-i`, `--icon=ICON` | icon name or path |
| `-I`, `--raw-icon=PATH` | send the file at PATH as raw image data (legacy alias `--raw_icon`) |
| `-c`, `--category=TYPE` | category |
| `-p`, `--print-id` | print the notification ID (legacy alias `--printid`) |
| `-r`, `--replace-id=ID` | replace the notification with that ID (legacy alias `--replace`) |
| `-C`, `--close=ID` | close the notification with that ID and exit |
| `-w`, `--wait` | block until closed and print the close reason (legacy aliases `-b`, `--block`) |
| `--stack-tag=TAG` | set the dunst stack tag (same tag + same appid replaces the earlier notification); equivalent to `-h string:x-dunst-stack-tag:TAG`; new in 1.13.2 |
| `--capabilities` | print server capabilities and exit |
| `--serverinfo` | print server information and exit |
| `-v`, `--version` | version (not present on dunst < 1.13) |

`[man dunstify(1); help; source dunstify.c add_action/add_hint/
set_urgency | 1.13.2 | 2026-12-17]`

- The BODY goes through `g_strcompress`: C escapes (`\n`, `\t`, `\\`)
  are interpreted. notify-send does not do this. `[source dunstify.c]`
- 1.13.1 renamed dunstify's options to match notify-send; the old
  spellings remain as legacy aliases (all listed above).
  `[changelog 1.13.1; help]`
- Action callbacks print the close-reason integer, not the action
  name (notify-send prints the chosen action's name). `[source
  dunstify.c actioned]`

## notify-send (libnotify 0.8.9) compatibility

`notify-send [OPTION...] SUMMARY [BODY]`. Flags: `-u/--urgency`,
`-t/--expire-time`, `-a/--app-name`, `-i/--icon`, `-n/--app-icon`,
`-c/--category`, `-e/--transient`, `-h/--hint=TYPE:NAME:VALUE`
(boolean/int/double/string/byte/variant), `-p/--print-id`,
`--id-fd`, `-r/--replace-id`, `-w/--wait` (expire-time caps the
wait), `-A/--action=[NAME=]Text` (implies `--wait`; prints the chosen
action's name; unnamed actions get numeric names — the 0.8.9 code
numbers them from 1, the compiled help text still says "starting with
0" — see Disagreements), `--selected-action-fd`,
`--activation-token-fd`, `-v/--version`. `[man notify-send(1); help;
source notify-send.c 0.8.9]`

Differences that matter when swapping one for the other:

- `-A` format: notify-send `NAME=Text` (`=`), dunstify `name,label`
  (`,`); dunstify requires the name.
- notify-send only: `-n/--app-icon`, `--id-fd`,
  `--selected-action-fd`, `--activation-token-fd`.
- dunstify only: `-C/--close`, `-I/--raw-icon`, `--stack-tag`,
  `--capabilities`, `--serverinfo`.
- dunstify interprets escapes in BODY; notify-send does not.

### dunst-specific hints (notify-send -h and dunstify -h alike)

| Hint | Type | Effect |
|---|---|---|
| `fgcolor`, `bgcolor`, `frcolor`, `hlcolor` | string | override foreground/background/frame/highlight colors |
| `value` | int/uint | progress 0-100; draws the progress bar (`progress_bar = true`) |
| `image-path` (alias `image_path`) | string | icon name or path |
| `image-data` (aliases `image_data`, `icon_data`) | variant | raw image stream |
| `category` | string | category |
| `desktop-entry` | string | desktop entry |
| `transient` | int/bool | transient: bypasses `idle_threshold` |
| `x-dunst-stack-tag` (alias `x-canonical-private-synchronous`) | string | stack tag: same tag replaces the earlier notification |

`[man dunst(5) NOTIFY-SEND HINTS]` Examples from the man:

```sh
notify-send -h string:fgcolor:#ff4444 "hello"
notify-send -h int:value:42 "Working ..."
notify-send -h string:x-canonical-private-synchronous:volume "Muted"
```

Actions and URLs: with `show_indicators = true`, `(A)` marks
notifications with actions and `(U)` those with URLs. The context
menu (`dunstctl context`, middle click, X11 keyboard shortcut) needs
a dmenu-compatible command (`dmenu` setting); middle click invokes the
default/only action, or opens the context menu when there are
multiple. URLs behave the same when there are no actions.
`[man dunst(5) ACTIONS]` dmenu is NOT installed on this host, and no
repo caller sends actions — see Repo usage.

## dunstctl

`dunstctl COMMAND [PARAMETER]`; talks D-Bus (needs `dbus-send`;
`history` and `rules` use `busctl`, bare `rules` also pipes through
`jq`). When dunst is unreachable (no session bus, dunst not running):
error messages and exit 1 — observed for `is-paused`, `count`,
`history`, `debug` in a sandbox without D-Bus on 2026-12-17.
`[source dunstctl; sandbox]`

| Command | Effect |
|---|---|
| `action [pos]` | invoke the default action of the notification at `pos` (0-based from the top), or open its context menu; opens the URL when there is no action (1.12.0) |
| `close [ID]` | close the topmost/most recent notification, or the one with the given ID |
| `close-all` | close all displayed notifications |
| `context` | open the context menu for the current notification |
| `count [displayed\|history\|waiting]` | counts; with no argument prints all three (Waiting / Currently displayed / History), with an argument prints the bare number |
| `history` | export the history as JSON (below) |
| `history-clear` | delete all notifications from the history |
| `history-pop [ID]` | redisplay the most recently closed notification (repeatable, FILO, up to `history_length`), or the notification with the given ID |
| `history-rm ID` | remove one notification from the history |
| `is-paused [-e\|--exit-code]` | print `true`/`false`; the `paused` property is derived as `pause_level != 0`, so `set-pause-level` > 0 also reports true. `-e`: exit 0 when paused, 1 when not (see Disagreements) |
| `set-paused true\|false\|toggle` | pause (level 100) / resume (level 0) / toggle |
| `get-pause-level` | print the pause level (0 not paused, 100 maximal) |
| `set-pause-level [level]` | set the pause level directly (no leading zeros) |
| `rule <name> enable\|disable\|toggle` | enable/disable/toggle a named rule |
| `rules [--json]` | list configured rules |
| `reload [dunstrc ...]` | reload the config (see Config file lookup and reload) |
| `debug` | contact dunst, check for common faults; prints `dunst version:` from GetServerInformation and fails when another notification manager owns the bus |

`[man dunstctl(1); help; source dunstctl | 1.13.2 | 2026-12-17]`

### dunstctl history JSON

`dunstctl history` prints the D-Bus `NotificationListHistory` result
(`aa{sv}`) as busctl JSON: `{"data": [[ {...}, ... ]]}`. The outer
array is per output (usually one inner array; the repo script and
upstream's contrib script both read `.data[0][]`). Each notification
object carries these keys; busctl wraps every value as
`{"data": <value>, "type": <typecode>}`:

| Keys | Type | Notes |
|---|---|---|
| `appname`, `summary`, `body`, `message`, `category`, `default_action_name`, `icon_path`, `stack_tag`, `urls`, `urgency` | string | `urgency`: `LOW`/`NORMAL`/`CRITICAL`; `urls`: newline-separated; `message`: the rendered format |
| `id`, `progress` | int32 | |
| `timestamp`, `timeout` | int64 | `timestamp` = microseconds since epoch (upstream's contrib script divides by 1000000) |

`[source dbus.c NotificationListHistory | 1.13.2 | 2026-12-17;
upstream contrib/notification-history.sh; repo dunst-history.sh]`

Repo example (modules/rofi/.local/bin/dunst-history.sh):

```sh
dunstctl history | jq -r '
  .data[0][]? |
  "[\(.appname.data // "System")] \(.summary.data // "")"'
```

- Actions are invalidated once a notification is closed — a
  history-recalled notification cannot re-execute its actions.
  `[man dunst(5) HISTORY]`
- Recalled notifications time out like fresh ones unless
  `sticky_history = true`. `[man dunst(5)]`

## Pause and pause levels

- `set-paused true` sets pause level 100, `false` sets 0; the D-Bus
  `paused` property is derived as `pause_level != 0`, so
  `set-pause-level N` (N > 0) also makes `is-paused` report true.
  `[man dunstctl(1); source dbus.c property get | 1.13.2 |
  2026-12-17]`
- While paused, notifications are kept in a queue and not shown.
  `[man dunst(1)]`
- A notification is shown while `pause_level <= override_pause_level`
  (`queues.c`: not ready when `status.pause_level >
  n->override_pause_level`). Example: `set-pause-level 60` still
  shows notifications with `override_pause_level >= 60` (the man's
  battery example). `[source queues.c | 1.13.2 | 2026-12-17; man
  dunst(5)]`
- `default_pause_level` (0-100) sets the startup level; the repo does
  not set it (0). `[man dunst(5); repo templates/dunstrc]`
- The repo toggles pause from waybar (`custom/dunst` on-click) and
  the control center, refreshing waybar with SIGRTMIN+8 afterwards.
  `[repo waybar config.jsonc; dotfiles-control-center]`

## Wayland notes

- Native Wayland support since 1.6.0; layer-shell "desktop layer"
  (no title/class possible); xdg-shell fallback since 1.13.0.
  `[man dunst(5) WAYLAND; changelog]`
- No global hotkeys: bind `dunstctl` commands in the WM. The repo
  binds `dunst-history.sh` to `mainMod + H`. `[man dunst(5); repo
  hyprland.lua:152]`
- Fullscreen handling (`fullscreen` rule: delay/show/pushback/
  suppress) relies on the foreign-toplevel protocol (dunst ships
  `wlr-foreign-toplevel-management-unstable-v1`); with `follow =
  mouse`/`keyboard` dunst cannot tell which output is fullscreen and
  delays/pushbacks if any output is. `[source src/wayland/protocols/;
  man dunst(5)]`
- `layer = overlay` puts notifications above fullscreen windows
  (compositor-dependent). The repo does not set `layer` (default
  overlay). `[man dunst(5); repo templates/dunstrc]`
- `idle_threshold` does not work on xwayland. `[man dunst(5)]`
- `force_xwayland = true` falls back to X11 output when something is
  broken. `[man dunst(5)]`
- `pause_on_mouse_over` (`[experimental]`, Wayland only, 1.13.1):
  pause the timeout while hovering. `[man dunst(5); changelog
  1.13.1]`

## Repo usage

- Packages: `dunst` (catalog: Notifications/main) and `libnotify`
  (Hyprland/pkg). `modules/dunst/module.conf`:
  `PACKAGES=(dunst libnotify)`, no services, no requires.
  `[repo catalog.tsv; module.conf]`
- Config pipeline: `modules/matugen/.config/matugen/templates/dunstrc`
  (stowed to `~/.config/matugen/templates/dunstrc`) is rendered by
  matugen into `~/.config/dunst/dunstrc` — `[templates.dunst]` in
  `config.toml.in`: input `~/.config/matugen/templates/dunstrc`,
  output `~/.config/dunst/dunstrc`, `post_hook = 'dunstctl reload'`.
  The repo ships no static dunstrc; the rendered file is generated
  output (`scripts/audit.sh` checks no `dunstrc` is tracked;
  `lib/secrets.sh` lists `modules/dunst/.config/dunst/dunstrc` as
  generated-output). `[repo; scripts/audit.sh:56; lib/secrets.sh:140]`
- Template highlights: `follow = mouse`, `width = 400`, `origin =
  top-right`, `offset = (10, 20)`, `corner_radius = 10`, `font =
  Inter 11`, `markup = full`, `format` wraps `%s` in a primary-color
  `<span>` with `<big>`, `enable_recursive_icon_lookup = true` +
  `icon_theme = breeze-dark`, `mouse_middle_click = do_action,
  close_current`, urgency timeouts 10/10/0 with `override_pause_level`
  30/60 and matugen colors (surface/on_surface/primary_container/
  error). Deviations from the shipped sample: `follow` (none ->
  mouse), `width` (300 -> 400), `offset` ((10, 50) -> (10, 20)),
  `horizontal_padding` (8 -> 15), `font` (Monospace 8 -> Inter 11),
  `corner_radius` (0 -> 10), `icon_theme` (Adwaita -> breeze-dark),
  `format`, colors. `[repo templates/dunstrc; host
  /etc/dunst/dunstrc]`
- The repo template has no rule sections, no `dunstrc.d` drop-ins, no
  regex settings. `[repo templates/dunstrc]`
- Notification callers (all route through a local `notify()` helper:
  dunstify -> notify-send -> printf, always `-a "<name>"`, output
  silenced with `>/dev/null 2>&1 || true`):

| Caller | Command |
|---|---|
| `autostart.sh` `notify_msg` | `dunstify -a "Autostart"` |
| `dotfiles-control-center` | `dunstify -a "Control Center"` |
| `dotfiles-monitor-layout.sh` | `dunstify -a "Monitor layout"` |
| `battery-alert.sh` | `notify-send -a "Battery"` (no dunstify branch); passes `-u critical` through for critical battery |
| `greeter.sh` | `notify-send -a "Session lock"` |
| `lock-screen.sh` | `notify-send -a "Lock screen"` (when no lock helper is installed) |
| `nightlight.sh` | `notify-send -a "Night light"` |
| `record.sh` | `notify-send -a "Recorder"` |
| `waybar-update.sh` | `notify-send -a "dotfiles"` |
| `monitor-profiles.sh` | `notify-send -a monitor-profiles -i video-display "Monitor profile"` |

`[repo grep 2026-12-17]`

- No caller uses `-A` actions, `-h` hints, or stack tags; the only
  urgency flag is battery-alert's `-u critical`. `[repo grep
  2026-12-17]`
- `dunstctl` callers: waybar `custom/dunst` module (polls
  `dunstctl is-paused` every 30 s, `signal = 8` for refresh, on-click
  `dunstctl set-paused toggle && pkill -RTMIN+8 waybar`, bell /
  bell-slash icons), control-center `notifications_toggle` /
  `notifications_label` (`is-paused` -> `set-paused false/true` +
  waybar refresh), matugen `post_hook` (`dunstctl reload`), rofi
  `dunst-history.sh`. `[repo waybar config.jsonc;
  dotfiles-control-center; config.toml.in]`
- `dunst-history.sh` (bound to `mainMod + H`): `dunstctl history` ->
  `jq` over `.data[0][]` (`appname`/`summary`/`body`) -> rofi
  `-dmenu` -> `wl-copy`. Guards: missing dunstctl/jq, invalid JSON
  (dunst unreachable), empty history. `[repo dunst-history.sh;
  hyprland.lua:48,152]`
- Tests stub `dunstify` (control-center.sh logs monitor-layout
  notifications) and check the control center's dunstctl guards.
  `[tests/control-center.sh:1402,2067-2106]`

## Disagreements and gotchas

Installed version wins on every item; sources checked 2026-12-17.

- **Sample config path**: Arch ships `/etc/dunst/dunstrc`
  (`pacman -Ql dunst`); the wiki Home page says
  `/etc/xdg/dunst/dunstrc` "(or possibly `/etc/dunst/dunstrc`,
  depending on your platform)"; dunst(1) says "usually
  `/etc/dunst/dunstrc`" (previously `/usr/share/dunst/dunstrc`).
  `[host; wiki; man dunst(1)]`
- **`mouse_middle_click` default**: the man's built-in default is
  `do_action, remove_current`; the shipped sample and the repo
  template use `do_action, close_current`. `remove_current` (1.13.0:
  close and remove from history) is missing from the man's
  mouse-action value list. `[man dunst(5); host
  /etc/dunst/dunstrc; changelog 1.13.0]`
- **dunstify hint types**: dunstify(1) lists BOOLEAN, INT, DOUBLE,
  STRING, BYTE, VARIANT; `dunstify.c` at v1.13.2 implements only
  int/double/string/byte and rejects the rest ("Malformed hint.
  Expected a type of int, double, string or byte"). libnotify itself
  parses boolean/variant hints, but dunstify's wrapper never sends
  them. `[source dunstify.c add_hint | 1.13.2 | 2026-12-17]`
- **dunstify `-A` format**: `name,label` (comma), both parts
  required; notify-send uses `NAME=Text` (`=`). Neither man page
  documents the format. `[source dunstify.c add_action; man
  notify-send(1)]`
- **notify-send unnamed action indices**: the 0.8.9 code numbers them
  from 1 (`name = g_strdup_printf("%d", i)` after `i++`); the man
  page agrees ("starting with 1"); the compiled `--help` string still
  says "starting with 0" — stale. Upstream NEWS 0.8.9: "notify-send:
  Start action ID from 1 as docs states". `[source notify-send.c
  0.8.9; man notify-send(1); NEWS]`
- **`is-paused -e` exit code**: the installed dunstctl exits 0 when
  paused and 1 when not (`exit 1` only in the `paused = false`
  branch, under `set -eu`); CHANGELOG 1.12.0 says "exit with 1 when
  paused" — the opposite. Also the man describes is-paused as
  "Check if dunst is currently running or paused"; it actually reads
  the derived `paused` property (`pause_level != 0`), so
  `set-pause-level 50` also reports true. `[source dunstctl; source
  dbus.c; changelog 1.12.0]`
- **`%U` format specifier**: CHANGELOG 1.13.0 lists "%c, %U"; the
  1.13.2 `notification.c` and dunst(5) have `%c` but no `%U`.
  `[source notification.c; man dunst(5)]`
- **Urgency-section attribute list**: dunst(5) says only background,
  foreground, highlight, timeout, frame_color, icon can be modified
  there; the shipped sample and the repo template also set
  `default_icon` and `override_pause_level` in `urgency_*`.
  `[man dunst(5); host /etc/dunst/dunstrc; repo templates/dunstrc]`
- **`enable_posix_regex` defaults to false**: string rule filters
  then use `fnmatch(3)` without flags — `*` wildcard, no partial
  matches ("abc" matches only "abc"). The man recommends enabling
  it; it "will eventually become the default". The repo sets neither
  regex option and defines no rules. `[man dunst(5)]`
- **`dunst -conf - </dev/null`** forces the internal defaults —
  quick way to test without any config. `[man dunst(1)]`
- **dunstify BODY escapes**: `g_strcompress` interprets `\n`, `\t`,
  `\\` in the body; notify-send passes the body through untouched.
  `[source dunstify.c]`
- **Context menus need a dmenu-compatible command**: the repo's
  `dmenu = /usr/bin/dmenu -p dunst:` points at a binary that is not
  installed on this host; harmless because no repo caller sends
  actions, but a custom dunstrc wanting actions must point `dmenu`
  at a rofi `-dmenu` wrapper or install dmenu. `[host command -v
  dmenu; repo templates/dunstrc]`
- **dunstctl exits 1 when dunst is unreachable** (no session bus or
  daemon); `dunst-history.sh` still guards its output with
  `jq -e .` before parsing. `[sandbox 2026-12-17; repo
  dunst-history.sh]`
