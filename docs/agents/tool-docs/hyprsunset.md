# hyprsunset reference

Verified 2026-12-17 against the installed **hyprsunset 0.4.0-3**
(`pacman -Q hyprsunset`; `hyprsunset --version` prints
`hyprsunset v0.4.0`).

Sources, by trust order when they disagree:

- **help**: `hyprsunset --help` output, run 2026-12-17.
- **source**: upstream tag `v0.4.0` (matches the installed package;
  Arch 0.4.0-3 builds from the same tag), files `src/main.cpp`,
  `src/ConfigManager.cpp`, `src/IPCSocket.cpp`, checked 2026-12-17.
  The installed version wins on disagreement with the wiki; see
  Disagreements below.
- **wiki**: https://wiki.hypr.land/hypr-ecosystem/user/hyprsunset
  (raw markdown from `hyprwm/hyprland-wiki` master, fetched
  2026-12-17).
- **hyprctl**: `man hyprctl` (built-in `hyprsunset` subcommand:
  "Issue a hyprsunset request"), `strings /usr/bin/hyprctl`
  (`.hyprsunset.sock`), checked 2026-12-17.
- **host**: `/usr/lib/systemd/user/hyprsunset.service` (ships with
  the package).
- **repo**: `modules/nightlight/.local/bin/nightlight.sh`,
  `modules/nightlight/.config/hypr/nightlight.lua`,
  `modules/hypr/.config/hypr/hyprland.lua`,
  `modules/control-center/.local/bin/dotfiles-control-center`,
  `modules/nightlight/module.conf`.

No man page for hyprsunset itself (only hyprctl/Hyprland/hyprpicker
have man pages; checked 2026-12-17).

Stamp format: `[version | date | source]`, see `INDEX.md`.

## What hyprsunset is

- Blue-light filter for Hyprland: applies a color temperature matrix
  through the compositor (`hyprland-ctm-control-v1`; requires
  Hyprland >= 0.45). Not captured by recordings/screenshots, unlike
  screen shaders. `[upstream README; wiki]`
- Also provides a gamma filter to adjust perceived brightness,
  including below the monitor's hardware minimum. `[wiki]`
- Getters exist but are easy to miss: the no-argument IPC forms
  reply with the current values (see IPC below), though the repo
  helper's comment claims "hyprsunset exposes setters but no query"
  and keeps its own state file anyway. `[source IPCSocket.cpp |
  0.4.0-3 | 2026-12-17]`; `[repo nightlight.sh comment]`

## Command-line arguments

From `hyprsunset --help` and `src/main.cpp` (0.4.0-3):

| Argument | Effect |
|---|---|
| `-t`, `--temperature` | set temperature in K (default 6000) |
| `-g`, `--gamma` | set display gamma in percent (default 100%; parsed as `value / 100`) |
| `--gamma_max` | maximum display gamma (default 100%, absolute maximum 200%) |
| `-i`, `--identity` | identity matrix (no color change) |
| `-c`, `--config` | explicit config path — **in the code but not in `--help`** |
| `--verbose` | more logging |
| `-v`, `--version` | print version |
| `-h`, `--help` | print help |

CLI overrides apply on top of the active config profile and are
overridden again when the next profile activates.
`[help; source main.cpp | 0.4.0-3 | 2026-12-17]`; override
semantics `[wiki]`.

## Config file: profiles

`~/.config/hypr/hyprsunset.conf` (search order via
`Hyprutils::Path::findConfig`: XDG_CONFIG_HOME, HOME,
XDG_CONFIG_DIRS, /etc/xdg). The file is **optional** — hyprsunset
runs without it (`allowMissingConfig = true`).
`[source ConfigManager.cpp, main.cpp | 0.4.0-3 | 2026-12-17]`

Top-level option:

| Option | Type | Default | Notes |
|---|---|---|---|
| `max-gamma` | int | `100` | cap for gamma in percent; absolute max 200; mostly useful for IPC control |

Profile blocks (any number; each activates at its `time` and resets
options set by other profiles; the current profile is applied at
startup):

