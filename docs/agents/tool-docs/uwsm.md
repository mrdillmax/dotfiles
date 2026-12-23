# uwsm reference

Verified 2026-12-17 against the installed **uwsm 0.27.3-1**
(`pacman -Q uwsm`; `uwsm --version` prints `uwsm 0.27.3`).

Sources, by trust order when they disagree:

- **man**: the installed man pages — `man uwsm(1)`, `man uwsm-app(1)`,
  `man uwsm-plugins(3)`. All dated 2026-12-04, shipped with 0.27.3-1.
  Two man facts are stale against the shipped code; see
  Disagreements below.
- **help**: `uwsm --help` and `uwsm {select,start,stop,finalize,app,
  check,aux} -h` output, run 2026-12-17.
- **source**: the installed implementation —
  `/usr/share/uwsm/modules/uwsm/main.py` (`PROJECT_VERSION =
  "0.27.3"`), `/usr/lib/uwsm/prepare-env.sh`,
  `/usr/share/uwsm/plugins/hyprland.sh`, and the unit files in
  `/usr/lib/systemd/user/`. The installed code wins on disagreement
  with the man pages.
- **entry**: `/usr/share/wayland-sessions/hyprland-uwsm.desktop`
  (shipped by the hyprland package, not uwsm).
- **hyprland src**: Hyprland `Compositor.cpp` (main branch, checked
  via search 2026-12-17) plus strings in the installed hyprland
  0.57.2-5 binary.
- **upstream**: https://github.com/Vladimir-csp/uwsm README, checked
  2026-12-17 via search.
- **wiki**: https://wiki.hypr.land/useful-utilities/uwsm (Hyprland
  wiki).
- **archwiki**: https://wiki.archlinux.org/title/Hyprland, fetched
  2026-12-17 (oldid 891753, edited 2026-12-05).
- **repo**: `modules/uwsm/`, `modules/fish/`, `modules/autostart/`,
  `modules/rofi/.local/bin/powermenu.sh`,
  `modules/control-center/`, `modules/hypr-float/`, `lib/install.sh`,
  `lib/restore.sh`, `docs/arch-install.md` (what this repo actually
  configures).
- **140**: verified facts from task 140 notes
  (`.tasks/unverified/140-uwsm-reference.md`), 2026-12-17.

Stamp format: `[version | date | source]`, see `INDEX.md`.

## What uwsm is

- Universal Wayland Session Manager: wraps an arbitrary Wayland
  compositor in a set of systemd user units, providing environment
  management, XDG autostart support, scoped application launch, and
  clean shutdown. `[man uwsm(1); upstream]`
- The repo uses it as the session manager for Hyprland: fish autologin
  starts the desktop through it, and apps launch as systemd scopes via
  `uwsm app --`. `[repo]`
- The uwsm package also ships `uwsm-app`, `fumon`, `uuctl`,
  `uwsm-terminal`, `wait-tray`; this repo uses only `uwsm` and
  `uwsm app`. `[repo; pacman -Ql uwsm | 0.27.3-1]`

## Session lifecycle: uwsm start

- Syntax: `uwsm start [-D name[:name...]] [-a|-e] [-N Name] [-C
  Comment] [-U {run|home}] [-t|-T] [-F] [-g S|-G S] [-o] [-n] --
  compositor [args ...]`. Always use `--` to disambiguate dashed
  arguments meant for the compositor. `[man uwsm(1); help]`
- The first compositor argument is the ID: an executable name, a
  Desktop Entry ID (optionally with `:`-delimited action ID), or the
  special values `select` / `default`. A path implies hardcode mode.
  The ID (basename of the resolved arg 0) becomes the `%I` specifier
  of every generated unit. `[man; help; source main.py CompGlobals]`
