# Hyprland helpers: awww, hyprpolkitagent, per-window-layout, hyprshutdown, hyprsysteminfo, kbuildsycoca6, kopia reference

Cluster file covering the Hypr-ecosystem daemons and helpers the repo
autostarts or invokes. Verified 2026-12-17/18 against the installed
versions: **awww 0.12.1-1**, **hyprpolkitagent 0.2.0-5**, **hyprland-per-window-layout
2.17-1**, **hyprshutdown 0.1.2-5**, **hyprsysteminfo 0.2.0-1**, **kconfig
(kbuildsycoca6) 6.33.0-1**, **kopia-bin/kopia-ui-bin 0.23.1-1**
(`pacman -Q`; the INVENTORY kconfig row said 6.32.0-1 — drift fixed).

Sources, by trust order when they disagree:

- **man**: `man awww(1)` (2026-05-23), `man kbuildsycoca6(8)` (KDE
  Frameworks 5.15 era — old, shipped by the package; Ukrainian locale
  dump), dumped 2026-12-17.
- **help**: `awww --help`, `awww help img`, `awww-daemon --help`,
  `hyprshutdown -h`, `kbuildsycoca6 --help`, run 2026-12-17/18.
  `hyprpolkitagent`, `hyprsysteminfo`, `kopia-ui` are not on PATH and
  their probes failed (see per-tool notes); `hyprland-per-window-layout`
  is a daemon without `--help`.
- **upstream readme**: hyprwm/hyprpolkitagent, hyprwm/hyprshutdown,
  hyprwm/hyprsysteminfo, coffebar/hyprland-per-window-layout, fetched
  2026-12-18; kopia facts from `pacman -Qi/-Ql` + kopia.io docs.
- **repo**: `modules/autostart/.local/bin/autostart.sh` (DEFAULTS +
  migrate_entries), `modules/theme-menu/.local/bin/theme-menu.sh`,
  `modules/rofi/.local/bin/powermenu.sh`,
  `modules/control-center/.local/bin/dotfiles-control-center`,
  `modules/uwsm/env.common`, `lib/desktop.sh`,
  `modules/hypr/.config/hypr/hyprland.lua`, commit `5b8cf48`.

Stamp format: `[version | date | source]`, see `INDEX.md`. Stamps name the
tool they belong to, e.g. `[awww help img | 0.12.1-1 | 2026-12-18]`.

## awww — Wayland wallpaper daemon

- Wallpaper manager: controls `awww-daemon` at runtime; supports animated
  gifs and different images per monitor. **Requires a layer-shell
  compositor** (Hyprland qualifies). `[awww man DESCRIPTION | 0.12.1-1 |
  2026-12-17]`
- Commands (installed help): `clear` (fill outputs with a color),
  `restore` (last displayed image), `clear-cache`, `img` (send an image to
  the daemon), `toggle`, `pause`, `unpause`, `kill`, `query` (output names
  + dimensions), `help`. The 2026-05-23 man page lacks toggle/pause/
  unpause — the installed 0.12.1 has them; installed wins.
  `[awww help vs man | 0.12.1-1 | 2026-12-18]`
- `awww img <IMAGE>`: IMAGE is a path or a hex color code (`0x...`); `-`
  reads from stdin. Options: `-a/--all` (every daemon namespace),
  `-o/--outputs` (comma-separated; default: all outputs), `-n/--namespace`
  (namespace = `awww-daemon` + your value, must match
  `awww-daemon --namespace`), `--resize no|crop|fit|stretch` (default
  **crop**), `--no-resize` (= `--resize=no`: centered, padded with
  `--fill-color`, default `000000ff`), `--crop-gravity` (9 anchors, crop
  only), `-f/--filter Nearest|Bilinear|CatmullRom|Mitchell|Lanczos3`.
  `[awww help img | 0.12.1-1 | 2026-12-18]`
- `awww-daemon` options: `-f/--format argb|abgr|rgb|bgr` (default argb;
  3-channel formats use ~3/4 the memory of 4-channel), `-l/--layer
  background|bottom` (default background; top/overlay rejected),
  `-n/--namespace` (appended to `awww-daemon`, affects the socket name).
  `[awww-daemon --help | 0.12.1-1 | 2026-12-18]`
