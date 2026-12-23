# swayosd reference

Verified 2026-12-17 against the installed **swayosd 0.3.2-2**
(`pacman -Q swayosd`; `swayosd-server --version` and
`swayosd-client --version` both print `swayosd 0.3.2`).

Sources, by trust order when they disagree:

- **help**: `swayosd-client --help` and `swayosd-server --help`
  output, run 2026-12-17 in the sandbox.
- **source**: upstream tag `v0.3.2` (matches the installed package;
  Arch 0.3.2-2 builds from the same tag), files `src/client/main.rs`,
  `src/server/main.rs`, `src/server/application.rs`,
  `src/server/utils.rs`, `src/config/user.rs`, `src/config.rs`,
  `src/argtypes.rs`, fetched 2026-12-17 from
  `raw.githubusercontent.com/ErikReider/SwayOSD/v0.3.2/`.
- **readme**: https://github.com/ErikReider/SwayOSD README
  (`pacman -Si swayosd` URL), fetched 2026-12-17.
- **host**: package files (`pacman -Ql swayosd`):
  `/etc/xdg/swayosd/config.toml`, `/etc/xdg/swayosd/backend.toml`,
  `/etc/xdg/swayosd/style.css`,
  `/usr/share/dbus-1/system-services/org.erikreider.swayosd.service`,
  `/usr/share/dbus-1/system.d/org.erikreider.swayosd.conf`,
  `/usr/share/polkit-1/actions/org.erikreider.swayosd.policy`,
  `/usr/lib/systemd/system/swayosd-libinput-backend.service`,
  `/usr/lib/udev/rules.d/99-swayosd.rules`.
- **repo**: `modules/osd/module.conf`,
  `modules/osd/.config/hypr/osd.lua`,
  `modules/osd/.config/swayosd/style.css`,
  `modules/osd/.config/systemd/user/swayosd-server.service`,
  `modules/control-center/.local/bin/dotfiles-control-center`
  (`osd_toggle`), `modules/matugen/.config/matugen/config.toml.in`.

No man page: the Arch `swayosd` package ships none (`man
swayosd-server` / `man swayosd-client` have no entry, checked
2026-12-17). No wiki either: the GitHub wiki is absent (raw wiki
URL returns 404, checked 2026-12-17); the README is the only
upstream prose doc.

Stamp format: `[version | date | source]`, see `INDEX.md`.

## What swayosd is

- A GTK on-screen display (OSD) for Wayland: volume, microphone,
  brightness, caps/num/scroll lock and media-player indicators.
  Three binaries with distinct roles: `[source tree; readme]`
  - `swayosd-server` — the OSD daemon: a GTK4 app drawing a
    layer-shell window; owns the session-bus D-Bus service and waits
    for client actions.
  - `swayosd-client` — CLI that parses flags and sends each parsed
    action (volume, brightness, locks, playerctl, custom) to the
    running server over D-Bus. Performs no change itself.
  - `swayosd-libinput-backend` — *optional* root system service that
    watches input devices through libinput and raises lock-key OSDs
    without keybinds. The repo does not use it (no reference
    anywhere in `modules/`, `lib/`, `install.sh`, `tests/`; grep
    2026-12-17). `[repo grep]`
- `swayosd-server` must be running for any `swayosd-client` call to
  work; the client exits 1 with `Dbus error: ...` or `Could not
  connect to SwayOSD Server with error: ...` when it is absent.
  `[source client/main.rs | 0.3.2-2 | 2026-12-17]`

## swayosd-client flags

Full option list from `--help` (0.3.2); all verified against the
0.3.2 source. `[help; source args/client | 0.3.2-2 | 2026-12-17]`