- Key options: `-D` fills `XDG_CURRENT_DESKTOP` (`-a` append, default;
  `-e` exclusive), `-N`/`-C` set the unit's fancy name/description,
  `-U {run|home}` picks where generated unit files live
  (`$XDG_RUNTIME_DIR/systemd/user` default, or
  `$XDG_CONFIG_HOME/systemd/user`), `-t` skips tweak drop-ins, `-o`
  generates without starting, `-n` dry run. `[man; help]`
- After units are (re)generated, uwsm starts
  `wayland-session-bindpid@${PID}.service` to track the invoking PID,
  then replaces itself with a `systemctl` invocation that starts
  `wayland-wm@${ID}.service` and waits for it. `[man uwsm(1)]`
- The env saved from the `uwsm start` context is loaded at
  graphical-session-pre stage (or the POSIX shell profile is sourced),
  uwsm env files are sourced, and the delta is exported to the systemd
  and D-Bus activation environments and marked for cleanup at
  shutdown. Inside the preloader, `IN_UWSM_ENV_PRELOADER=true`.
  `[man; source prepare-env.sh]`

### Repo startup path

- `modules/fish/.config/fish/config.fish`: on tty1,
  `uwsm check may-start` gates `exec uwsm start hyprland-uwsm.desktop
  > /dev/null 2>&1`. Checking `WAYLAND_DISPLAY` alone was not enough:
  the user may already be logged in on another VT.
  `[repo; tests/fish-autologin.sh]`
- `/usr/share/wayland-sessions/hyprland-uwsm.desktop` (hyprland
  package): `Exec=uwsm start -e -D Hyprland hyprland.desktop`,
  `DesktopNames=Hyprland`. `[entry]`
- `docs/arch-install.md` tells the user to run
  `uwsm start hyprland-uwsm.desktop` when the desktop doesn't start
  after login. `[repo]`

## Generated systemd units

All templated on the compositor ID (`%I`). `[man uwsm(1); source
/usr/lib/systemd/user/]`

