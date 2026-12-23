# hyprlock reference

Verified 2026-12-17 against the installed **hyprlock 0.9.8-1**
(`pacman -Q hyprlock`; `hyprlock --version` prints
`Hyprlock version v0.9.8`).

Sources, by trust order when they disagree:

- **help**: `hyprlock --help` output, run 2026-12-17.
- **source**: upstream tag `v0.9.8` (matches the installed package;
  Arch 0.9.8-1 builds from the same tag), files `src/main.cpp`,
  `src/config/ConfigManager.cpp`, `src/renderer/widgets/IWidget.cpp`,
  `src/renderer/widgets/Background.cpp`, `src/core/hyprlock.cpp`,
  `src/core/Seat.cpp`, checked 2026-12-17. The installed version wins
  on disagreement with the wiki; see Disagreements below.
- **wiki**: https://wiki.hypr.land/hypr-ecosystem/user/hyprlock
  (raw markdown from `hyprwm/hyprland-wiki` master, fetched
  2026-12-17).
- **host**: `/etc/pam.d/hyprlock` (ships with the package:
  `auth include login`), `pacman -Ql hyprlock` (ships
  `/usr/share/hypr/hyprlock.conf` sample and `/etc/pam.d/hyprlock`).
- **repo**: `modules/idle/.config/hypr/hyprlock.conf.in`,
  `modules/matugen/templates/hyprlock.conf`,
  `modules/matugen/.config/matugen/config.toml.in`,
  `modules/hypr/.local/bin/lock-screen.sh`,
  `modules/greeter/.local/bin/greeter.sh`,
  `modules/autostart/.local/bin/autostart.sh`,
  `modules/hypr/.config/hypr/hyprland.lua`.

No man page: the Arch `hyprlock` package ships none (`man hyprlock`
has no entry, checked 2026-12-17).

Stamp format: `[version | date | source]`, see `INDEX.md`.

## What hyprlock is

- GPU-accelerated, multi-threaded screen locker for Hyprland; PAM
  authentication. `[wiki; source]`
- The config file is mandatory: with no config found, hyprlock logs
  `Config path error` / `No config file at "..."` and exits 1, so the
  session stays unlocked. `[source main.cpp resolveConfigPath |
  0.9.8-1 | 2026-12-17]` The repo guarantees a config exists (see
  Repo usage) and `greeter.sh` sends a critical notification when
  hyprlock itself fails. `[repo]`
- hyprlock does not restore DPMS/brightness when it exits; the repo
  wraps it in `lock-screen.sh` for that reason. `[repo
  lock-screen.sh comment]`

## Command-line arguments

From `hyprlock --help` and `src/main.cpp` (0.9.8-1):

| Argument | Effect |
|---|---|
| `-h`, `--help` | show help |
| `-V`, `--version` | print version, exit |
| `-v`, `--verbose` | verbose logging |
| `-q`, `--quiet` | disable logging |
| `-c`, `--config FILE` | explicit config path |
| `-g`, `--grace SECONDS` | grace period: any key press before it ends unlocks immediately (`onKey` checks `m_tGraceEnds`; 0 or unset = off; key presses only — no pointer check in 0.9.8) |
| `--immediate-render` | draw widgets without waiting for background resources (same as `general:immediate_render`) |
| `--no-fade-in` | disable the `fadeIn` animation node |
| `--display NAME` | Wayland display to connect to |
| `--immediate` | deprecated; warns and behaves as `--grace 0` |

`[help; source main.cpp | 0.9.8-1 | 2026-12-17]`

Older wiki versions list a `general:grace` config option and
describe grace as "unlock on mouse movement"; 0.9.8 has no such
config value — the grace period is CLI-only and only a key press
ends it (no pointer check in `onKey`).
`[source ConfigManager.cpp (no general:grace), hyprlock.cpp onKey |
0.9.8-1 | 2026-12-17]`

## Config file lookup

Search order, first match wins (error message in
`ConfigManager.cpp` names the same order):
`$XDG_CONFIG_HOME/hypr/hyprlock.conf`, `$HOME/.config/hypr/hyprlock.conf`,
each `$XDG_CONFIG_DIRS` entry's `hypr/hyprlock.conf`,
`/etc/xdg/hypr/hyprlock.conf`. `--config` overrides the search; a
nonexistent explicit path is a fatal `No config file at` error.
`[source ConfigManager.cpp getMainConfigPath/resolveConfigPath |
0.9.8-1 | 2026-12-17]`