| Option | Type | Default |
|---|---|---|
| `time` | string | `00:00` (`<hours>:<minutes>`) |
| `temperature` | int | `6000` (lower = warmer) |
| `gamma` | float | `1.0` (perceived brightness; can go below the screen minimum) |
| `identity` | bool | `false` (temperature ignored; only gamma acts) |

`[source ConfigManager.cpp | 0.4.0-3 | 2026-12-17]`; profile
activation semantics `[wiki]`.

**No `on-switch` option in 0.4.0** — the wiki master documents it,
but v0.4.0's ConfigManager does not register it (newer upstream
feature). `[source ConfigManager.cpp (no on-switch) | 0.4.0-3 |
2026-12-17]`

## IPC via hyprctl

`hyprctl hyprsunset <command>` reaches the daemon over its socket
`$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.hyprsunset.sock`
(without `XDG_RUNTIME_DIR` the base is `/run/user/<uid>/hypr/`;
without an instance signature the socket sits directly in that base
directory). hyprctl has a built-in `hyprsunset` subcommand for this.
`[source IPCSocket.cpp | 0.4.0-3 | 2026-12-17]`; `[man hyprctl;
strings /usr/bin/hyprctl]`

Commands (all verified in `src/IPCSocket.cpp` at v0.4.0; every
request gets a reply written to the socket):

| Command | Effect |
|---|---|
| `temperature` (no arg) | getter: replies with the current Kelvin value |
| `temperature <int>` / `temperature +N` / `temperature -N` | set or adjust color temperature; valid range **1000–20000** (absolute values rejected outside it, relative values clamped); setting clears `identity` |
| `gamma` (no arg) | getter: replies with the current gamma in percent |
| `gamma <int>` / `gamma +N` / `gamma -N` | set or adjust gamma in percent; rejected/clamped against `max-gamma` (error reply `Invalid gamma value (should be in range 0-<max>%)`) |
| `identity` | sets the identity matrix (no color change) |
| `identity get` | getter: replies `true`/`false` |
| `identity true` / `identity false` | force the identity matrix on/off |
| `reset` | reload the whole current profile; `reset temperature` / `reset gamma` / `reset identity` restore one value from it; `No profile is currently loaded` when no profile exists |
| `profile` | print the current profile: `Time: HH:MM`, `Temperature:`, `Gamma:`, `Identity:` |

`[source IPCSocket.cpp | 0.4.0-3 | 2026-12-17]`

Note the IPC temperature range (1000–20000) is wider than the repo
helper's cap (1000–10000, see below) — the cap is the helper's own
choice, not a hyprsunset limit. `[source IPCSocket.cpp; repo
nightlight.sh TEMP_MIN/TEMP_MAX]`

## systemd unit

The package ships `/usr/lib/systemd/user/hyprsunset.service`:
`Type=simple`, `ExecStart=/usr/bin/hyprsunset`,
`Slice=session.slice`, `Restart=on-failure`,
`PartOf`/`Requires`/`After=graphical-session.target`,
`WantedBy=graphical-session.target`,
`ConditionEnvironment=WAYLAND_DISPLAY`. The repo does **not** enable
it: `nightlight.sh` starts the daemon on demand instead (module
`SERVICES=()`). `[host; pacman -Ql hyprsunset; repo
modules/nightlight/module.conf]`

## Repo usage

`nightlight.sh` (`modules/nightlight/.local/bin/`) owns the daemon
and all state; hyprctl is the only control channel.

- State file `~/.local/state/dotfiles/nightlight.conf` (0600):
  `enabled` (0/1), `temperature` (default 4000, overridable via
  `NIGHT_TEMP`), `schedule` (`off`/`times`/`sun`), `on_time`/
  `off_time` (HH:MM, defaults 18:00/07:00), `latitude`/`longitude`
  (defaults 50.45/30.52), `last_schedule` (on/off — schedule acts
  only on boundary crossings, so a manual toggle survives until the
  next boundary). `[repo nightlight.sh]`