| Unit | Role |
|---|---|
| `wayland-session-pre@.target` | session preparation stage; bound to `graphical-session-pre.target` |
| `wayland-wm-env@.service` | environment preloader: `ExecStart=uwsm aux prepare-env`, `ExecStopPost=uwsm aux cleanup-env`, `RemainAfterExit=yes`, `session.slice` |
| `wayland-session@.target` | session target; bound to `graphical-session.target`, requires the pre target and `wayland-wm@.service` |
| `wayland-wm@.service` | the compositor: `Type=notify`, `NotifyAccess=all`, `ExecStart=uwsm aux exec -- %I`, `Slice=session.slice`, `TimeoutStartSec=30`, `EnvironmentFile=-%t/uwsm/env_session.conf` |
| `wayland-session-xdg-autostart@.target` | bound to `xdg-desktop-autostart.target` |
| `wayland-session-envelope@.target` | lives through the whole lifecycle; `BindsTo` the env and wm services |
| `wayland-session-shutdown.target` | conflicts with the targets above for shutdown; every session unit routes `OnSuccess`/`OnFailure` to it with job mode `replace-irreversibly` |
| `wayland-session-bindpid@.service` | PID-tracking session killswitch (`uwsm aux waitpid`, or the package's `waitpid` binary) |
| `wayland-session-waitenv.service` | `uwsm aux waitenv`; delays `graphical-session.target` until the expected vars appear; `TimeoutStartSec=30` |

- The compositor unit is `Type=notify` and awaits a ready
  notification: either `uwsm finalize` or the automatic finalization
  (below). `[source unit files; man]`
- Apps live in nested slices that die with the session:
  `app-graphical.slice`, `background-graphical.slice`,
  `session-graphical.slice` (shipped in `/usr/lib/systemd/user/`, each
  `PartOf=graphical-session.target`). The compositor itself runs in
  `session.slice`. `[man; source]`

## Automatic finalization and uwsm finalize

- The compositor must get `WAYLAND_DISPLAY` into the systemd
  activation environment, or startup times out and the session is
  torn down (`OnFailure=wayland-session-shutdown.target`).
  `[man; source unit files]`
- `uwsm start` forks a watcher (double-fork, reparented to init) that
  polls `WAYLAND_DISPLAY` plus `UWSM_WAIT_VARNAMES` in the activation
  environment over D-Bus. When they appear, it waits
  `UWSM_WAIT_VARNAMES_SETTLETIME` (default 0.2 s), syncs the env delta
  to systemd and D-Bus, and notifies the unit. This is uwsm's
  "automatic finalization logic". `[source main.py cmd_start]`
- The watcher's timeout is the `wayland-wm@.service`
  `TimeoutStartUSec` unit property, 30 s as shipped. The man page
  claims a 10-second default; the installed code and unit files say
  30. Installed version wins (see Disagreements).
  `[source main.py, unit files | 0.27.3-1 | 2026-12-17]`
- `uwsm finalize [VAR_NAME ...]` is for compositors that do not touch
  the activation environment themselves: it exports `WAYLAND_DISPLAY`,
  `DISPLAY`, and any vars named in arguments or
  `UWSM_FINALIZE_VARNAMES`, adds them to the cleanup list, and sends
  the startup notification. Direct `VAR=value` assignment is allowed
  but meant only for flags used with `UWSM_WAIT_VARNAMES`.
  `[man; help]`
- Hyprland does the export itself: at startup it spawns
  `systemctl --user import-environment DISPLAY WAYLAND_DISPLAY
  HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP XDG_SESSION_TYPE
  QT_QPA_PLATFORMTHEME PATH XDG_DATA_DIRS`, then
  `dbus-update-activation-environment --systemd` with the same set,
  and unsets them on exit. Verified in the installed hyprland
  0.57.2-5 binary (the command strings are present) and in Hyprland
  `Compositor.cpp` (main). Toggles:
  `HYPRLAND_NO_SD_VARS` (skip env management),
  `HYPRLAND_NO_SD_NOTIFY`, `HYPRLAND_NO_SD_TARGET` (skip starting
  `hyprland-session.target`; Hyprland skips it anyway when
  `MANAGERPID` is set, i.e. under systemd/uwsm).
  `[hyprland src; upstream hyprwm/Hyprland#7083]`
- Consequence for this repo: nothing calls `uwsm finalize`, and none
  is needed. The Hyprland plugin pre-fills the finalize/wait var
  lists (below), and Hyprland's own import satisfies the watcher.
  `[repo grep: no uwsm finalize call | 2026-12-17]`

## Stopping the session

- `uwsm stop [-r [compositor]] [-U {run|home}] [-n]`: stops the
  compositor and session; `-r` also removes the generated unit files
  (all, or only the given compositor ID / `tweaks` / `generic` marks).
  `[man; help]`
- Equivalent shutdown triggers: stopping `wayland-wm@*.service` or
  `wayland-session-envelope@*.target`, or starting
  `wayland-session-shutdown.target`. Systemd stops all user units in
  reverse; the env preloader unsets everything marked for cleanup.
  `[man; upstream README]`
- Do not use the compositor's native exit or kill its process
  directly. ArchWiki adds the Hyprland-specific form: under uwsm avoid
  `hl.dsp.exit()` and direct process termination; use `uwsm stop` or
  `loginctl terminate-user`. `[man; archwiki]`
- If complex dependencies make a destructive transaction, set
  `UWSM_STOP_JOB_MODE=replace-irreversibly` (default job mode:
  `replace`). `[man]`
- Repo: `modules/rofi/.local/bin/powermenu.sh` logout runs `uwsm
  stop`; shutdown/reboot go through hyprshutdown (or plain
  `systemctl poweroff/reboot`), not uwsm. `[repo]`

## uwsm check: may-start and is-active

- `uwsm check may-start [-g [S]] [-i] [-r] [-v] [-q] [N ...]` returns
  0 when launching a session is safe, 1 otherwise. Conditions checked
  (from `check_may_start()`): not root; `DBUS_SESSION_BUS_ADDRESS`
  set; parent process is a login shell (unless `-i`); the system is at
  `graphical.target` (`-g S` waits up to S seconds, default 60, 0 or
  less disables); no compositor / `graphical-session*` target active
  yet; foreground VT among the allowed ones (default: 1); the login
  session's VT matches; the session is local (unless `-r`).
  `[man; source main.py check_may_start]`
- The man page's warning: using `may-start` as the startup condition
  is essential, not just to avoid accidental starts, because startup
  may source the shell profile and loop. `[man uwsm(1)]`
- `uwsm check is-active [-v] [compositor]` checks whether a specific
  compositor's unit or `graphical-session*` targets are active or
  activating. `[man]`
- Repo gate: `uwsm check may-start` plus a `tty1` test in fish
  config (above). `tests/fish-autologin.sh` stubs `uwsm` to drive both
  branches of the gate. `[repo]`

## uwsm select and default-id

- `uwsm select` opens a whiptail menu over the `wayland-sessions` XDG
  data hierarchy and writes the choice to
  `${XDG_CONFIG_HOME}/uwsm/default-id`; nothing else happens. Returns
  1 on cancel. `[man; help]`
- The default ID is read from the first `uwsm/default-id` file found
  in the XDG config hierarchy (then system data hierarchy).
  `[man; source main.py]`
- The repo does not use `select`; the fish gate names
  `hyprland-uwsm.desktop` directly. `[repo]`

## uwsm app: application units

- Syntax: `uwsm app [-s {a,b,s,custom.slice}] [-t {scope,service}]
  [-a app_name] [-u unit_name] [-d unit_description] [-p
  Property=value] [-S {out,err,both}] [-T] -- application [args
  ...]`. `[help; man]`
- Slice selector (default `a`): `a` = `app-graphical.slice`, `b` =
  `background-graphical.slice`, `s` = `session-graphical.slice`, or
  any slice by full name. Apps in these slices are terminated on
  session end. `[man]`
- Unit type: `scope` (default, preset by `UWSM_APP_UNIT_TYPE`) or
  `service`. `[man]`
- The application may be a command, a Desktop Entry ID (with optional
  `:`-delimited action ID), or a path to a `.desktop` file. Always use
  `--` before arguments meant for the app. `[help]`
- `-a` overrides the app-name substring in the generated unit name,
  `-u` the whole unit name, `-d` the unit description, `-p` sets an
  extra unit property (repeatable), `-S` silences stdout/stderr/both,
  `-T` launches in a terminal (command may be empty). `[man; help]`
- **App daemon**: `uwsm app` pays Python startup on every call, so the
  package ships `wayland-wm-app-daemon.service`: arguments go in via
  `$XDG_RUNTIME_DIR/uwsm-app-daemon-in` (NUL-delimited, one command
  per write+close; first arg `app`, `ping`, or `stop`), generated
  shell code comes back via `uwsm-app-daemon-out`, and the `uwsm-app`
  client script evals it. Single commands are prefixed `exec`;
  iterated commands get `&` plus `wait`. `uwsm-app(1)` is the faster
  client with the same arguments; the repo does not call it directly.
  `[man uwsm(1) APP DAEMON; man uwsm-app(1)]`

### Repo app usage

- `modules/autostart/.local/bin/autostart.sh` wraps nearly every
  default entry in `uwsm app -- ` (waybar, dunst, awww-daemon,
  hyprpolkitagent, the two cliphist watchers, wl-clip-persist,
  per-window-layout, kbuildsycoca, kopia-ui, hypridle via
  `idle-tune.sh run`, vesktop, obsidian, firefox, steam). The
  `monitor-profiles` entry (`monitor-profiles.sh watch`) is the only
  default that is **not** wrapped. Hyprland's start handler runs
  `autostart.sh run` (`modules/hypr/.config/hypr/hyprland.lua`).
  `[repo]`
- The waybar entry passes explicit config paths
  (`uwsm app -- waybar -c ~/.config/waybar/config.jsonc -s
  ~/.config/waybar/style.css`) so a leftover legacy `config` cannot
  win. `[repo autostart.sh; docs/agents/tool-docs/waybar.md]`
- `entry_command_available()` in autostart.sh strips a leading
  `uwsm app -- ` before checking the command exists. `[repo]`
- `modules/control-center/.local/bin/dotfiles-control-center`
  `waybar_start` uses `uwsm app -- waybar ...` when uwsm exists, else
  plain waybar. `lib/install.sh` `refresh_waybar` restarts waybar via
  `(setsid uwsm app -- waybar -c "$conf" -s "$style" &)`.
  `[repo]`
- Exception: `modules/hypr-float/.local/bin/hypr-float.sh` launches
  the float bar directly, not through `uwsm app`, because the pidfile
  must hold the bar's own pid for `off` to kill it (uwsm app returns
  through the scope). `[repo hypr-float.sh comment]`