| Option | Values | Meaning |
|---|---|---|
| `--output-volume <v>` | `raise\|lower\|mute-toggle\|mute\|unmute\|(±)number` | show OSD + change default sink (speaker) volume |
| `--input-volume <v>` | same | same for the default source (microphone) |
| `--max-volume <n>` | `(+)number`, parsed as `u8` | cap for volume raise; invalid value prints `... is not a number between 0 and 255!` and is skipped |
| `--device <name>` | PulseAudio sink/source or brightnessctl device name | target device for this action only; omitted = default audio device / first brightness device |
| `--brightness <v>` | `raise\|lower\|(±)number` | show OSD + change brightness; bare `N` (no sign) = absolute set, `+N`/`-N` = step |
| `--min-brightness <n>` | `0-100` (`u8`) | floor for brightness lower; out of range prints `... is not a number between 0 and 100!` |
| `--caps-lock`, `--caps-lock-led <led>` | LED class name under `/sys/class/leds` | show lock-key status (does not toggle it); `-led` reads that LED, otherwise all LEDs are scanned for a `capslock`/`numlock`/`scrolllock` entry |
| `--num-lock`, `--num-lock-led <led>` | | same for Num Lock |
| `--scroll-lock`, `--scroll-lock-led <led>` | | same for Scroll Lock |
| `--playerctl <cmd>` | `play-pause\|play\|pause\|stop\|next\|prev\|shuffle` | run playerctl and show the player OSD |
| `--player <p>` | `auto\|(playerctl -l)\|all\|shift\|unshift` | which player; `shift`/`unshift` call `playerctld [un]shift` |
| `--monitor <name>` | e.g. `HDMI-A-1` | show the OSD on one monitor only; default = all monitors |
| `--custom-message <text>` | | display arbitrary text |
| `--custom-icon <name>` | Freedesktop icon name | icon for custom-message/custom-progress |
| `--custom-progress <f>` | `0.0`-`1.0` (`f64`) | progress bar; out of range prints `... is not a number between 0.0 and 1.0!` |
| `--custom-segmented-progress <v:n>` | e.g. `2:4` | segmented progress |
| `--custom-progress-text <text>` | | text next to progress |
| `-d, --duration <ms>` | `200-60000` | OSD display time for this call; overrides the server default |
| `--config <path>` | | custom config file |
| `-h, --help`, `-V, --version` | | |

Semantics from the source:

