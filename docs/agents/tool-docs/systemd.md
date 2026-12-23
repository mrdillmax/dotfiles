# systemd reference (user services, units, timers, journalctl)

Verified 2026-12-17 against the installed **systemd 262.2-1**
(`pacman -Q systemd`; the task said "262" — the full pacman version
is 262.2-1). Man pages on the host belong to the same package.

Sources, by trust order when they disagree:

- **man**: `systemctl(1)`, `systemd.unit(5)`, `systemd.service(5)`,
  `systemd.timer(5)`, `journalctl(1)` — host man pages of systemd
  262.2-1, read 2026-12-17.
- **host**: `/usr/lib/systemd/system/swayosd-libinput-backend.service`
  (ships with the swayosd package; a `Type=dbus` example).
- **repo**: `modules/battery/.config/systemd/user/battery-alert.service`,
  `modules/udisks/.config/systemd/user/udiskie.service`,
  `modules/osd/.config/systemd/user/swayosd-server.service`,
  `lib/services.sh`, `lib/install.sh`, `lib/uninstall.sh`,
  `lib/system.sh`, `lib/dns.sh`, `lib/firewall.sh`,
  `modules/control-center/.local/bin/dotfiles-control-center`,
  `modules/waybar/.local/bin/waybar-units.sh`,
  `modules/fish/.config/fish/config.fish`,
  `tests/services.sh`, `tests/unit-cleanup.sh`, `tests/audit-units.sh`.

Stamp format: `[version | date | source]`, see `INDEX.md`.

Scope note: this file covers what the repo touches — user services
(`systemctl --user`), unit-file anatomy, timer basics (the repo ships
no timers), journalctl basics. System-administration depth (sockets,
mounts, cgroups) is out of scope.

## Two service managers

- `systemctl` without flags talks to the **system** manager
  (`--system` is the implied default); `systemctl --user` talks to
  the service manager of the calling user. `[man systemctl(1) |
  262.2-1 | 2026-12-17]`
- The repo's own units are all **user units**, stowed from
  `modules/<module>/.config/systemd/user/*.service` into
  `~/.config/systemd/user/` (the module directory is the stow
  package). `[repo layout; modules/AGENTS.md]`
- `enable --user` enables "for the calling user only"; `--runtime`
  enables for the current boot only; `--global` enables for all users
  and does *not* reload the daemon configuration. `[man
  systemctl(1) enable | 262.2-1 | 2026-12-17]`

## Unit file search paths

User units, in lookup order (first match wins; higher directories
shadow lower ones): `[man systemd.unit(5) | 262.2-1 | 2026-12-17]`

1. `~/.config/systemd/user/` (or `$XDG_CONFIG_HOME/systemd/user/`) —
   where stow puts the repo's units
2. `$XDG_CONFIG_DIRS/systemd/user/`
3. `/etc/systemd/user/`
4. `$XDG_RUNTIME_DIR/systemd/user/`
5. `/run/systemd/user/`
6. `$XDG_DATA_HOME/systemd/user/`
7. `$XDG_DATA_DIRS/systemd/user/`
8. `/usr/local/lib/systemd/user/`
9. `/usr/lib/systemd/user/`

System units live in `/etc/systemd/system/`,
`/usr/lib/systemd/system/` and friends (same man page). After editing
or adding any unit file, run `systemctl [--user] daemon-reload` (or
an equivalent) so the manager re-reads it — `enable` also triggers a
reload, `start` does not. `[man systemd.unit(5), systemctl(1) reload
| 262.2-1 | 2026-12-17]`

## Unit file anatomy

- Sections: `[Unit]` (dependencies, conditions, rate limits),
  `[Install]` (enable-time behavior), plus a type section
  (`[Service]`, `[Timer]`, ...). `[man systemd.unit(5),
  systemd.service(5), systemd.timer(5)]`