- Files: socket `${XDG_RUNTIME_DIR}/${WAYLAND_DISPLAY}-awww-daemon.<ns>.socket`
  (fallback `/tmp/awww/`); cache `$XDG_CACHE_HOME/awww` (or `~/.cache/awww`)
  — used to restore the wallpaper when a monitor is (re)connected or
  turned on. `[awww man FILES]`
- Repo: autostart entry `awww-daemon|uwsm app -- awww-daemon`;
  `theme-menu.sh` applies the rendered wallpaper: `awww img "$primary"
  --outputs "$ARG_OUTPUT"` (per-output) or `awww img "$image"` (all),
  warns when awww is missing, dry-run prints the command. No daemon
  options are passed (defaults). `[repo autostart.sh:33;
  theme-menu.sh:239-265]`

## hyprpolkitagent — polkit authentication agent

- Simple polkit authentication agent for Hyprland. Pacman description:
  "written in QT/QML"; the upstream README (newer) says C++ with
  hyprtoolkit (the Qt Quick-based Hypr toolkit) — same stack, two wordings.
  `[pacman -Qi; upstream README | 0.2.0-5 | 2026-12-18]`
- Config: `~/.config/hyprpolkitagent/hyprpolkitagent.conf` (hyprlang
  syntax; only the `general` section exists). Defaults:
  `password_field_width = 340`, `window_width = 520`, `window_height =
  440`, `show_details = true` (action/command panel toggle),
  `allow_empty_password` set to false (true when PAM falls through to
  another method, e.g. howdy face recognition). Optional file; missing
  keys fall back to defaults; changes apply at next agent start.
  Theming (colors, rounding, fonts) comes from the hyprtoolkit palette
  (`~/.config/hypr/hyprtoolkit.conf`), no restart needed.
  `[upstream README Configuration/Theming | 0.2.0-5 | 2026-12-18]`
- Repo ships no config — defaults apply. The binary is **not on PATH**:
  it lives at `/usr/lib/hyprpolkitagent/hyprpolkitagent` (sandbox probe
  2026-12-17: "No such file or directory" for the bare name), which is
  why the autostart entry uses the full path. The entry also forces
  `env QT_QUICK_BACKEND=software`: the agent needs software rendering on
  GPU-less VMs, where Qt Quick otherwise crashes creating a GBM buffer;
  `migrate_entries()` (autostart.sh:312-321) rewrites the old
  no-env command once for existing installs. `[repo autostart.sh:34,311-321]`

## hyprland-per-window-layout — per-window keyboard layout

- Rust daemon: each Hyprland window remembers its own keyboard layout
  (zero-configuration, lightweight). **Requires at least 2 keyboard
  layouts in the Hyprland config.** Optional per-application default
  layouts via its `configuration.md`. `[upstream README | 2.17-1 |
  2026-12-18]`
- No CLI: it is a daemon — no `--help`; a second instance prints
  `Another instance is running.` (observed in the sandbox 2026-12-17).
  `[sandbox probe]`
- Repo: autostart entry `per-window-layout|uwsm app --
  hyprland-per-window-layout`; `hyprland.lua:102` sets
  `kb_layout = "us,ua"` (satisfies the two-layout requirement). No
  per-app config shipped. `[repo autostart.sh:38; hyprland.lua:102]`

## hyprshutdown — graceful Hyprland shutdown

- Closes all apps, then exits Hyprland, so apps do not die unexpectedly.
  It does **not** shut down the system — only Hyprland — and works only
  on Hyprland (Hyprland IPC). `[upstream README | 0.1.2-5 | 2026-12-18]`
- Flags (v0.1.2 help screen): `--dry-run` (UI only, no app exit),
  `--no-exit` (do not exit Hyprland once apps close), `--top-label/-t`
  (top text, default "Shutting down..."), `--post-cmd/-p` (command run
  after all apps **and** Hyprland have shut down), `--verbose`,
  `--no-fork` (foreground, no daemonizing), `--vt` (switch to VT N after
  Hyprland exits — fixes NVIDIA+SDDM black screen), `--help/-h`.
  `[hyprshutdown -h | 0.1.2-5 | 2026-12-17]`
- Repo: `powermenu.sh` `run_hyprshutdown` runs
  `hyprshutdown --no-fork --post-cmd "systemctl poweroff|reboot"` —
  `--post-cmd` does the actual system power state after Hyprland exits;
  `--no-fork` keeps it attached to the launcher so it cannot leave a
  stray window. Wrapped in `systemd-run --user --scope --quiet` when the
  `wayland-wm@*` user unit is active. Without hyprinstalled it falls back
  to plain `systemctl poweroff/reboot`; logout goes through `uwsm stop`.
  `[repo powermenu.sh:45-77]`