A missing config file is fatal (`resolveConfigPath` fails before
parsing; `allowMissingConfig = false`). Parse errors inside an
existing config are logged as `Config has errors ... Proceeding
ignoring faulty entries` and hyprlock keeps running; hyprlock also
registers `source=`, `bezier` and `animation` handlers.
`[source ConfigManager.cpp, main.cpp | 0.9.8-1 | 2026-12-17]`

## general options

Defaults from `src/config/ConfigManager.cpp` at v0.9.8 (installed
version wins over the wiki table where they differ):

| Option | Type | Default | Notes |
|---|---|---|---|
| `compositor_fade` | bool | `false` | fade lock surface + compositor blur together; falls back to client-side fade without `hyprland_surface_manager_v1` |
| `disable_screencopy` | bool | `false` | skip the screencopy for background effects (pairs with Hyprland `misc:session_lock_xray`) |
| `fail_timeout` | int | `2000` | ms until the UI resets after a failed auth attempt |
| `fractional_scaling` | int | `2` | 0 disabled, 1 enabled, 2 auto |
| `hide_cursor` | bool | `false` | repo sets `true` |
| `ignore_empty_input` | bool | `false` | skip validation on Enter with empty buffer; repo sets `true` |
| `immediate_render` | bool | `false` | draw widgets immediately; `background:color` until `path` resource is ready |
| `screencopy_mode` | int | `0` | 0 GPU, 1 CPU (slow) |
| `text_trim` | bool | `true` | trim command output (avoids trailing newlines) |

`[source ConfigManager.cpp | 0.9.8-1 | 2026-12-17]`; repo usage
`[repo hyprlock.conf.in, templates/hyprlock.conf]`.

## auth options

| Option | Type | Default |
|---|---|---|
| `pam:enabled` | bool | `true` |
| `pam:module` | string | `hyprlock` (falls back to `su` when the module is not in `/etc/pam.d`) |
| `fingerprint:enabled` | bool | `false` |
| `fingerprint:ready_message` | string | `(Scan fingerprint to unlock)` |
| `fingerprint:present_message` | string | `Scanning fingerprint` |
| `fingerprint:retry_delay` | int | `250` (ms after an unrecognized finger) |

At least one authentication method must be enabled.
`[source ConfigManager.cpp; wiki | 0.9.8-1 | 2026-12-17]`

The host has `/etc/pam.d/hyprlock` with `auth include login`
(shipped by the hyprlock package). `[host; pacman -Ql hyprlock]`

On Arch, pambase's `pam_faillock.so` locks the user out for 10
minutes after 3 failed unlocks; tune `/etc/security/faillock.conf`
(`unlock_time`, `fail_interval`, `deny`) to change it. The repo does
not touch it. `[wiki; repo grep 2026-12-17: no faillock reference
outside this file]`

## animations

`animations:enabled` (bool, default `true`); `bezier`/`animation`
keywords work as in hyprland.conf (the `STYLE` parameter is unused).
Animation tree (created in `ConfigManager.cpp`): `global -> fade ->
fadeIn/fadeOut` and `global -> inputField -> inputFieldColors/
inputFieldFade/inputFieldWidth/inputFieldDots`.
`[source ConfigManager.cpp createNode | 0.9.8-1 | 2026-12-17]`;
`--no-fade-in` disables the `fadeIn` node. `[source main.cpp]`

## Keyboard, signals, locked binds

- `ESC`, `Ctrl+u`, `Ctrl+Backspace`, and `Ctrl+a` clear the password
  buffer (`handleKeySym`; the wiki lists only the first three — the
  installed code adds `Ctrl+a`). `[source hyprlock.cpp handleKeySym |
  0.9.8-1 | 2026-12-17]`
- `Return`/`KP_Enter` authenticates; with `ignore_empty_input = true`
  an empty buffer skips validation. Backspace/Delete auto-repeat.
  Caps Lock, Num Lock and Ctrl are tracked live (drive
  `capslock_color`/`numlock_color`/`bothlock_color`).
  `[source hyprlock.cpp onKey/handleKeySym]`
- `SIGUSR1` unlocks (`pkill -USR1 hyprlock` from another TTY);
  `SIGUSR2` force-updates labels/images that opted in via
  `update:<ms>:1`/`update:<ms>:true`. `[source hyprlock.cpp
  registerSignalAction; IWidget.cpp formatString]`