- `WantedBy=` / `RequiredBy=` live in `[Install]` only:
  `systemctl enable` creates a symlink in the `.wants/` (or
  `.requires/`) directory of each listed unit — e.g.
  `WantedBy=default.target` + enable →
  `default.target.wants/<unit>` symlink. They are not runtime
  settings (their runtime counterparts are `Wants=`/`Requires=`).
  `[man systemd.unit(5) | 262.2-1 | 2026-12-17]`
- `PartOf=` (runtime, `[Unit]`): dependency similar to `Requires=`
  but limited to **stopping and restarting** — when systemd stops or
  restarts the listed units, the action propagates to this unit;
  one-way (changes to this unit do not affect the listed ones). The
  repo's `swayosd-server.service` uses `PartOf=` + `After=` +
  `WantedBy=graphical-session.target` so the OSD daemon follows the
  session target. `[man systemd.unit(5); repo swayosd-server.service]`
- `After=` orders start-up only (no dependency by itself); pair with
  `Wants=`/`Requires=`/`PartOf=` when propagation is wanted.
  `[man systemd.unit(5)]`
- `ConditionEnvironment=` checks whether an environment variable is
  set (or unset with a `!` prefix) in the service manager's
  environment block; a failed condition skips the unit. Host example:
  `/usr/lib/systemd/user/hypridle.service` has
  `ConditionEnvironment=WAYLAND_DISPLAY` (see hypridle.md).
  `[man systemd.unit(5); host | 262.2-1 | 2026-12-17]`
- `StartLimitIntervalSec=` / `StartLimitBurst=` (`[Unit]`): rate
  limiting — units started more than *burst* times within *interval*
  are not permitted to start any more. `interval` is a time span
  (default unit seconds; `infinity` caps total attempts); defaults
  come from `DefaultStartLimitIntervalSec=`/`DefaultStartLimitBurst=`
  in the manager config; **`StartLimitIntervalSec=0` disables any
  rate limiting**. Applies to all starts (manual included), interacts
  with `Restart=`: a rate-limited unit is not auto-restarted anymore
  but can still be started manually or by a timer after the interval
  passes; `systemctl reset-failed` flushes the counter. The repo's
  `swayosd-server.service` sets `StartLimitIntervalSec=0` so a
  crashing OSD daemon is never rate-limited into a dead state.
  `[man systemd.unit(5); repo swayosd-server.service | 262.2-1 |
  2026-12-17]`
- Specifiers: `%h` = home directory of the user running the service
  manager instance (the system manager resolves it to `/root`). The
  repo's `battery-alert.service` uses
  `ExecStart=%h/.local/bin/battery-alert.sh daemon`.
  `[man systemd.unit(5) specifiers; repo battery-alert.service |
  262.2-1 | 2026-12-17]`

## systemctl commands the repo uses

`[man systemctl(1) | 262.2-1 | 2026-12-17; repo greps below]`

- `enable UNIT...`: creates the `[Install]` symlinks, then reloads
  the manager configuration (equivalent to `daemon-reload`); **does
  not start** the unit — combine with `--now` to start it. Enabling a
  masked unit errors out.
- `disable UNIT...`: removes the symlinks; does not stop the unit
  (combine with `--now`). With `--user`, if the unit is still enabled
  in global scope it may still start automatically — a warning is
  shown (suppress with `--no-warn`).
- `start`/`stop`/`restart`/`reload`/`try-restart`: runtime control.
  `reload` asks the *unit* to re-read its own configuration;
  `daemon-reload` makes systemd re-read the *unit file* — the man
  page warns not to confuse them.
- `is-enabled UNIT...`: exit 0 if at least one is enabled — the repo
  uses it as the single source of truth for a feature's state
  (control-center `service_toggle`).
- `is-active`: runtime state check.
- `list-unit-files [PATTERN...]`: lists installed unit files with
  their enablement state; the repo's `user_unit_exists` runs
  `systemctl --user list-unit-files --no-legend <unit>` and treats
  non-empty output as "installed".
- `status [PATTERN...]`: runtime status of the current or most
  recent invocation; `--failed` lists failed units.
- `daemon-reload`: re-read unit files (run after stow replaces unit
  files).
- `--failed --no-legend --plain`: machine-readable failed-unit list
  (waybar indicator).