- `tests/greeter.sh` and `tests/waybar-monitor.sh` stub `uwsm` on
  `PATH` and assert autostart entries reach it as `uwsm app -- ...`.
  `[repo]`

## Environment files: format and precedence

- Files in the XDG config hierarchy: `uwsm/env`, `uwsm/env.d/*`,
  `uwsm/env-${compositor}`, `uwsm/env-${compositor}.d/*`, plus
  `uwsm/default-id`. Fallback extends into the system part of the XDG
  data hierarchy for distro-level defaults. `[man uwsm(1)]`
- Format: POSIX shell, sourced by `uwsm aux prepare-env` through
  `/usr/lib/uwsm/prepare-env.sh`. A file is sourced only if it exists,
  is a regular readable file, and passes `sh -n`; the repo's env files
  use `export KEY=VALUE` lines with `#` comments, which is fine for
  shell sourcing (the ArchWiki "without comments" wording does not
  apply to uwsm files). `[source prepare-env.sh source_file; repo
  modules/uwsm/env.common]`
- Load order, two levels. `[source prepare-env.sh
  in_each_config_dir_reversed, process_config_dirs_reversed]`
  - Config dirs are processed in reverse: `XDG_DATA_DIRS` entries
    first (lowest priority), then `XDG_CONFIG_DIRS`, then
    `XDG_CONFIG_HOME` last (highest; later exports win).
  - Within each dir: `uwsm/env` first, then `uwsm/env-${name}` for
    each name in `XDG_CURRENT_DESKTOP` (lowercased, in its original
    order), then the matching `.d/` subdirectory after each file.
    The man page attributes this order to an `XDG_CURRENT_SESSION`
    var; no such var exists in the installed uwsm, the code reads
    `XDG_CURRENT_DESKTOP` (see Disagreements).
  - `.d/` fragments with suffixes `.bak`, `~`, `.disabled`,
    `.example`, `.sample`, `.broken` are skipped. `[source
    prepare-env.sh source_dir; man]`