- Actions: `on`, `off`, `toggle`, `status`, `temp N` (1000–10000),
  `restore`, `schedule off|times|sun`, `on-time HH:MM`,
  `off-time HH:MM`, `location LAT,LON`, `get KEY` (enabled /
  schedule / on-time / off-time / location / temperature), `tick`,
  `watch`. `[repo nightlight.sh --help]`
- `on`/`apply`: start the daemon if needed — `setsid hyprsunset`
  (nohup fallback), log `~/.local/state/dotfiles/hyprsunset.log`,
  wait up to ~1.5 s for the process — then
  `hyprctl hyprsunset temperature <N>`, retried up to 20 x 0.1 s
  (the socket appears a moment after the process; a too-early command
  made the Control Center report a broken night light). `off` sends
  `hyprctl hyprsunset identity` and leaves the daemon running.
  `[repo nightlight.sh ensure_daemon/apply/disable]`
- `restore` (run at Hyprland start) re-applies or clears the filter
  from the saved state. `[repo nightlight.sh; nightlight.lua]`
- Schedule watcher: `nightlight.sh watch` loops every
  `NIGHTLIGHT_WATCH_INTERVAL` seconds (default 60) and ticks the
  schedule; single instance enforced via a PID file plus a
  `/proc/<pid>/cmdline` check; failed ticks are appended to
  `nightlight.log` (truncated past 64 KiB) without stopping the
  loop. `times` mode wraps across midnight (equal on/off times =
  always off); `sun` mode computes sunrise/sunset locally with the
  NOAA approximation in awk (polar day -> no night window -> off).
  `[repo nightlight.sh watch_loop/schedule_desired/sun_times]`
- `nightlight.lua` (dofile'd from `hyprland.lua` line 60) runs
  `nightlight.sh restore` + `nightlight.sh watch` at startup. It
  deliberately does not start the daemon itself: doing so raced the
  restore and could leave two daemons fighting over the same IPC
  socket. `[repo nightlight.lua comment; hyprland.lua:60]`
- Control Center: the night light page uses `nightlight.sh get
  enabled`, `toggle`, `get temperature`, `temp N`, `get schedule`,
  `get on-time`/`off-time`. `[repo
  dotfiles-control-center nightlight_*]`
- Package: `hyprsunset` is listed in `packages/catalog.tsv`
  (category Hyprland, role `pkg`, `default=no`); the module is
  `OPTIONAL=1`. `[repo catalog.tsv; module.conf]`

## Disagreements and gotchas

- **`on-switch`**: wiki master documents a per-profile `on-switch`
  command (e.g. switching GTK light/dark mode); hyprsunset 0.4.0 has
  no such option. Installed version wins. `[source ConfigManager.cpp
  | 0.4.0-3 | 2026-12-17]`
- **`-c/--config` is undocumented in `--help`** but accepted by the
  code. `[source main.cpp vs help | 0.4.0-3 | 2026-12-17]`
- **Temperature ranges differ by channel**: IPC accepts 1000–20000;
  the repo helper caps 1000–10000. Don't read the helper's cap as a
  hyprsunset limit. `[source IPCSocket.cpp; repo nightlight.sh]`
- **Gamma degrades color accuracy**; prefer hardware/monitor software
  control when available. `[wiki warning]`
- **Getters exist but the repo ignores them**: the no-arg IPC forms
  (`temperature`, `gamma`, `identity get`) reply with current values
  (the daemon writes a reply for every request), yet `nightlight.sh`
  claims there is no query and keeps `nightlight.conf` as the source
  of truth. The state file also tracks intent the daemon cannot
  report (schedule, enabled flag), so it stays useful; but
  `hyprctl hyprsunset temperature` is a valid sanity check for the
  live value. `[source IPCSocket.cpp | 0.4.0-3 | 2026-12-17]`;
  `[repo nightlight.sh comment]`
- **Two daemons race on one socket**: the IPC socket path is fixed
  per Hyprland instance signature; a second hyprsunset rebinds/unlinks
  it. The repo prevents double starts via `pgrep -x hyprsunset` in
  `ensure_daemon` and by not starting the daemon from Lua.
  `[source IPCSocket.cpp unlink/bind; repo nightlight.lua comment]`