- Volume step for `raise`/`lower` without a number is **5%**
  (`VOLUME_CHANGE_DELTA: f64 = 5.0` in `server/utils.rs`); an
  explicit `(±)number` is that percent step. Raise clamps at
  `--max-volume`/config `max_volume` (code default 100; the packaged
  config's commented suggestion is 150). `[source utils.rs,
  application.rs, config.toml | 0.3.2-2 | 2026-12-17]`
- Brightness step default is **5** (`BRIGHTNESS_CHANGE_DELTA: u8 =
  5`); brightness goes through brightnessctl (`blight` fallback in
  `server/actions/brightness_backend/`). `[source utils.rs | 0.3.2-2
  | 2026-12-17]`
- Lock-key state is read from `/sys/class/leds/*/brightness == "1"`,
  never toggled. `[source utils.rs get_key_lock_state | 0.3.2-2 |
  2026-12-17]`
- Multiple action flags compose: each pushes one action, all are sent
  with the shared flags. `[source client/main.rs | 0.3.2-2 |
  2026-12-17]`

## swayosd-server flags

`--config <path>`, `-s, --style <css>` (custom stylesheet),
`--top-margin <0.0-1.0>` (OSD height from the top edge; `0.5` =
screen center; default `0.85`), `-d, --duration <200-60000>`,
`-h`, `-V`. `[help | 0.3.2-2 | 2026-12-17]`

## D-Bus interface

Client → server is a **session-bus** D-Bus call. `[source
config.rs, client/main.rs, server/main.rs | 0.3.2-2 | 2026-12-17]`

- Service name: `org.erikreider.swayosd-server` (owned by
  `swayosd-server`, `DBUS_SERVER_NAME`).
- Object path: `/org/erikreider/swayosd` (`DBUS_PATH`).
- Interface: `org.erikreider.swayosd`, single method:
  `handle_action(arg_type: s, data: s, flags: a(ss)) -> b`.
- `arg_type` wire strings (`src/argtypes.rs`, SCREAMING-KEBAB):
  `CAPSLOCK`, `NUM-LOCK`, `SCROLL-LOCK`, `SINK-VOLUME-RAISE`,
  `SINK-VOLUME-LOWER`, `SINK-VOLUME-MUTE-TOGGLE`, `SINK-VOLUME-MUTE`,
  `SINK-VOLUME-UNMUTE`, `SOURCE-VOLUME-*` (same five),
  `BRIGHTNESS-RAISE`, `BRIGHTNESS-LOWER`, `BRIGHTNESS-SET`,
  `PLAYERCTL`, `CUSTOM-MESSAGE`, `CUSTOM-PROGRESS`,
  `CUSTOM-SEGMENTED-PROGRESS`, `KBD-BACKLIGHT`. Unknown name →
  server logs `Unknown action in Dbus handle_action` and returns
  `false`.
- `flags` pairs (`src/argflags.rs`): `DeviceName`, `MaxVolume`,
  `CustomIcon`, `Player`, `MonitorName`, `CustomProgressText`,
  `MinBrightness`, `Duration`.
- Returns `true` when the action was queued on the server's channel.

Do not confuse with the **system-bus** name `org.erikreider.swayosd`
(`DBUS_BACKEND_NAME`), which belongs to `swayosd-libinput-backend`
(see below). `[source config.rs | 0.3.2-2 | 2026-12-17]`

## swayosd-libinput-backend (optional, system service)

- `/usr/lib/systemd/system/swayosd-libinput-backend.service`:
  `Type=dbus`, `BusName=org.erikreider.swayosd`,
  `ExecStart=/usr/bin/swayosd-libinput-backend`, `Restart=on-failure`,
  `PartOf`/`After=graphical.target`, `WantedBy=graphical.target`.
  Enable: `sudo systemctl enable --now
  swayosd-libinput-backend.service` (readme) or `pkexec
  swayosd-libinput-backend`. `[host; readme | 0.3.2-2 | 2026-12-17]`
- D-Bus activation: `/usr/share/dbus-1/system-services/org.erikreider.swayosd.service`
  (`Name=org.erikreider.swayosd`, `Exec=/bin/false`,
  `User=root`, `SystemdService=swayosd-libinput-backend.service`);
  bus policy allows only root to own the name, anyone may call the
  interface. `[host | 0.3.2-2 | 2026-12-17]`
- polkit action `org.erikreider.swayosd-libinput-backend`:
  `auth_admin` (any/inactive), `auth_admin_keep` (active) — the
  backend needs root to read input devices through libinput.
  `[host | 0.3.2-2 | 2026-12-17]`
- `backend.toml` (`/etc/xdg/swayosd/backend.toml`): `[input]
  ignore_caps_lock_key` (default false) — ignore the Caps Lock key
  entirely (e.g. when it is rebound to Escape). `[host | 0.3.2-2 |
  2026-12-17]`

## config.toml

Search order (`src/config/user.rs find_user_config`):
`$XDG_CONFIG_HOME/swayosd/config.toml` (default
`~/.config/swayosd/`) first, then each `system_config_dirs()` entry —
on Arch that is `/etc/xdg/swayosd/config.toml`, shipped by the
package. `--config <path>` overrides both. `[source config/user.rs |
0.3.2-2 | 2026-12-17]`

`[server]` keys (`ServerConfig`, serde `deny_unknown_fields` — an
unknown key is a parse error and the server `expect`s the config
load). Code defaults come from `SwayOSDApplication::new`
(`ActionField::new(...)` in `src/server/application.rs`); the
packaged `/etc/xdg/swayosd/config.toml` ships most keys commented
out — its comments are suggestions, not always the code default
(`max_volume`: comment says 150, code default is **100**;
`show_percentage`: comment says true, code default is **false**).
`[source config/user.rs, application.rs; host config.toml | 0.3.2-2 |
2026-12-17]`

| Key | Type | Code default | Packaged file | Meaning |
|---|---|---|---|---|
| `style` | path | none | commented | custom `style.css` path (same as `-s`) |
| `top_margin` | f32 | `0.85` | commented | OSD height from top edge |
| `max_volume` | u8 | `100` | `# max_volume = 150` | max volume % |
| `min_brightness` | u32 | `5` | `5` (set) | min brightness % |
| `show_percentage` | bool | `false` | `# show_percentage = true` | show percentage right of the OSD |
| `playerctl_format` | string | none | commented | media OSD format; placeholders: `artist`, `albumArtist`, `title`, `album`, `trackNumber`, `discNumber`, `autoRating` |
| `keyboard_backlight` | bool | `true` (`unwrap_or(true)`) | `true` (set) | show OSD when the *hardware* changes keyboard brightness (firmware hotkey); client-side keys are not covered |
| `duration` | u64 | `1000` | commented (says 1000) | server-wide OSD duration ms (200-60000); client `-d` overrides per call |

`[client]` section exists but is empty in 0.3.2 (`ClientConfig {}`).
The repo stows no `config.toml` (only `style.css`), so the packaged
defaults apply. `[source config/user.rs; repo modules/osd | 0.3.2-2 |
2026-12-17]`

## style.css (GTK CSS)

- Load order in `swayosd-server` (`src/server/main.rs`): system CSS
  first (`get_system_css_path()`, each `system_config_dirs()` entry +
  `swayosd/style.css` → `/etc/xdg/swayosd/style.css` on Arch) at
  `STYLE_PROVIDER_PRIORITY_APPLICATION`, then the user CSS
  (`--style` path if it exists, else `~/.config/swayosd/style.css`)
  at `STYLE_PROVIDER_PRIORITY_USER` — **user CSS wins**. Missing
  user file is fine; a parse error prints `Failed loading user
  defined style.css: ...`. `[source server/main.rs, server/utils.rs |
  0.3.2-2 | 2026-12-17]`
- Gotcha: the system-CSS fallback path in v0.3.2 `utils.rs` is
  `/usr/local/etc/xdg/swaync/style.css` — `swaync` is a different
  project (notification daemon) and `/usr/local/etc` is not an XDG
  config dir; dead code on Arch (the `/etc/xdg` path above is found
  first). `[source server/utils.rs | 0.3.2-2 | 2026-12-17]`
- CSS nodes (from the packaged `style.css` and the repo's):
  `window#osd` (the OSD window), `#container` (margin box), `image`,
  `label`, `progressbar` + `segmentedprogress`, `trough` + `segment`
  (`segment.active` = filled segment), `:disabled` state. Plain GTK
  CSS; the upstream reference is `data/style/style.scss` (scss, not
  loaded directly — readme points at it). `[host style.css; source
  tree; readme]`
- The repo's `style.css` (`modules/osd/.config/swayosd/style.css`,
  stowed to `~/.config/swayosd/style.css`) `@import`s
  `../waybar/colors.css` → `~/.config/waybar/colors.css`, the
  matugen-generated palette (`config.toml.in` output_path
  `~/.config/waybar/colors.css`), and styles `@primary`,
  `@surface_container`, `@surface_container_high`, `@on_surface`.
  `[repo style.css; matugen config.toml.in:88]`

## Brightness permissions

Some devices deny writes to `/sys/class/backlight/*/brightness`; the
packaged udev rule `/usr/lib/udev/rules.d/99-swayosd.rules` plus
`sudo usermod -a -G video $USER` fixes it (readme). The repo's
brightness OSD goes through `brightness-adjust.sh --osd` (its own
helper), not `swayosd-client --brightness` — see Repo usage.
`[readme; repo osd.lua]`

## Repo usage

- Module `osd` (`modules/osd/module.conf`): `PACKAGES=(swayosd
  brightnessctl)`, `SERVICES=(swayosd-server.service)`,
  `OPTIONAL=1` (control-center can switch it off).
- `swayosd-server.service` is a **repo-written user unit**
  (`modules/osd/.config/systemd/user/swayosd-server.service`, stowed
  to `~/.config/systemd/user/`): `ExecStart=/usr/bin/swayosd-server`,
  `Restart=on-failure`, `RestartSec=3`, `After=`/`PartOf=`/
  `WantedBy=graphical-session.target`, `StartLimitIntervalSec=0`
  (never rate-limit the OSD). The swayosd package ships **no** user
  unit for the server (only the libinput-backend system unit), so
  this file is the only service definition. `[repo; pacman -Ql
  swayosd]`
- Binds (`modules/osd/.config/hypr/osd.lua`, dofile'd by hyprland):
  `XF86AudioRaiseVolume`/`LowerVolume` → `swayosd-client
  --output-volume raise|lower` (repeating), `XF86AudioMute` →
  `--output-volume mute-toggle`, `XF86AudioMicMute` → `--input-volume
  mute-toggle`, brightness keys → `brightness-adjust.sh up|down
  --osd` (helper in `modules/hypr/.local/bin/`, calls
  `swayosd-client --custom-message --custom-icon --custom-progress`,
  the percent converted to a 0.0-1.0 fraction with awk; fixed
  2026-12-18, task 161 — see Disagreements).
  The whole file returns early when
  `~/.local/state/dotfiles/osd.conf` contains `ENABLED=0`
  (control-center toggle keeps the file linked). `[repo osd.lua;
  brightness-adjust.sh:45-48]`
- Control center: `osd_toggle` flips both halves — the `ENABLED=0`
  state file (`feature_flip osd`) and `swayosd-server.service`
  (`service_set`, i.e. `systemctl --user enable/disable --now`), then
  `hyprctl reload` for the binds. Row shown only when
  `unit_exists swayosd-server.service`. `[repo
  dotfiles-control-center:1030-1045,1101]`
- Style pipeline: matugen renders `~/.config/waybar/colors.css` from
  the wallpaper; the stowed swayosd `style.css` imports it, so the
  OSD follows the theme without a swayosd-specific template.
  `[repo style.css; matugen config.toml.in]`

## Disagreements and gotchas

- **Repo bug (2026-12-17, fixed 2026-12-18)**: `brightness-adjust.sh
  --osd` used to pass `--progress`, which swayosd-client 0.3.2 rejects
  (clap exit 2, "unexpected argument '--progress' found"; verified by
  running it); the failure was swallowed, so the brightness OSD never
  displayed. Fixed in task 161: the helper now converts the percent to
  a 0.0-1.0 fraction (awk, `%.2f`) and passes `--custom-progress`;
  `tests/brightness.sh` asserts the invocation.
  `[help; run 2026-12-17; repo brightness-adjust.sh:45-51]`
- **README examples are Sway-shaped** (`bindsym ...`); the repo binds
  through Hyprland Lua (`hl.bind` + `hl.dsp.exec_cmd`). Flag names
  and D-Bus behavior are identical. `[readme; repo osd.lua]`
- **No user unit in the package**: do not look for
  `swayosd-server.service` under `/usr/lib/systemd/user` — it does
  not exist; the repo stows its own. `[pacman -Ql swayosd | 0.3.2-2 |
  2026-12-17]`
- **Client is fire-and-forget**: `handle_action` return value is
  ignored by the client (`let _ = proxy.handle_action(...)`); a
  rejected action (unknown type, dead channel) is silent beyond
  server-side stderr. `[source client/main.rs | 0.3.2-2 | 2026-12-17]`
- **Config parse is fatal**: `read_user_config(...).expect(...)` —
  a malformed `config.toml` (or an unknown key, `deny_unknown_fields`)
  aborts both binaries at startup. `[source config/user.rs,
  client/main.rs, server/main.rs | 0.3.2-2 | 2026-12-17]`
- **`--monitor` default is all monitors** (readme); for focused-monitor
  OSD the readme shows `hyprctl monitors -j | jq -r '.[] | select(
  .focused == true).name'` — the repo does not use `--monitor`.
  `[readme; repo grep]`
