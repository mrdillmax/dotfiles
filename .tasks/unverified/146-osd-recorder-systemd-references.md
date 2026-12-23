# Tool docs: swayosd, wf-recorder, systemd references

Create three files per the conventions in
`docs/agents/tool-docs/INDEX.md`: stamps `[version | date | source]`,
keyword-rich headings, add INDEX.md rows.

Bar: maximal verified info — man, `--help`, wiki, upstream docs,
installed version. Installed version wins on disagreement; note it.

- [x] Verify versions (`pacman -Q swayosd wf-recorder systemd`; were
      0.3.2-2, 0.6.0-2, 262 on 2026-12-13); collect sources: man
      pages, `--help`, upstream docs.
- [x] `swayosd.md`: swayosd-server/client, style.css, dbus interface;
      repo usage `modules/osd/` (osd.lua, style.css,
      swayosd-server.service).
- [x] `wf-recorder.md`: recording options (output, audio, region via
      slurp), signals; repo usage `modules/recorder/` (record.sh,
      recorder.lua).
- [x] `systemd.md`: user services (`systemctl --user`), unit files,
      timers, journalctl basics; repo usage: battery-alert.service,
      udiskie.service, swayosd-server.service.
- [x] Update INDEX.md.

---
date: 2026-12-17
commit: `none`
files: `docs/agents/tool-docs/swayosd.md docs/agents/tool-docs/wf-recorder.md docs/agents/tool-docs/systemd.md docs/agents/tool-docs/INDEX.md docs/agents/tool-docs/INVENTORY.md personal/todo/161-brightness-adjust-osd-progress-flag.md`
check: 1) docs/agents/tool-docs/ містить swayosd.md, wf-recorder.md, systemd.md; у заголовку кожного вказано встановлену версію (swayosd 0.3.2-2, wf-recorder 0.6.0-3, systemd 262.2-1) та дату перевірки 2026-12-17; 2) INDEX.md має рядки для всіх трьох файлів; 3) personal/todo/161-brightness-adjust-osd-progress-flag.md існує (баг --progress, знайдений під час перевірки); 4) spot-check: swayosd.md має секцію D-Bus interface (org.erikreider.swayosd-server), wf-recorder.md — Signals (SIGTERM/SIGINT/SIGHUP), systemd.md — Timer basics + таблицю трьох юнітів репо
notes: Depends on: 085 (layout + stamp format). Created 2026-12-13 from 085 split.
  2026-12-17 start (autonomous). Baseline: versions via pacman -Q — swayosd
  0.3.2-2 (matches task expectation), wf-recorder 0.6.0-3 (task said 0.6.0-2,
  package moved to -3), systemd 262.2-1 (task said "262"; pacman full version
  262.2-1). docs/agents/ is git-ignored (git check-ignore confirmed) ->
  empty diff expected, commit: none, review subagents skipped per workflow
  (same as 085). Conventions from 085 + INDEX.md: [version | date | source]
  stamps, header with tool+version+verification date, source list in trust
  order, keyword-rich headings, repo-usage section, disagreements noted.
  2026-12-17 sources gathered (all verified 2026-12-17, ai-box):
  - swayosd 0.3.2-2: no man pages (man swayosd-server/client MISSING),
    no wiki (raw.githubusercontent wiki 404). Sources: swayosd-client
    --help + swayosd-server --help (ran OK in sandbox), upstream tag
    v0.3.2 raw sources (src/client/main.rs, src/server/main.rs,
    src/server/utils.rs, src/config/user.rs, src/config.rs,
    src/argtypes.rs — D-Bus wire names CAPSLOCK/SINK-VOLUME-RAISE/...),
    README (github.com/ErikReider/SwayOSD via pacman -Si URL), host
    package files (pacman -Ql: /etc/xdg/swayosd/{config,backend}.toml +
    style.css, dbus-1 system-services/system.d, polkit, udev
    99-swayosd.rules, swayosd-libinput-backend.service).
    Key: client->server = session bus org.erikreider.swayosd-server
    @ /org/erikreider/swayosd iface org.erikreider.swayosd
    handle_action(str,str,[(str,str)])->bool; system-bus
    org.erikreider.swayosd = libinput backend (root, Type=dbus,
    polkit auth_admin). CSS: system /etc/xdg/swayosd/style.css
    PRIORITY_APPLICATION, user ~/.config/swayosd/style.css
    PRIORITY_USER (wins). config.toml search: ~/.config first, then
    system_config_dirs. utils.rs system-CSS fallback typo:
    /usr/local/etc/xdg/swaync/style.css (dead on Arch, "swaync" is
    another project). Volume step default 5 (VOLUME_CHANGE_DELTA),
    brightness step 5. Client exit 1 when server absent.
  - wf-recorder 0.6.0-3 (task said 0.6.0-2; same upstream 0.6.0,
    pkgrel moved): man wf-recorder(1) host (Mdocdate 2022-07-30),
    --help ran, README /usr/share/doc/wf-recorder/README.md (=upstream
    v0.6.0), source ammen99/wf-recorder v0.6.0 src/main.cpp:
    GRACEFUL_TERMINATION_SIGNALS = SIGTERM/SIGINT/SIGHUP (main.cpp:39,
    signal() at :1381), handler sets exit_main_loop; writer thread
    blocks them (pthread_sigmask :617-625) and finalizes (releases
    AudioReader, frame_writer=nullptr -> muxer trailer) before exit.
    Default codec libx264 (README meson default_codec); no -f ->
    recording.mp4 in cwd; -o = monitor output (NOT a dir), multiple
    outputs -> prompt; default VFR w/ damage control, -r forces CFR.
  - systemd 262.2-1 (task said "262"): man systemctl(1) (--user =
    calling user's manager; enable creates symlinks + reloads config,
    does NOT start; --now starts), systemd.unit(5) (user unit search
    paths order; WantedBy in [Install]; PartOf stop/restart
    propagation; ConditionEnvironment; StartLimitIntervalSec=0
    disables rate limiting; %h = manager instance's user home, system
    manager -> /root), systemd.service(5) (Type simple default;
    Restart values; on-failure semantics; Type=dbus -> dbus.socket
    deps), systemd.timer(5) (OnCalendar acquires After=
    time-set/time-sync.target; Persistent OnCalendar-only, default
    false; AccuracySec), journalctl(1) (-u w/ --user -> --user-unit;
    --user-unit matches _SYSTEMD_USER_UNIT=+_UID=; --vacuum-time
    needs root).
  - Repo usage facts: units stowed via modules/<m>/.config/systemd/
    user/; lib/services.sh enable_services (user_unit_exists via
    list-unit-files + path check, daemon-reload, TUI checklist,
    enable --now); lib/install.sh:431-442 cleanup + daemon-reload;
    lib/uninstall.sh:232-273 disable --now + reload; control-center
    service_toggle (is-enabled = state), osd_toggle (service + bind
    guard state file); waybar-units.sh (--failed system+user);
    fish config.fish:80 + control-center:2866 sudo journalctl
    --vacuum-time=2d; lock-screen/lid-handler/powermenu systemctl
    suspend/poweroff/reboot; powermenu systemd-run. NO .timer files
    in repo (find modules lib -> empty). Repo does NOT enable
    swayosd-libinput-backend (grep empty) — explicit binds in osd.lua.
    matugen config.toml.in:88 generates ~/.config/waybar/colors.css;
    osd style.css @import "../waybar/colors.css". record.sh passes
    -g/-f/-c libx264/-p crf=23/-r FPS/--no-damage/[--no-dmabuf]/-a dev;
    -o branch in recorder_args is never triggered (start() leaves
    output=""; monitor/window modes resolve geometry into -g).
  2026-12-17 BUG FOUND (not task scope, recorded per step 4):
  modules/hypr/.local/bin/brightness-adjust.sh:45-48 calls
  `swayosd-client ... --progress "$next"` — `--progress` does not exist
  in swayosd 0.3.2 (verified: clap exits 2 "unexpected argument
  '--progress' found"; correct flag is --custom-progress 0.0-1.0).
  Output is swallowed (>/dev/null 2>&1 || true) -> brightness OSD never
  shows. tests/brightness.sh has no swayosd/OSD coverage (grep). No
  existing task covers it (grep personal/ for brightness-adjust: only
  126, different scope). Created personal/todo/161-brightness-adjust-osd-progress-flag.md.
  Not fixed here: docs task ships docs only.
  2026-12-17 done: три файли + 11 рядків INDEX + pointer/версії в INVENTORY. Checks: make lint ok; ./tests/run.sh 75 files, 1154 passed, 0 failed. Git diff порожній (усі зміни в git-ignored docs/agents/ + personal/; єдиний tracked change — попередня правка користувача dolphinrc, не чіпав) -> review subagents пропущені per workflow (як 085). Self-verification: swayosd — усе з v0.3.2 source (client/server main.rs, application.rs defaults 100/0.85/1000/5/false, utils.rs, argtypes.rs wire names) + --help (запущені) + host package files + рантайм (exit 1 без сервера, --progress exit 2); wf-recorder — v0.6.0 source (main.cpp:39/736/1381 сигнали, 617-625 sigmask, 726-733 фіналізація; audio.cpp backends pulse/pipewire; meson defaults libx264/aac/48000) + man + help + README (diff з upstream v0.6.0: identical); systemd — host man 262.2-1 (systemctl/unit/service/timer/journalctl) + repo greps з перечитаними номерами рядків. Версійний дрейф зазначено в заголовках: wf-recorder 0.6.0-2->0.6.0-3, systemd 262->262.2-1. Баг --progress -> todo 161. Скіли: writing-for-agents.