- Hyprland binds with the `locked` flag keep working while hyprlock
  is up (e.g. brightness/volume). `[wiki]`

## Widgets

All widgets take `monitor` (empty = all monitors; same strings as
Hyprland monitor references: port name like `eDP-1` or
`desc:<description>`). `[wiki; source]`

Common rules:

- `position`/`size` accept pixels (`10, 10` or `10px, 10px`) or
  percentages of the output size (`10%`, mixed `10%, 5px`); floats
  only matter with `%`. `[wiki layoutxy type]`
- `halign`: left/center/right/none; `valign`: top/center/bottom/none;
  `position` is an offset added to the alignment result.
- `zindex`: larger draws on top; default 0 for widgets, -1 for
  `background`. `[source ConfigManager.cpp]`
- Text supports Pango markup; hyprlock replaces the exact string
  `<br/>` with a newline (wiki master says `<br>`; the 0.9.8 code
  replaces `<br/>` only). `[source IWidget.cpp formatString |
  0.9.8-1 | 2026-12-17]`
- Shadowable widgets (`label`, `image`, `shape`, `input-field`):
  `shadow_passes` (0 = off, default 0), `shadow_size` (3),
  `shadow_color` (black), `shadow_boost` (1.2). Clickable widgets
  (`label`, `image`, `shape`): `onclick` runs a command.
  `[source ConfigManager.cpp macros SHADOWABLE/CLICKABLE | 0.9.8-1 |
  2026-12-17]`
- Image formats: png, jpg, webp (no animation). `[wiki]`

### background

| Option | Type | Default (0.9.8 code) |
|---|---|---|
| `path` | string | empty; `screenshot` = desktop screencopy at launch; empty = fill with `color` |
| `color` | color | `rgba(17, 17, 17, 1.0)` |
| `blur_passes` | int | `0` (0 disables blur) |
| `blur_size` | int | `8` (wiki says 7; installed wins) |
| `noise` | float | `0.0117` |
| `contrast` | float | `0.8917` (wiki: 0.8916) |
| `brightness` | float | `0.8172` |
| `vibrancy` | float | `0.1686` (wiki: 0.1696) |
| `vibrancy_darkness` | float | `0.05` |
| `reload_time` | int | `-1` (seconds between reloads; `0` = reload on `SIGUSR2`; ignored when `path = screenshot`) |
| `reload_cmd` | string | empty (command returning a new path; used when `path` is empty) |
| `crossfade_time` | float | `-1.0` (seconds; negative = no crossfade) |
| `zindex` | int | `-1` |

`[source ConfigManager.cpp, Background.cpp | 0.9.8-1 |
2026-12-17]`

`path = screenshot` needs screencopy support; without it hyprlock
logs `No screencopy support! path=screenshot won't work. Falling
back to background color.` `[source Background.cpp | 0.9.8-1 |
2026-12-17]`

Repo: fallback conf uses `path = screenshot` with `blur_passes = 3`,
`blur_size = 6`, `brightness = 0.72`; the matugen template uses
`path = {{image}}` (current wallpaper) with `brightness = 0.65`.
`[repo hyprlock.conf.in; templates/hyprlock.conf]`

### input-field

Defaults from `src/config/ConfigManager.cpp` at v0.9.8:

| Option | Type | Default | Notes |
|---|---|---|---|
| `size` | layoutxy | `400, 90` | |
| `outline_thickness` | int | `4` | `0` makes color-change events recolor the inner box instead of the outer |
| `inner_color` | color | `rgba(221, 221, 221, 1.0)` (wiki: 200,200,200) | |
| `outer_color` | gradient | `rgba(17, 17, 17, 1.0)` | |
| `dots_size` | float | `0.25` | |
| `dots_center` | bool | `true` | |
| `dots_spacing` | float | `0.2` (wiki: 0.15) | |
| `dots_rounding` | int | `-1` | |
| `dots_text_format` | string | empty | custom input indicator characters |
| `fade_on_empty` | bool | `true` | repo sets `false` |
| `fade_timeout` | int | `2000` (ms) | |
| `font_color` | color | opaque black (`0xFF000000`; wiki: 10,10,10) | |
| `font_family` | string | `Sans` (wiki: Noto Sans) | |
| `placeholder_text` | string | `<i>Input Password</i>` (wiki adds `...`) | supports variable substitution |
| `hide_input` | bool | `false` | swaylock-style indicator instead of dots |
| `hide_input_base_color` | color | `rgba(153, 170, 187)` (alpha EE; hue-rotated in oklab) | |
| `rounding` | int | `-1` (full rounding) | |
| `check_color` | gradient | `rgba(34, 204, 136, 1.0)` | waiting-for-auth accent |
| `check_text` | string | empty | |
| `fail_color` | gradient | `rgba(204, 34, 34, 1.0)` | failed-auth accent |
| `fail_text` | string | `<i>$FAIL</i>` (wiki adds ` ($ATTEMPTS)`) | supports variable substitution |
| `capslock_color` | gradient | empty | |
| `numlock_color` | gradient | empty | |
| `bothlock_color` | gradient | empty | |
| `invert_numlock` | bool | `false` | color when numlock is off |
| `swap_font_color` | bool | `false` | swap font/inner colors on color-change events; narrows gradient accents to their first color |
| `position`/`halign`/`valign`/`zindex` | | `0, 0` / center / center / 0 | |

