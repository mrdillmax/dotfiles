# Tool docs index

Local, agent-consumable reference for every tool this repo configures or
invokes. Read this before fetching a wiki or man page for a tool listed
here: the files carry the same facts, already verified against the
installed version, with sources stamped.

## How to search

- Flat layout, one tool per file: `<tool>.md` (hyphenated for compounds).
- Grep the whole directory: `grep -rn "<keyword>" docs/agents/tool-docs/`.
  Headings carry option names, function names, and error strings on
  purpose.
- `INVENTORY.md` answers "does this tool exist here, where is its
  config, what version is installed"; per-file docs answer "what does
  this option/API/error actually mean".

## Stamp format

Every non-obvious fact carries a stamp: `[version | date | source]`.

- `version`: installed package version (`pacman -Q <pkg>`), e.g.
  `0.57.2-4`.
- `date`: date the fact was verified.
- `source`: exact origin — wiki URL, `man <tool>(<section>)`,
  `<tool> --help` output, stub/source file path, or a task note with a
  commit.

File header states the tool, version, and verification date. A fact
whose stamp is missing or older than the installed version is a drift
signal: re-verify before trusting it.

## Rules for new files

- One tool per file; keyword-rich headings.
- Every fact stamped; when wiki/man and the installed version disagree,
  the installed version wins and the disagreement is noted.
- Fetch a GitHub wiki through its raw URL
  (`raw.githubusercontent.com/wiki/<owner>/<repo>/<Page>.md`), and check
  whether the wiki is auto-generated from man sources first: when it is,
  the installed man is the authority and the wiki only flags master drift.
- Add a row to the index below when the file lands.

## Index