## systemd.service essentials

- `Type=` values: `simple`, `exec`, `forking`, `oneshot`, `dbus`,
  `notify`, `notify-reload`, `idle`. `[man systemd.service(5) |
  262.2-1 | 2026-12-17]`
  - `simple` is the default when `ExecStart=` is given and neither
    `Type=` nor `BusName=` are: the manager considers the unit
    started immediately after `fork()` — before `execve()`. A
    `systemctl start` of a simple service **reports success even if
    the binary cannot be invoked** (missing binary, bad `User=`).
    The man recommends `Type=exec` for long-running services (waits
    for `execve()`; start then reports failure on a bad binary).
    All three repo units omit `Type=` → simple.
    `[man systemd.service(5); repo units]`
  - `dbus`: similar to simple, but the unit acquires automatic
    `Requires=`/`After=` dependencies on `dbus.socket` and is
    considered started when the bus name appears. The swayosd
    package's `swayosd-libinput-backend.service` is the host example
    (`Type=dbus`, `BusName=org.erikreider.swayosd`).
    `[man systemd.service(5); host unit]`
  - `oneshot`: the implied default when neither `Type=` nor
    `ExecStart=` are specified; for scripts that run and exit.
- `Restart=` values: `no` (default), `on-success`, `on-failure`,
  `on-abnormal`, `on-watchdog`, `on-abort`, `always`. Restarts do
  **not** happen when systemd itself stops/restarts the service.
  Clean exit (for `on-success`): exit code 0, or — for types other
  than `oneshot` — SIGHUP/SIGINT/SIGTERM/SIGPIPE, or
  `SuccessExitStatus=`. `on-failure` (used by all three repo units):
  restart on non-zero exit, on termination by a signal *excluding*
  those four, on operation timeouts, on watchdog timeout.
  `[man systemd.service(5); repo units | 262.2-1 | 2026-12-17]`
- `RestartSec=`: time to sleep before restarting; unit-less seconds
  or a time span; **default 100ms**. The repo's
  `swayosd-server.service` sets `RestartSec=3`; the other two units
  use the default. `[man systemd.service(5); repo units | 262.2-1 |
  2026-12-17]`

## Timer basics

The repo ships **no timers** (`find modules lib -name "*.timer"` →
empty, 2026-12-17): `battery-alert` is an event-driven daemon
(power_supply events), not a periodic job. Facts below are for future
timer work. `[repo find | 262.2-1 | 2026-12-17]`

- A `.timer` unit has `[Unit]`, `[Install]` and a `[Timer]` section;
  a timer triggers the service unit of the **same name** by default.
  `[man systemd.timer(5)]`