- Before env files load, the preloader sets the basic XDG vars
  (`XDG_CONFIG_DIRS`, `XDG_DATA_DIRS`, `XDG_SESSION_TYPE=wayland`,
  `XDG_BACKEND=wayland`, ...) only if unset, sets
  `XDG_CURRENT_DESKTOP`/`XDG_SESSION_DESKTOP`/`XDG_MENU_PREFIX` from
  the compositor ID and `-D` names, and runs the compositor plugin's
  `quirks__` function. `[source prepare-env.sh]`
- The pre/post env delta is exported to the systemd user manager and
  D-Bus activation environments and written to a cleanup list for the
  shutdown stage. `[man; upstream README; source main.py
  prepare_env]`

### Repo env files (rendered by install.sh)

- `modules/uwsm/env.common` + `profiles/gpu/<profile>/env` +
  `XCURSOR_THEME`/`XCURSOR_SIZE` render into `~/.config/uwsm/env`
  (`lib/install.sh` `render_uwsm`). `modules/uwsm/env-hyprland.common`
  + `hosts/<host>/env-hyprland` + optional
  `~/.config/uwsm/env-hyprland.local` render into
  `~/.config/uwsm/env-hyprland`. The `*.common` fragments are repo-only
  and never stowed. `[repo lib/install.sh; modules/AGENTS.md]`
