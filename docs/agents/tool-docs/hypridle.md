# hypridle reference

Verified 2026-12-17 against the installed **hypridle 0.1.8-2**
(`pacman -Q hypridle`; `hypridle --version` prints `hypridle v0.1.8`).

Sources, by trust order when they disagree:

- **help**: `hypridle --help` output, run 2026-12-17.
- **source**: upstream tag `v0.1.8` (matches the installed package;
  Arch 0.1.8-2 builds from the same tag), files `src/main.cpp`,
  `src/config/ConfigManager.cpp`, `src/core/Hypridle.cpp`, checked
  2026-12-17.
- **wiki**: https://wiki.hypr.land/hypr-ecosystem/user/hypridle
  (raw markdown from `hyprwm/hyprland-wiki` master, fetched
  2026-12-17).
- **host**: `/usr/lib/systemd/user/hypridle.service` (ships with the
  package), `/usr/share/hypr/hypridle.conf` (sample, not in the
  search path).
- **repo**: `modules/idle/.config/hypr/hypridle.conf.in`,
  `modules/idle/.local/bin/idle-tune.sh`,
  `modules/idle/.local/bin/idle-dim.sh`,
  `modules/hypr/.local/bin/lock-screen.sh`,
  `modules/autostart/.local/bin/autostart.sh`,
  `modules/hypr/.config/hypr/hyprland.lua`, `tests/idle.sh`.

No man page: the Arch `hypridle` package ships none (`man hypridle`
has no entry, checked 2026-12-17).

Stamp format: `[version | date | source]`, see `INDEX.md`.

## What hypridle is

- Hyprland's idle daemon: watches idleness through the
  `ext-idle-notify-v1` Wayland protocol and reacts to logind D-Bus
  events (lock / unlock / prepare-for-sleep) and idle inhibitors
  (D-Bus, `systemd-inhibit --what=idle`, Wayland protocol).
  `[source Hypridle.cpp addMatch, ext_idle_notifier_v1 bind; README]`
- The config file is required: with none found, hypridle logs the
  searched paths (`$XDG_CONFIG_HOME/hypr/`, `~/.config/hypr/`,
  `[XDG_CONFIG_DIRS]/hypr/`, `/etc/xdg/hypr/`) and exits 1.
  `[source main.cpp | 0.1.8-2 | 2026-12-17]`
- Config parse errors are not fatal: they are logged as `Config has
  errors ... Proceeding ignoring faulty entries`. A config with no
  listener logs `No rules configured` but hypridle still runs.
  `[source ConfigManager.cpp postParse/init | 0.1.8-2 | 2026-12-17]`
- hypridle registers no signal handlers in 0.1.8 (no `sigaction`
  anywhere in the source): there is no config-reload signal; changes
  apply only on process restart. `[source v0.1.8 all src files |
  0.1.8-2 | 2026-12-17]`

## Command-line arguments

`-v/--verbose`, `-q/--quiet`, `-V/--version`, `-c/--config <path>`,
`-h/--help`. No other flags. `[help; source main.cpp | 0.1.8-2 |
2026-12-17]`

## general options

Defaults from `src/config/ConfigManager.cpp` at v0.1.8:

| Option | Type | Default | Meaning |
|---|---|---|---|
| `lock_cmd` | string | empty | run on a D-Bus lock event (e.g. `loginctl lock-session` emitting the session `Lock` signal) |
| `unlock_cmd` | string | empty | run on a D-Bus unlock event |
| `on_lock_cmd` | string | empty | run when the session gets locked by a lock screen app (needs `hyprland-lock-notify-v1`) |
| `on_unlock_cmd` | string | empty | run when the session gets unlocked by a lock screen app |
| `before_sleep_cmd` | string | empty | run on logind `PrepareForSleep` |
| `after_sleep_cmd` | string | empty | run on logind post-`PrepareForSleep` |
| `ignore_dbus_inhibit` | bool | `false` | ignore D-Bus idle inhibit events (e.g. from firefox) |
| `ignore_systemd_inhibit` | bool | `false` | ignore `systemd-inhibit --what=idle` inhibitors |
| `ignore_wayland_inhibit` | bool | `false` | ignore Wayland protocol idle inhibitors |
| `inhibit_sleep` | int | `2` | sleep inhibition mode, see below |

`[source ConfigManager.cpp | 0.1.8-2 | 2026-12-17]`; wiki agrees.

### inhibit_sleep modes

- `0`: disabled.
- `1` (normal): the system waits until `before_sleep_cmd` has been
  *spawned*.
- `2` (auto, default): picks `3` only when it recognizes hyprlock —
  when `before_sleep_cmd` contains the string `hyprlock`, or when
  `lock_cmd` contains `hyprlock` and `before_sleep_cmd` contains
  `lock-session`; otherwise falls back to `1`.
- `3` (lock notify): waits until the session is really locked, as
  reported over `hyprland-lock-notify-v1`. Works with any Wayland
  session-lock app; requires the compositor to provide the protocol —
  without it, hypridle warns at startup and `3`, `on_lock_cmd`,
  `on_unlock_cmd` do not work.