## hyprsysteminfo — system info window (broken on this host)

- Tiny hyprtoolkit (Qt6/QML) app to display information about the running
  system or copy diagnostics data, without a terminal. A graphical logo
  appears only when `/etc/os-release` has a `LOGO` line.
  `[upstream README | 0.2.0-1 | 2026-12-18]`
- **Broken on this host**: the binary fails with
  `error while loading shared libraries: libhyprtoolkit.so.7: cannot open
  shared object file` — hyprsysteminfo 0.2.0-1 was built against
  hyprtoolkit `.so.7`, but the host has hyprtoolkit 0.8.0-1 providing
  `.so.8` (soname bump vs the package build). Verified via ldd + run in
  the sandbox 2026-12-17 (task notes). `[sandbox probe; task notes]`
- Repo: `modules/hyprtools` (OPTIONAL=1, "Hypr ecosystem apps for manual
  use"). Control-center launches it when `have hyprsysteminfo`
  (`dotfiles-control-center:499-503`) — but `have` is `command -v`, so
  the broken binary passes the check and the launch fails silently.
  `[repo grep hyprsysteminfo]`

## kbuildsycoca6 — KService cache rebuild

- Rebuilds the binary sycoca cache KService uses to find applications,
  programs, and services from `.desktop` files and MIME `.xml` types.
  Normally KService launches it automatically when cached files change;
  manual runs are rarely needed. `[kbuildsycoca6 man DESCRIPTION |
  kconfig 6.33.0-1 | 2026-12-17]`
- Options: `--noincremental` (start from an empty cache instead of
  updating the existing one; ignored with `--global`), `--global` (ignore
  user files in XDG_DATA_HOME — man only, absent from the installed
  `--help`), `--menutest` (check menu-DB creatability, build nothing),
  `--testmode`, `--track <menu-id>` (diagnostics), `--desktopfile`.
  Cache file: `ksycoca6_[lang]_[sha1-of-dirs]` in XDG_CACHE_HOME.
  `[kbuildsycoca6 man/help | 2026-12-17]`
- **XDG_MENU_PREFIX decides which menu gets indexed**: kbuildsycoca6
  indexes the menu named by `XDG_MENU_PREFIX`; archlinux-xdg-menu ships
  `arch-applications.menu`, so a plain run misses every entry and KDE
  apps like Dolphin find no applications in "Open with". uwsm's
  prepare-env.sh exports `XDG_MENU_PREFIX=<wm>-` (`hyprland-` here, for
  a menu that does not exist) before sourcing the env file, so the repo
  exports `XDG_MENU_PREFIX=arch-` in `env.common` to win in the session.
  `[commit 5b8cf48; modules/uwsm/env.common:22-28]`
- Repo: autostart entry `kbuildsycoca|uwsm app -- kbuildsycoca6
  --noincremental` (inherits the session env); install-time refresh
  `lib/desktop.sh` `refresh_desktop_database` runs
  `XDG_MENU_PREFIX=arch- kbuildsycoca6 --noincremental`; both pinned in
  `tests/desktop.sh`. `[repo autostart.sh:39; lib/desktop.sh; commit
  5b8cf48]`

## kopia / KopiaUI — backup tool + Electron GUI

- kopia: cross-platform backup tool with encryption, deduplication,
  compression, and cloud support (`pacman -Qi`, kopia-bin/kopia-ui-bin
  0.23.1-1). KopiaUI is its Electron GUI: the kopia-ui-bin package
  installs the Electron runtime under `/opt/KopiaUI/` (verified
  `pacman -Ql`: chrome-sandbox, chrome_100_percent.pak, icudtl.dat...),
  binary at `/opt/KopiaUI/kopia-ui`, **not on PATH** (sandbox probe
  2026-12-17: bare `kopia-ui` not found). `[pacman -Qi/-Ql | 0.23.1-1 |
  2026-12-18]`
- Repo: catalog rows only (default: yes — installed by `--all`); the
  single repo reference is the autostart entry `kopia-ui|uwsm app --
  /opt/KopiaUI/kopia-ui`. No repo config for a kopia repository — the
  user connects repositories through the GUI. `[packages/catalog.tsv:36-37;
  autostart.sh:40; repo grep kopia]`