- `env.common` carries the shared session env: toolkit backend vars
  (`QT_QPA_PLATFORM`, `GDK_BACKEND`, ...), `XDG_CURRENT_DESKTOP=
  Hyprland`, `TERMINAL=kitty`, `QT_QPA_PLATFORMTHEME=qt6ct` (pinned by
  `tests/qt-theme.sh`), `XDG_DATA_HOME`/`XDG_DATA_DIRS` overrides.
  `[repo modules/uwsm/env.common]`
- `env-hyprland` is where Hyprland-only `HYPR*`/`AQ_*` vars go; the
  Hyprland wiki and ArchWiki both direct `AQ_DRM_DEVICES` there for
  multi-GPU. `hosts/laptop/env-hyprland` documents the
  `AQ_DRM_DEVICES` by-path example. `[repo hosts/*/env-hyprland;
  wiki; archwiki]`
- `docs/arch-install.md`: the installer rewrites `~/.config/uwsm/env`
  and `~/.config/uwsm/env-hyprland`, which carry the GPU variables.
  `[repo]`
- `lib/restore.sh` maps both rendered files (`.config/uwsm/env` and
  `.config/uwsm/env-hyprland`) back to the `uwsm` module. `[repo]`

## UWSM_* environment variables

| Var | Meaning |
|---|---|
| `UWSM_UNIT_RUNG` | `run` (default, `$XDG_RUNTIME_DIR/systemd/user`) or `home` (`$XDG_CONFIG_HOME/systemd/user`) for generated unit/drop-in files; preset by `-U` on start/stop |
| `UWSM_TWEAKS` | `False` removes and skips tweak drop-ins for other software (preset by `-t`) |
| `UWSM_FINALIZE_VARNAMES` | whitespace-separated extra var names for `uwsm finalize`; plugins append to it |
| `UWSM_WAIT_VARNAMES` | vars to wait for in the activation env before the graphical session proceeds (besides `WAYLAND_DISPLAY`) |
| `UWSM_WAIT_VARNAMES_TIMEOUT` | seconds to wait for those vars. Man says default 10; installed code default is 30 and both wait call sites pass the unit's `TimeoutStartUSec` (30 s). See Disagreements |
| `UWSM_WAIT_VARNAMES_SETTLETIME` | pause after all vars appear (default 0.2) |
| `UWSM_ALWAYS_EXPORT_VARNAMES`, `UWSM_NEVER_EXPORT_VARNAMES`, `UWSM_ALWAYS_CLEANUP_VARNAMES`, `UWSM_NEVER_CLEANUP_VARNAMES` | filter the export/cleanup var-name sets; plain or `+`-prefixed names added, `--`-prefixed removed; `never` lists win |
| `UWSM_APP_UNIT_TYPE` | default unit type for `uwsm app` (`scope` default) |
| `UWSM_SILENT_START` | `1`/`True` silences `uwsm start` stdout; `2` also silences warnings |
| `UWSM_STOP_JOB_MODE` | `fail` \| `replace` (default) \| `replace-irreversibly` for `uwsm stop` |
| `UWSM_DEBUG`, `DEBUG` | `True` or positive int dumps debug info to stderr |

`[man uwsm(1) Environment vars; source main.py get_waitenv_timeout]`

## Plugins (uwsm-plugins(3))