- The picked mode is printed at startup (`Sleep inhibition enabled -
  inhibiting until the wayland session gets locked` for mode 3).

`[source Hypridle.cpp switch on INHIBIT | 0.1.8-2 | 2026-12-17]`

Repo: the conf pins `inhibit_sleep = 3` explicitly. Auto-detection
would fall back to `1` here because `lock_cmd = lock-screen.sh lock
--from-idle` contains no `hyprlock` substring (the locker is named
inside the wrapper). `[repo hypridle.conf.in; source detection code]`

## Listeners

Every `listener { ... }` block is one rule; define as many as you
want. Variables (all registered in `ConfigManager.cpp`):

| Variable | Type | Default | Meaning |
|---|---|---|---|
| `timeout` | int | none (sentinel `-1`) | idle seconds; a listener without it logs `Category has a missing timeout setting` and is dropped |
| `on-timeout` | string | empty | run when the timeout passes |
| `on-resume` | string | empty | run when activity resumes after the timeout fired |
| `ignore_inhibit` | bool | `false` | ignore idle inhibitors (all types) for this rule only |
| `condition_cmd` | string | empty | run *before* `on-timeout`; exit 0 lets it fire, non-zero defers it |
| `condition_retry` | int | `0` | while deferred, re-run `condition_cmd` every N seconds; `0` = skip until the next idle cycle |

`[source ConfigManager.cpp, Hypridle.cpp | 0.1.8-2 | 2026-12-17]`

Semantics verified in `Hypridle.cpp`:

- `condition_cmd` and listener commands run via `/bin/sh -c`.
  `condition_cmd` runs synchronously (`runSync`) on the event loop —
  keep it fast; a blocking script holds up idle handling.
  `[source runConditionCmd/spawn | 0.1.8-2 | 2026-12-17]`
- A deferred `on-timeout` with `condition_retry > 0` stays pending
  and re-checks every `condition_retry` seconds while the user stays
  idle; any activity resets the listener and cancels the retry.
  `[source Hypridle.cpp event loop; wiki]`
- Omitting `on-timeout`/`on-resume` (or leaving them empty) ignores
  those events. `[source; README]`

## Locking on suspend

- The session locks *before* sleep: every route into sleep (
  `systemctl suspend`/`hibernate`/`suspend-then-hibernate`, a
  listener running `systemctl suspend`, lid close via logind
  `HandleLidSwitch`) goes through logind `PrepareForSleep`, so
  `before_sleep_cmd` fires for all of them, including sleeps hypridle
  did not initiate. `[wiki; source Hypridle.cpp handleDbusSleep]`
- `loginctl lock-session` only emits the session `Lock` signal;
  hypridle picks it up and runs `lock_cmd`. Keep the locker named in
  exactly one place (`lock_cmd`) so manual locks and sleeps share the
  path. `[wiki]`
- `loginctl lock-session` returns before the locker draws anything;
  `inhibit_sleep` closes that gap (see modes above). With a
  translucent lock screen still showing through on resume, also
  disable the locker's fade-in (hypridle#146): hyprlock accepts
  `--no-fade-in` or `animations` off. `[wiki]`

## source= directive

`source = <path>` includes another config file: paths are globbed
relative to the including file's directory, `~` expands, circular
includes are skipped (`alreadyIncludedSourceFiles`), non-files are
rejected. hyprlock registers the same handler.
`[source ConfigManager.cpp handleSource | 0.1.8-2 | 2026-12-17]`

## systemd unit

The Arch package ships `/usr/lib/systemd/user/hypridle.service`:
`Type=simple`, `ExecStart=/usr/bin/hypridle`, `Restart=on-failure`,
`PartOf`/`After=graphical-session.target`,
`WantedBy=graphical-session.target`,
`ConditionEnvironment=WAYLAND_DISPLAY`. Enable with
`systemctl --user enable --now hypridle.service`.
`[host; pacman -Ql hypridle; wiki]`

## Repo usage

- `~/.config/hypr/hypridle.conf` is *generated*, not stowed:
  `idle-tune.sh` renders it from battery/AC profiles. The stowed
  default (`modules/idle/.config/hypr/hypridle.conf.in`, rendered by
  install.sh) is the battery profile and doubles as the documented
  template. `[repo idle-tune.sh; lib/install.sh]`
- Profiles and defaults: battery dim 150 / lock 300 / screen-off 330
  / suspend 900; AC dim 300 / lock 600 / off 660 / suspend 1800.
  `0` disables a stage; validation requires `dim < lock <= off <
  suspend` for enabled stages. State lives in
  `~/.local/state/dotfiles/idle.conf` (source of truth); the previous
  rendered config is backed up to `idle-backup/` before each write,
  and a stale repo symlink at the config path is removed first
  (never write through a stow link). `[repo idle-tune.sh]`