- Monotonic triggers: `OnActiveSec=` (relative to timer activation),
  `OnBootSec=`/`OnStartupSec=` (relative to boot/startup of the
  manager — for user units, of the user service manager),
  `OnUnitActiveSec=`/`OnUnitInactiveSec=` (relative to the triggered
  unit's last activation/inactivity — the "run every N after the
  previous run finished" pattern). Values take time units
  (`OnBootSec=5h 30min`). `[man systemd.timer(5) | 262.2-1 |
  2026-12-17]`
- `OnCalendar=`: wall-clock schedule; subject to `AccuracySec=`. A
  timer with at least one `OnCalendar=` acquires `After=` dependencies
  on `time-set.target` and `time-sync.target` so it does not fire
  before the clock is set. `[man systemd.timer(5) | 262.2-1 |
  2026-12-17]`
- `AccuracySec=`: the execution window — the unit may run any time
  between the specified time and `AccuracySec` later (batching to
  avoid simultaneous wakeups). `RandomizedDelaySec=` adds a random
  delay inside that window. `[man systemd.timer(5)]`
- `Persistent=` (default false, `OnCalendar=` only): stores the last
  trigger time on disk; when the timer activates, the service runs
  immediately if it would have been triggered at least once while the
  timer was inactive (catches up missed runs). `systemctl clean
  --what=state <timer>` removes the timestamp file.
  `[man systemd.timer(5) | 262.2-1 | 2026-12-17]`
- Enable the `.timer` (its `[Install]` pulls in the service);
  `systemctl list-timers` shows next elapse. `[man
  systemd.timer(5)]`

## journalctl basics

- `-u, --unit=UNIT|PATTERN`: messages of a unit — matches
  `_SYSTEMD_UNIT=UNIT`, messages from systemd itself, coredumps, and
  `_SYSTEMD_SLICE=UNIT` (children included). Repeatable. **With
  `--user`, every `-u` argument is converted to `--user-unit=`.**
  `[man journalctl(1) | 262.2-1 | 2026-12-17]`
- `--user-unit=UNIT`: user-session unit — matches
  `_SYSTEMD_USER_UNIT=` plus `_UID=`, session systemd messages and
  coredumps; repeatable. `[man journalctl(1) | 262.2-1 | 2026-12-17]`
- Filters: `-p, --priority=`, `-S, --since=` / `-U, --until=`,
  `-b, --boot=`, `-n, --lines=`, `-f, --follow`, `-k, --dmesg`
  (kernel), `-t, --identifier=`, `-I, --invocation=` (one invocation,
  added in v257). `[man journalctl(1)]`
- Maintenance: `--disk-usage` (archived + active journal size);
  `--vacuum-size=`, `--vacuum-time=`, `--vacuum-files=` remove
  archived journal files older/larger than the limit — `--vacuum-time=`
  does not shrink what `--disk-usage` reports, since active journals
  are included there; the three can be combined. Requires root for
  the system journal. `[man journalctl(1) | 262.2-1 | 2026-12-17]`

## Repo usage

### The three user units

All are stowed into `~/.config/systemd/user/` and listed in the
module's `module.conf` `SERVICES=()`; none sets `Type=` (→ simple).
`[repo units; module.conf]`

| Unit | Module | Key settings |
|---|---|---|
| `battery-alert.service` | battery | `ExecStart=%h/.local/bin/battery-alert.sh daemon`, `Restart=on-failure`, `WantedBy=default.target` |
| `udiskie.service` | udisks | `ExecStart=/usr/bin/udiskie --automount --notify --tray`, `Restart=on-failure`, `WantedBy=default.target` |
| `swayosd-server.service` | osd | `ExecStart=/usr/bin/swayosd-server`, `Restart=on-failure`, `RestartSec=3`, `After=`/`PartOf=`/`WantedBy=graphical-session.target`, `StartLimitIntervalSec=0` |

`default.target` units run for the whole user session;
`graphical-session.target` units only inside a graphical session —
uwsm's generated `wayland-session@.target` is bound to it (see
uwsm.md).

### Enable/start lifecycle (lib/services.sh)

- `user_unit_exists <unit>`: `systemctl --user list-unit-files
  --no-legend <unit>` non-empty, or the file exists in
  `/usr/lib/systemd/user/`, `/etc/systemd/user/` or
  `~/.config/systemd/user/` (the last is where stow puts repo units).
- `enable_services`: reads `SERVICES=()` from each selected module's
  `module.conf`; skips units that do not exist with a warning; runs
  `systemctl --user daemon-reload` first (unit files may have just
  been replaced); interactive → TUI checklist of "module: service"
  rows; non-interactive → only modules explicitly named in
  `MODULES_ARG` get enabled; then `systemctl --user enable --now
  <unit>` per pick, warning (never aborting) on failure.
  `[repo lib/services.sh; tests/services.sh]`
- Install-time cleanup (`lib/install.sh cleanup_deselected_module_units`,
  `tests/unit-cleanup.sh`): units of deselected modules are stale —
  repo symlinks are backed up, removed, `systemctl --user disable
  --now` + `daemon-reload`; a byte-identical plain copy is reported,
  never deleted; units the installer never linked are untouched;
  dry-run only prints. `[repo tests/unit-cleanup.sh]`
- Uninstall (`lib/uninstall.sh`): `systemctl --user disable --now`
  per unit, then `daemon-reload`. `[repo lib/uninstall.sh:232-273]`