- Shell plugins live in `${PREFIX}/share/uwsm/plugins/` named
  `${__WM_BIN_ID__}.sh`, where `__WM_BIN_ID__` is arg 0 of the
  compositor command line sanitized to `[a-z0-9_]` (man:
  `s/(^[^a-zA-Z]|[^a-zA-Z0-9_])+/_/`) and lowercased. Installed:
  `hyprland.sh`, `labwc.sh`, `mango.sh`, `niri.sh`, `niri_session.sh`,
  `start_hyprland.sh`, `sway.sh`, `wayfire.sh`.
  `[man uwsm-plugins(3); ls /usr/share/uwsm/plugins]`
- The standard loader functions (`load_wm_env`,
  `process_config_dirs*`, `in_each_config_dir*`, `source_file`) live
  in `/usr/lib/uwsm/prepare-env.sh` in 0.27.3, not in `main.py` the
  man page points at; plugins may replace any of them with
  `__`-suffixed variants and call the originals explicitly.
  `[source prepare-env.sh; man uwsm-plugins(3)]`
- Plugin-visible vars: `__WM_ID__`, `__WM_ID_UNIT_STRING__`,
  `__WM_BIN_ID__`, `__WM_DESKTOP_NAMES__` (+ lowercase and
  `_FIRST_` forms), `__WM_DESKTOP_NAMES_EXCLUSIVE__` (true when `-e`
  was given), `__OIFS__`. `quirks__${__WM_BIN_ID__}` runs before env
  loading. `[man uwsm-plugins(3); source]`
- The Hyprland plugin (`hyprland.sh`): appends `Hyprland` to
  `XDG_CURRENT_DESKTOP` unless `-e` was used; appends
  `HYPRLAND_INSTANCE_SIGNATURE HYPRLAND_CMD HYPRCURSOR_THEME
  HYPRCURSOR_SIZE XCURSOR_SIZE XCURSOR_THEME` to
  `UWSM_FINALIZE_VARNAMES` and `HYPRLAND_INSTANCE_SIGNATURE` to
  `UWSM_WAIT_VARNAMES`. `[source hyprland.sh | 0.27.3-1]`

## Disagreements and gotchas

- **man vs code, timeout**: `man uwsm(1)` gives
  `UWSM_WAIT_VARNAMES_TIMEOUT` a default of 10 and says startup
  "will timeout in 10 seconds"; the installed 0.27.3 code defaults to
  30 (`get_waitenv_timeout`) and both wait sites pass the unit's
  `TimeoutStartUSec`, shipped as `TimeoutStartSec=30` in
  `wayland-wm@.service` and `wayland-session-waitenv.service`.
  Installed version wins: expect 30 s. `[man vs source | 0.27.3-1 |
  2026-12-17]`
- **man vs code, env order var**: the man page says
  `env-${compositor}` files load "in the order of items listed in
  XDG_CURRENT_SESSION var"; the code reads `XDG_CURRENT_DESKTOP`
  instead, and `XDG_CURRENT_SESSION` appears nowhere in the installed
  package. `[man vs source | 0.27.3-1 | 2026-12-17]`
- **Hyprland upstream stance**: the Hyprland wiki and ArchWiki note
  Hyprland no longer recommends starting via uwsm (considered
  experimental, for advanced users; wiki commit 7611480, Hyprland
  discussion 11255). This repo uses uwsm deliberately; the reference
  documents the tool as installed, not upstream's recommendation.
  `[wiki; archwiki | 2026-12-17]`
- **Exit path**: under uwsm, never exit via the compositor's native
  mechanism or a direct kill; use `uwsm stop` (repo powermenu logout
  does). `[man; archwiki; repo]`
- **`uwsm app` returns through the scope**: anything that needs the
  launched app's own PID (pidfile management) must launch it
  directly, as `hypr-float.sh` does. `[repo hypr-float.sh comment]`