- Rendered listener chain (battery defaults):
  1. 150 s: `idle-dim.sh dim` / `idle-dim.sh restore` — dims the
     panel to `IDLE_DIM_PERCENT` (15) via `panel-brightness.sh`
     instead of DPMS, so the screen does not turn off before the lock
     stage and flash back on.
  2. 300 s: `loginctl lock-session` — emits the Lock signal;
     hypridle runs `lock_cmd = lock-screen.sh lock --from-idle`.
  3. 330 s: `lock-screen.sh screen-off` with
     `condition_cmd = lock-screen.sh can-dpms-off`, `on-resume =
     lock-screen.sh unlocked`.
  4. 900 s: `lock-screen.sh suspend` with
     `condition_cmd = lock-screen.sh can-suspend`.
  The `can-*` guards return non-zero within 30 s of a resume stamp
  (`~/.local/state/dotfiles/resumed-at`), so listeners cannot fire on
  idle time counted just before a wake-up; `lock-screen.sh` repeats
  the guard internally as well. `[repo hypridle.conf.in;
  lock-screen.sh; idle-dim.sh]`
- `general` in the rendered config: `lock_cmd = lock-screen.sh lock
  --from-idle`, `unlock_cmd = lock-screen.sh unlocked`,
  `before_sleep_cmd = loginctl lock-session`, `after_sleep_cmd =
  lock-screen.sh resume`, `inhibit_sleep = 3`.
  `[repo hypridle.conf.in; idle-tune.sh render_config]`
- Start: autostart entry `hypridle|uwsm app -- idle-tune.sh run`.
  `run` applies the current power profile, then prefers
  `hypridle.service` (`enable --now` when disabled, else `start`)
  and only `exec`s hypridle directly when the unit is absent — never
  a second copy next to the unit. Keybind `mainMod + SHIFT + I` runs
  `idle-tune.sh toggle` (enable/disable: `systemctl --user
  enable/disable --now hypridle.service`, or start/stop the process
  without a unit). `[repo autostart.sh; idle-tune.sh; hyprland.lua:142]`
- Reload after config changes: `idle-tune.sh apply` restarts
  `hypridle.service` when it is active; without an active unit it
  restarts the directly-run daemon (`pkill -x hypridle` then
  `setsid hypridle &`, the start `enable` uses) when one is
  running. It must not signal the daemon: hypridle 0.1.8 handles
  no signals, so SIGUSR1's default action (Term, signal(7)) kills
  it instead of reloading — the old `pkill -USR1` fallback did
  exactly that (task 160, fixed 2026-12-18).
  `[repo idle-tune.sh reload_hypridle; source v0.1.8 no sigaction;
  signal(7)]`
- Power-source switching: `idle-tune.sh watch` re-applies on AC <->
  battery changes (checks every `IDLE_WATCH_INTERVAL`, default 30 s);
  profile detection reads `/sys/class/power_supply/A*/online` and
  defaults to AC when no supply exists (desktops/VMs). `IDLE_POWER`
  env overrides for tests. `[repo idle-tune.sh detect_power/watch]`
- Tests: `tests/idle.sh` stubs `hypridle`/`systemctl` and asserts the
  service-first start chain, the no-duplicate rule, the enable
  fallback, the unit-less reload restart (no SIGUSR1), and the
  repo-symlink safety. `[repo tests/idle.sh]`

## Disagreements and gotchas

- **`condition_cmd` works in 0.1.8**: the conf.in comment "even if
  this hypridle build ignores condition_cmd" is defensive only —
  v0.1.8 registers and runs it. `[source ConfigManager.cpp,
  Hypridle.cpp | 0.1.8-2 | 2026-12-17]`
- **SIGUSR1 does not reload config** (no signal handling in 0.1.8);
  SIGUSR1's default action terminates the process (signal(7),
  man-pages 6.20, fetched 2026-12-17), so `idle-tune.sh apply`
  restarts the daemon rather than signalling it — see Repo usage.
  `[source v0.1.8 | 0.1.8-2 | 2026-12-17]`
- **Inhibitors pause everything**: video players and browsers hold
  Wayland idle-inhibit during playback (not just fullscreen), which
  pauses *every* listener. Use per-listener `ignore_inhibit = true`
  for rules that must keep firing (e.g. keyboard backlight), not
  `general:ignore_wayland_inhibit`. `[wiki]`
- **Auto `inhibit_sleep` matches literal strings**: a wrapper script
  whose name lacks `hyprlock` silently degrades mode `2` to mode `1`;
  pin `3` when the locker is indirect. `[source Hypridle.cpp |
  0.1.8-2 | 2026-12-17]`
- **Upstream example vs repo**: the wiki/README example uses
  `lock_cmd = pidof hyprlock || hyprlock` and direct DPMS dispatches;
  the repo replaces both with `lock-screen.sh` (single locker entry
  point + DPMS/brightness restore + post-resume guard). The conf.in
  also notes Hyprland 0.57 removed the old string form of the
  screen-power dispatcher, so screen-off goes through the Lua
  dispatcher form inside `lock-screen.sh`. `[repo hypridle.conf.in
  comment; wiki example]`