### Control center toggles

- `service_set <unit> 0|1` → `systemctl --user enable/disable --now`;
  `service_toggle` uses `is-enabled` as the state (the enabled state
  *is* the state — no second file to drift).
  `[repo dotfiles-control-center:969-995]`
- `osd_toggle` flips both halves: the `ENABLED=0` bind-guard state
  file (`feature_flip osd`) and `swayosd-server.service`, then
  `hyprctl reload`. `[repo dotfiles-control-center:1030-1047]`
- Service rows render only when `unit_exists` (same
  `list-unit-files` check as the installer).
  `[repo dotfiles-control-center:952-958]`

### Other systemctl/journalctl usage

- Failed-unit indicator: `modules/waybar/.local/bin/waybar-units.sh`
  polls `systemctl --failed --no-legend --plain` and
  `systemctl --user --failed ...`, emits a waybar custom-module JSON
  row; waybar `on-click` opens a terminal with `systemctl --failed`.
- System (not user) units: `lib/system.sh` (`systemctl enable --now
  cpupower`, `restart NetworkManager`, `restart unbound` when
  present, `start systemd-zram-setup@zram0.service`, `daemon-reload`,
  `list-unit-files` presence checks), `lib/dns.sh` (`is-active`
  probes), `lib/dns_config.sh` (`restart pihole-FTL`),
  `lib/firewall.sh` (`systemctl --user enable --now syncthing.service`,
  gated on syncthing being installed — `tests/services.sh`).
- Power: `systemctl suspend` (`lock-screen.sh`, `lid-handler.sh`);
  `systemctl poweroff`/`reboot` run as hyprshutdown's `--post-cmd`
  (`powermenu.sh`); hyprshutdown itself goes through
  `systemd-run --user --scope` when `systemctl --user is-active
  --quiet 'wayland-wm@*'` and systemd-run exist, plain otherwise;
  direct `systemctl poweroff`/`reboot` only when hyprshutdown is
  absent.
- Journal maintenance: `sudo journalctl --vacuum-time=2d` in the fish
  autologin path (`modules/fish/.config/fish/config.fish:80`) and in
  the control-center pacman-cache cleanup command
  (`dotfiles-control-center:2866`) — system journal, needs root.
- Audit: `tests/audit-units.sh` verifies unit files of installed
  modules only (`systemd-analyze verify` with a stub); a unit whose
  ExecStart script belongs to a hardware-skipped module must not fail
  the audit.

## Disagreements and gotchas

- **`enable` ≠ start**: every repo call site that wants the unit
  running passes `--now` (or follows with `start`); a bare `enable`
  leaves the unit installed but stopped. `[man systemctl(1); repo
  greps | 262.2-1 | 2026-12-17]`
- **`reload` vs `daemon-reload`**: `systemctl --user reload <unit>`
  re-reads the *service's* config, not the unit file; after stow
  replaces a `.service` file the manager needs `daemon-reload` —
  `lib/services.sh` and `lib/install.sh` both run it before
  enabling. `[man systemctl(1) reload | 262.2-1 | 2026-12-17]`
- **simple services lie about start success**: with `Type=simple`
  (all three repo units), `systemctl start` reports success even when
  the binary is missing or fails to exec; check `is-active`/logs for
  the real state. `[man systemd.service(5) | 262.2-1 | 2026-12-17]`
- **`disable --user` global-scope warning**: a unit enabled both
  globally and for the user warns on disable (it still starts via the
  global enablement); `--no-warn` suppresses. `[man systemctl(1)
  disable | 262.2-1 | 2026-12-17]`
- **`%h` in system units is `/root`**: specifiers resolve against the
  manager instance — user units get the user's home, system units
  `/root`. `[man systemd.unit(5) specifiers | 262.2-1 | 2026-12-17]`
- **journalctl vacuum needs root and only trims archives**:
  `--vacuum-time=2d` removes archived journal files older than 2d;
  active journals are not touched, so `--disk-usage` may not drop as
  much as expected. `[man journalctl(1) | 262.2-1 | 2026-12-17]`