| Want to know | File |
|---|---|
| What tools exist, versions, where config lives | `INVENTORY.md` |
| Hyprland config options used by the repo, semantics, gotchas | `hyprland.md` |
| Hyprland Lua API (`hl.window_rule`, `hl.dsp.*`, `hl.env`, events, window fields) | `hyprland.md` |
| `hyprctl` subcommands, `eval` vs `repl`, `getoption` | `hyprland.md` |
| `hyprctl monitors -j` JSON fields for stub fixtures, `all` includes disabled, refreshRate/scale spellings, @tsv backslash caveat | `hyprland.md` |
| Headless / second instance: `AQ_NO_KMS_REQUIREMENT`, backend order, instance dir/sockets, `configerrors` Lua gate | `hyprland.md` |
| Window rule order, regex syntax, fullscreen state enum, css gap data | `hyprland.md` |
| Known Hyprland upstream bugs (SEGV #16291, positional gaps #14510) | `hyprland.md` |
| hyprlock config lookup, general/auth options, widgets (background, input-field, label), variable substitution (`$TIME`/`$LAYOUT`/`cmd[update:]`), SIGUSR1/SIGUSR2, `--grace`, no-config exits | `hyprlock.md` |
| hyprlock repo usage: lock-screen.sh wrapper, matugen template pipeline, greeter session lock | `hyprlock.md` |
| hypridle general commands (lock_cmd..after_sleep_cmd), inhibit_sleep modes 0-3, listeners (timeout, on-timeout/on-resume, condition_cmd/condition_retry), source=, config required | `hypridle.md` |
| hypridle repo usage: idle-tune.sh battery/AC profiles, idle-dim.sh, service-first start, no SIGUSR1 reload in 0.1.8 | `hypridle.md` |
| hyprsunset CLI flags, profile config (time/temperature/gamma/identity), hyprctl IPC incl. getters (temperature/gamma/identity get/reset/profile), socket path, no on-switch in 0.4.0 | `hyprsunset.md` |
| hyprsunset repo usage: nightlight.sh state/schedule/watcher, daemon start races, control-center integration | `hyprsunset.md` |
| Waybar CLI, bar keys (`layer`, `exclusive`, `include`), groups, drawers, states, signals/reload, no IPC server | `waybar.md` |
| `hyprland/workspaces` taskbar mode (`workspace-taskbar.*`, `on-click-window`), window-rewrite, `hyprland/window` rewrite, language, submap | `waybar.md` |
| `custom/<name>` modules: exec JSON output, `interval`/`signal` (SIGRTMIN+N), continuous scripts, repo helper scripts | `waybar.md` |
| Waybar CSS: stylesheet search order, SIGUSR2 reload, matugen `colors.css`, CSS node ids, tooltip node, font tofu gotcha | `waybar.md` |
| gamescope headless sessions, async `gamescopectl screenshot` and types, protocol gaps (no screencopy, no zxdg-output, no frames without an xdg-toplevel), ai-box guards | `gamescope.md` |
| rofi modes (`-show` drun/run/window/ssh/combi), `-dmenu` flags, exit codes, matching/sorting, drun/run/window/ssh details | `rofi.md` |
| rasi theme format: sections, element states, `@theme`/`@import`/`?import`, theme resolution order, `-theme-str`, config load order | `rofi.md` |
| rofi keybindings (`kb-*`, mouse, release `!` prefix), Wayland options, repo launcher/powermenu/control-center themes and callers | `rofi.md` |
| uwsm session lifecycle: `uwsm start`/`stop`/`check may-start`/`select`, generated `wayland-*` units, slices, automatic finalization vs `uwsm finalize` | `uwsm.md` |
| `uwsm app` slices and options, app daemon, `UWSM_*` env vars, plugins (`quirks__`, finalize/wait varnames) | `uwsm.md` |
| uwsm env files: `uwsm/env`, `env-<compositor>`, load order and precedence, `.d` fragments, repo rendering (`render_uwsm`), fish autologin gate | `uwsm.md` |
| dunst CLI flags (`-conf`, `-verbosity`, `-print`), config lookup (`dunstrc` + `dunstrc.d/*.conf` drop-ins, `/etc/dunst/dunstrc`), dunstrc format (sections, colors `#RRGGBB[AA]` quoting, time format), global options (geometry/origin/offset, icons, progress bar, mouse bindings), `format` specifiers | `dunst.md` |
| dunst rules: filter vs modifying attributes, fnmatch/POSIX/PCRE matching, `fullscreen` modes, script env (`DUNST_APP_NAME`..), urgency sections, `dunstctl rule/rules` | `dunst.md` |
| dunstify flags (app-name, urgency aliases 0/1/2, hint types, `-A name,label` actions, `--stack-tag`, legacy aliases), notify-send 0.8.9 compatibility, dunst hints (fgcolor, value, image-path, x-dunst-stack-tag) | `dunst.md` |
| dunstctl commands: `history` JSON structure (`.data[0][]`, field types), `count`, `close`/`history-pop`/`history-rm`, pause levels vs `override_pause_level`, `is-paused -e` exit code, `reload` | `dunst.md` |
| dunst repo usage: matugen-rendered dunstrc + `dunstctl reload` post_hook, autostart entry, notify_msg caller table, waybar pause toggle, rofi dunst-history.sh (mainMod+H) | `dunst.md` |
| kitty CLI flags, `-e`/`--execute` hidden ignored shim, `--class`/`--app-id` window identity, `--single-instance`/`--instance-group`, config lookup (`KITTY_CONFIG_DIRECTORY`, `/etc/xdg/kitty`), SIGUSR1/`ctrl+shift+f5` reload | `kitty.md` |
| kitty.conf option groups + defaults (fonts, cursor, scrollback, mouse, bell, window layout, tab bar, colors, marks, `include`/`globinclude`/`geninclude`, `remember_window_size`, `background_blur`/`opacity`) | `kitty.md` |
| kitty remote control: `allow_remote_control` values, `listen_on`, `remote_control_password`, `kitty @`/`kitten @` commands, `--match` fields, kitty env vars (`KITTY_WINDOW_ID`, `KITTY_PID`, `KITTY_LISTEN_ON`) | `kitty.md` |
| kitty kittens list (24), `kitty +` entry points, keyboard shortcuts (`ctrl+shift+*`) | `kitty.md` |
| kitty repo usage: stowed kitty.conf + matugen `themes/Matugen.conf` pipeline, `--class dotfiles-control-center` callers (autostart, control-center, waybar, lazydocker), hyprland float rule, TERMINAL/kdeglobals, `kitty btop` procsmng | `kitty.md` |
| fish CLI (`-c`, `-C`, `-N`, `-P`, exit status), config files run even for `fish -c`, `status is-interactive`/`is-login` gates | `fish.md` |
| fish startup order: conf.d snippets (user → /etc → vendor_conf.d), natural sort, same-name dedup (user shadows vendor), system vs user config.fish | `fish.md` |
| fish variables and scopes (universal/global/function/local, `fish_variables` SETUVAR, no appending universals in config.fish), `fish_greeting`, `fish_add_path` | `fish.md` |
| fish functions and autoloading (`$fish_function_path` order), `funced`/`funcsave` event-handler caveat, `alias` as function, `abbr` (typed-only, session-only since 3.6.0) | `fish.md` |
| fisher + `fish_plugins`: install path (`$fisher_path` default `$__fish_config_dir`), `fisher update` from file, `_install`/`_update`/`_uninstall` events, `_fisher_plugins` | `fish.md` |
| Tide config: `tide_*` universal variables, `tide configure` wizard, left/right prompt items, `_tide_init.fish` lean-preset seeding, repo `0-tide.fish` quote repair, control-center entry | `fish.md` |
| fish repo usage: autologin gate (`uwsm check may-start` + tty1, runs on every fish start), `tests/fish-autologin.sh`, `rustup.fish` shadowing system vendor snippet, `bash -lc` terminals vs `fish -c` invocations | `fish.md` |
| matugen CLI: `image`/`color`/`json` subcommands, `--type` scheme names (kebab vs PascalCase), `--mode` smart, source-color selection (`--source-color-index`/`--prefer`/`--fallback-color`), `--show-source-colors`, JSON dump/import, no watch flag | `matugen.md` |
| matugen config.toml: lookup order, `[config]` options (caching, custom_colors, syntax prefixes), `[config.wallpaper]`, `[templates.*]` keys (hooks, index, enabled, per-template type/mode, array output_path), run order | `matugen.md` |
| matugen template syntax: `{{colors...}}` roles + formats, base16, palettes, `{{mode}}` lowercase gotcha, loops/conditionals/include, filter list, escaping | `matugen.md` |
| matugen repo usage: config.toml.in render (@HOME@/@FIREFOX_PROFILE_DIR@/@OBSIDIAN_VAULT@), 23 registry entries/21 templates, post_hook app reloads, theme-menu/control-center callers, wallpaper.path + source_index state, generated-output hygiene | `matugen.md` |
| swayosd-client flags (`--output-volume`/`--input-volume` raise/lower/mute-toggle/(±)N, `--brightness`, lock keys + LED, `--playerctl`, `--custom-message`/`--custom-progress`, `-d` duration), 5% volume/brightness steps, exit 1 without server | `swayosd.md` |
| swayosd D-Bus: session bus `org.erikreider.swayosd-server` @ `/org/erikreider/swayosd`, `handle_action` wire names (SINK-VOLUME-RAISE...), flags pairs; vs system-bus libinput backend (`org.erikreider.swayosd`, polkit, Type=dbus) | `swayosd.md` |
| swayosd config.toml keys (style, top_margin 0.85, max_volume, min_brightness, duration, keyboard_backlight), search order ~/.config → /etc/xdg, style.css load order (user wins), CSS nodes (`window#osd`, progressbar/trough), matugen colors.css import, `--progress` repo bug | `swayosd.md` |
| swayosd repo usage: osd.lua binds + ENABLED=0 guard, repo-written swayosd-server.service (package ships none), control-center osd_toggle (service + bind guard) | `swayosd.md` |
| wf-recorder options: `-f` (extension=muxer), `-o`/`-L` outputs (prompt without -o), `-g` geometry + slurp, `-c`/`-p` codec (default libx264), `-r` CFR vs `-D` damage control VFR, `-d`/`--no-dmabuf`, `-F` filter, `-y` overwrite prompt, audio `-a`/`--audio-backend` pulse/pipewire, `-R` 48000 | `wf-recorder.md` |
| wf-recorder signals: SIGTERM/SIGINT/SIGHUP graceful, writer-thread finalization before exit (dead pid = complete mp4), SIGKILL loses file | `wf-recorder.md` |
| wf-recorder repo usage: record.sh modes (region slurp / monitor hyprctl+rofi / window activewindow → -g), audio system/mic/both null-sink combo, libx264rgb crf=23 rationale, dotfiles-record.d state, SUPER+ALT+R toggle | `wf-recorder.md` |
| systemd user services: `systemctl --user`, unit search paths (~/.config/systemd/user first), WantedBy [Install] symlinks, PartOf, ConditionEnvironment, StartLimitIntervalSec=0, %h specifier, enable vs start (--now), daemon-reload vs reload, is-enabled as state | `systemd.md` |
| systemd.service: Type=simple default (start lies on bad binary) vs exec/dbus/oneshot, Restart values, on-failure semantics, RestartSec default 100ms; timer basics: OnCalendar/OnBootSec/OnUnitActiveSec, AccuracySec, Persistent; journalctl: -u→--user-unit with --user, --since/-b/-n/-p/-f, --vacuum-time needs root | `systemd.md` |
| systemd repo usage: battery-alert/udiskie/swayosd-server units, enable_services lifecycle (list-unit-files check, daemon-reload, MODULES_ARG gate), unit-cleanup deselected-module pruning, control-center service_toggle, waybar --failed indicator, journalctl --vacuum-time=2d | `systemd.md` |
| nmcli command shapes (device/connection/radio/networking/general/monitor), terse `-t -f`, `--wait` defaults, `--ask`, exit codes 0-65 | `nmcli.md` |
| nmcli field lists (device status, device wifi list, connection show, general) via client-side validation; connectivity states none/portal/limited/full/unknown; wifi list 30s freshness + `--rescan` | `nmcli.md` |
| nmcli repo usage: control-center wifi page (sysfs hardware check, scan/connect/radio/status), waybar-network.sh (monitor FIFO + connectivity check) | `nmcli.md` |
| bluetoothctl: controller vs adapter terminology (CLI "controller", D-Bus org.bluez.Adapter1), command table, submenus, role scripts | `bluetoothctl.md` |
| bluetoothctl power/scan/pair/trust/connect/disconnect/remove/info/bearer semantics, agent capabilities, trust auto-connect, non-interactive mode (`--timeout`, here-docs, `--init-script`) | `bluetoothctl.md` |
| bluetoothctl repo usage: control-center bt page (sysfs hci* check, `--timeout 6 scan on`, devices/connect/power/show status) | `bluetoothctl.md` |
| Audio stack ownership: pipewire/pipewire-pulse vs wireplumber (wpctl) vs libpulse (pactl), wpctl has no --version | `audio.md` |
| wpctl commands (status/list/get-volume/set-volume/set-mute/set-default/clear-default/inspect/settings/reset), special IDs @DEFAULT_AUDIO_SINK@ vs @DEFAULT_SINK@, exit codes | `audio.md` |
| pactl commands (get/set-default-sink/source, volume formats, mute, list/info/subscribe, load-module/unload-module, @DEFAULT_MONITOR@, @NONE@) | `audio.md` |
| wpctl↔pactl equivalence table (sign position: wpctl `5%+` vs pactl `+5%`), record.sh null-sink + loopback combo pattern | `audio.md` |
| playerctl commands (`previous` — no `prev` alias), playerctld daemon, format strings/helpers | `audio.md` |
| Audio repo usage: waybar pulseaudio#output/input (wpctl mute/scroll), mpris module (playerctld, no CLI calls), osd.lua swayosd binds, control-center sound_page mixer chain | `audio.md` |
| btop config keys (color_theme, shown_boxes, proc_sorting, use_fstab), `.theme` format (`theme[...]`, gradients), SIGUSR2/ctrl+r reload, reload-crash gotcha, `--default-config`/`--themes-dir`, v1.4.7 header drift | `btop.md` |
| micro config lookup (`MICRO_CONFIG_HOME`), settings.json/bindings.json, colorscheme `color-link` format (fg,bg), `micro -options`/`-clean`, matugen colorschemes dir | `micro.md` |
| dolphinrc keys: `MenuBar=Disabled`, `ShowFullPath`, `warnAboutRisksBeforeActingAsAdmin`, `[PreviewSettings] Plugins`, `[Search] What=FileContents`, `ColorScheme=Matugen`, KConfig groups | `dolphin.md` |
| fastfetch config.jsonc (`$schema`, logo/display color maps), 16-module list, install-vs-matugen same-path overwrite, `--list-modules`, `fastfetch -c` | `fastfetch.md` |
| mpv `include=~~/` semantics, matugen OSD/subtitle colors (`osd-color`, `osd-back-color`, `osd-border-color`, `sub-color`, `sub-border-color` + aliases), no reload hook | `mpv.md` |
| Firefox `toolkit.legacyUserProfileCustomizations.stylesheets` (default false), profile discovery (lib/firefox.sh roots), chrome/userContent.css imports, matugen `--<name>`/`--<name>_rgb` vars, dropped template block | `firefox.md` |
| vesktop settings.json shape (useQuickCss, enabledThemes, themeLinks, plugins), theme folder `~/.config/vesktop/themes/`, midnight/system24 matugen templates, telegram-palette misattribution fix | `vesktop.md` |
| spicetify config-xpui.ini sections ([Setting]/[Preprocesses]/[AdditionalOptions]/[Backup] version vs with), `apply -n`/`--no-restart`, Sleek `--spice-*` + color.ini pipeline, pinned installer 2.46.7, skipped `spicetify config` | `spicetify.md` |
| psd.conf keys (USE_SUSPSYNC needs gdbus, USE_BACKUPS, BROWSERS), symlinked-profile refusal, psd.service + psd-resync timer, ramcache vmtouch warming (MemAvailable cap, `run --` wrapper) | `psd.md` |
| GTK3 settings.ini search order, Wayland settings portal (gsettings), gtk.css `window.csd` border, gtk3 post_hook `gtk-theme adw-gtk3-{{mode}}` | `gtk-theming.md` |
| GTK4/libadwaita import order (colors.css last, cascade), gtk-dark.css/assets symlinks, libadwaita ignores gtk-theme-name, .gtkrc-2.0 include/order, fonts.conf aliases + xft match | `gtk-theming.md` |
| xsettingsd conf format (tuples 0-65535, SIGHUP, search order, not installed), qt5ct/qt6ct `Matugen.colors` mechanism (dual theme keys), qt5ct/qt6ct sandbox probe gotchas (pin HOME+XDG_CONFIG_HOME, queued applySettings, `/proc/PID/maps` key check, QT_DEBUG_PLUGINS silent), kdeglobals keys, portals.conf `[preferred]`, Xcursor/XCURSOR_THEME | `gtk-theming.md` |
| grim/slurp options (no long options!), grimblast targets/env (`GRIMBLAST_EDITOR`, `SLURP_RECTS`)/exit codes/lock file, swappy config + key bindings | `screenshots.md` |
| screenshots repo usage: SUPER+S/SUPER+SHIFT+S `--freeze` binds, record.sh slurp region mode, swappy as grimblast editor | `screenshots.md` |
| wl-copy/wl-paste options, `CLIPBOARD_STATE` values, `--watch` data-control requirement, GTK3 CR LF bug | `clipboard.md` |
| cliphist subcommands (store/list/decode/delete/wipe), flags/config, 5 MB silent cap, clear-deletes-last gotcha, 0.7.0 vs upstream master gaps | `clipboard.md` |
| wl-clip-persist flags (`--clipboard regular`, reconnect-tries default 0), clipboard repo usage: autostart watchers, SUPER+V rofi history picker | `clipboard.md` |
| udiskie daemon options, config.yml (`device_config` rules, notifications), udiskie-mount/-umount, udisksctl commands + not-for-scripts warning | `storage.md` |
| ddcutil commands (detect/getvcp/setvcp), `--sleep-multiplier`, verify-default man/help disagreement, i2c group permission | `storage.md` |
| brightnessctl (not installed) operations/values, `-m` CSV field order (`id,class,curr,percent%,max`), repo brightness chain: brightness-adjust → panel-brightness → ddc-display, udiskie.service, control-center Display page | `storage.md` |
| hdparm `-B`/`-S`/`-y`/`-C` semantics, `-S` timeout encoding (241-251 are 30-minute units; 242 = 60 minutes), repo HDD power chain: udev rule → dotfiles-hdd-power → /etc/dotfiles/hdd-power.conf | `storage.md` |
| wtype virtual-keyboard options (`-M/-m/-P/-p/-k/-d/-s`), no `--help`; hyprpicker 0.4.8 options (man page stale, `-rz` freeze flags) | `input-tools.md` |
| rofimoji actions (type/copy/clipboard), typer/clipboarder/selector auto-choice, rofimoji.rc, rofi-mode limits; nwg-look flags + gsettings apply | `input-tools.md` |
| gum choose/confirm/input/style flags, lib/tui.sh fallback chain (gum→whiptail→dialog), `--selected` comma gotcha | `input-tools.md` |
| fzf options (`--height`/`--preview`/`--multi`/`--expect`), exit codes 0/1/2/130, FZF_DEFAULT_OPTS, repo terminal pickers (autostart, control-center, fish rmpkg) | `input-tools.md` |
| awww commands (img/clear/query/toggle), img options (`--outputs`/`--resize`/`--crop-gravity`), daemon options, socket/cache files | `hypr-helpers.md` |
| hyprpolkitagent conf defaults + `QT_QUICK_BACKEND=software` autostart, hyprland-per-window-layout (daemon, two-layout requirement), hyprshutdown flags (`--post-cmd`/`--no-fork`/`--vt`), hyprsysteminfo broken on host (libhyprtoolkit soname) | `hypr-helpers.md` |
| kbuildsycoca6 options, `XDG_MENU_PREFIX=arch-` requirement (Dolphin "Open with"), autostart + install-time refresh; kopia/KopiaUI Electron app + autostart entry | `hypr-helpers.md` |
| PyGObject `gi.require_version` pinning (GTK3/4 dual-toolkit failure), GLib io_add_watch/timeout_add/idle_add | `titlebar-stack.md` |
| gtk3 patterns in hypr-float-titlebar.py (RGBA visual, CSS provider, EventBox pointer events, no implicit Wayland grab) | `titlebar-stack.md` |
| gtk-layer-shell placement contract: corner anchors, unclamped margins, exclusive zone -1, set_monitor; titlebar companion lifecycle + matugen SIGUSR2 reload | `titlebar-stack.md` |
| jq flags (`-r`/`-e`/`-s`/`--arg`), exit-status codes 0/1/4, repo hyprctl/dunstctl JSON callers | `misc-tools.md` |
| syncthing commands, repo service enable + ufw 22000 ports; vmtouch `-t`/`-e`/`-q`, no help flag, ramcache warming | `misc-tools.md` |
| stow `--no-folding`/`--ignore`/ownership rules, conflict aborts-all, installer stow_module_files | `misc-tools.md` |
| yay/paru AUR helper pattern, yay 13 `--pgpfetch` ignored + `--gpgflags` keyservers, bootstrap yay-bin build | `misc-tools.md` |