`[source ConfigManager.cpp | 0.9.8-1 | 2026-12-17]`; repo usage
`[repo hyprlock.conf.in, templates/hyprlock.conf]` (repo overrides
size, rounding, outline, dots, all colors, placeholder/fail text,
`fade_on_empty = false`, position).

### label

| Option | Type | Default |
|---|---|---|
| `text` | string | `Sample Text` |
| `color` | color | `rgba(255, 255, 255, 1.0)` |
| `font_size` | int | `16` |
| `font_family` | string | `Sans` |
| `text_align` | string | empty (left; wiki: center) |
| `rotate` | int | `0` (degrees, counter-clockwise) |
| `position`/`halign`/`valign`/`zindex` | | `0, 0` / center / center / 0 |

`[source ConfigManager.cpp | 0.9.8-1 | 2026-12-17]`

### image and shape

Not used by the repo; full option lists in the wiki (image: `path`,
`size` 150, `rounding` -1, `border_size` 4, `border_color`, `rotate`,
`reload_time`/`reload_cmd`; shape: `size` 100,100, `color`,
`rounding` 0 in 0.9.8 code (wiki: -1), `border_size` 0,
`border_color`, `xray` punches a hole in the background).
`[wiki; source ConfigManager.cpp | 0.9.8-1 | 2026-12-17]`

## Variable substitution and dynamic labels

`formatString` (IWidget.cpp, 0.9.8) substitutes:

| Variable | Meaning |
|---|---|
| `$DESC` | user description (pw_gecos) |
| `$USER` | username |
| `$TIME` | 24-hour `HH:MM`; auto-updates every 1000 ms |
| `$TIME12` | 12-hour `h:MM AM/PM`; auto-updates every 1000 ms |
| `$ATTEMPTS` | failed auth attempts; `$ATTEMPTS[<string>]` shows `<string>` when the count is 0 (pango markup allowed, empty hides) |
| `$LAYOUT` | active XKB layout name (`error` without a keymap); `$LAYOUT[<s0>,<s1>,...]` maps the active layout index to the given strings (empty entry falls back to the real name, `!` hides it, index out of range logs an error); the wiki ties the indices to hyprland.lua settings, e.g. `$LAYOUT[en,ru,de]` `[wiki; source IWidget.cpp replaceAllLayout]` |
| `$FAIL` | last auth fail reason |
| `$PAMPROMPT` / `$PAMFAIL` | PAM last prompt / fail reason |
| `$FPRINTPROMPT` / `$FPRINTFAIL` | fingerprint auth last prompt / fail reason |

`$TIME`/`$TIME12` use the `TZ` env var, then the system timezone,
then UTC. All auth-related variables force-update on events.
`[source IWidget.cpp formatString, getTime | 0.9.8-1 |
2026-12-17]`

Dynamic commands in `text`:

- `text = cmd[update:MS] <command>` runs the command and re-runs it
  every MS milliseconds; `update:MS:1` (or `:true`) also allows a
  forced update via `SIGUSR2` (MS may be 0 then).
  `[source IWidget.cpp formatString; hyprlock.cpp SIGUSR2]`
- Variables are substituted before the command runs.
- Never run a command that does not exit: it hangs the
  `AsyncResourceGatherer`. `[wiki]`

Repo labels use `$TIME`, `$USER`, `$LAYOUT`, and
`cmd[update:60000] date +"%A, %d %B"`.
`[repo hyprlock.conf.in, templates/hyprlock.conf]`

## Repo usage

- Config pipeline: `modules/idle/.config/hypr/hyprlock.conf.in`
  renders (install.sh strips `.in`) to `~/.config/hypr/hyprlock.conf`
  as a pre-matugen fallback (`path = screenshot`, hardcoded palette);
  the first matugen run regenerates the same path from
  `modules/matugen/templates/hyprlock.conf` (`[templates.hyprlock]`
  in `config.toml.in`: input `~/.config/matugen/templates/hyprlock.conf`,
  output `~/.config/hypr/hyprlock.conf`), swapping in `{{image}}`
  wallpaper and `{{colors.*}}` palette values. `[repo; lib/install.sh]`
- `lock-screen.sh` (`modules/hypr/.local/bin/`) is the only caller
  that matters: `lock` guards against a second locker
  (`pgrep -x hyprlock`), runs `hyprlock` (fallback `swaylock`, then
  `loginctl lock-session` only outside hypridle — the Lock signal
  would re-trigger `lock_cmd` and loop), then restores the session
  after the locker exits: `hyprctl dispatch 'hl.dsp.dpms({ action =
  "on" })'` plus `idle-dim.sh restore`. Other actions: `resume`
  (post-suspend: DPMS on, brightness restore, 30 s resume stamp),
  `unlocked`, `screen-off`, `suspend`, `can-dpms-off`, `can-suspend`.
  `[repo lock-screen.sh]`
- Keybind: `mainMod + L` runs `lock-screen.sh` (no action argument =
  `lock`). `[repo hyprland.lua:151]`
- hypridle integration: `general:lock_cmd = lock-screen.sh lock
  --from-idle`, `general:unlock_cmd = lock-screen.sh unlocked` (see
  `hypridle.md`). `[repo hypridle.conf.in]`
- `greeter.sh` (optional module): runs plain `hyprlock` at session
  start behind marker `$XDG_RUNTIME_DIR/dotfiles-greeter.lock`;
  `autostart.sh run_entries` waits while the marker exists, so bars
  and apps stay down until unlock. A hyprlock failure notifies
  critical: the session is accessible without a password.
  `[repo greeter.sh; autostart.sh]`

## Disagreements and gotchas

- **wiki vs 0.9.8 code defaults** (installed wins): `blur_size` 8
  (wiki 7), `contrast` 0.8917 (0.8916), `vibrancy` 0.1686 (0.1696),
  `dots_spacing` 0.2 (0.15), `font_family` Sans (Noto Sans),
  `inner_color` 221,221,221 (200,200,200), `font_color` opaque black
  (10,10,10), `placeholder_text` without `...`, `fail_text` without
  `($ATTEMPTS)`, `shape rounding` 0 (-1), `label text_align` empty
  (center), `check_color` green 34,204,136 (wiki prints the same
  digits in reversed order). `[source ConfigManager.cpp | 0.9.8-1 |
  2026-12-17]`
- **`<br/>` vs `<br>`**: only the exact `<br/>` is replaced with a
  newline in 0.9.8. `[source IWidget.cpp | 0.9.8-1 | 2026-12-17]`
- **`Ctrl+a`** also clears the buffer, though the wiki omits it.
  `[source hyprlock.cpp | 0.9.8-1 | 2026-12-17]`
- **No config = no lock**: hyprlock exits 1; anything depending on
  it (greeter, hypridle `lock_cmd`) must handle the failure — the
  repo notifies instead of failing silently. `[source main.cpp; repo
  greeter.sh]`
- **hyprlock leaves DPMS off after unlock** when a screen-off
  listener fired earlier; that is why every lock goes through
  `lock-screen.sh`, never bare `hyprlock` (except the greeter, which
  has no DPMS stage). `[repo lock-screen.sh comment]`
- **Arch faillock**: 3 failed unlocks lock the account for 10 minutes
  via pambase; not repo-managed. `[wiki]`

## Headless rendering (gamescope)

- hyprlock's window is layer-shell, and headless gamescope 3.17 presents
  no frames in a session without an xdg-toplevel window, so hyprlock's
  pixels cannot be captured there; the frame-presentation gap, its stamps
  and the upgrade re-check live in `gamescope.md`. Fallback: config and
  widget-property review plus `scripts/ui-shot.sh`'s capture-timeout FAIL
  line in the report. `[gamescope.md | 3.17.1 | 2026-12-19]`
