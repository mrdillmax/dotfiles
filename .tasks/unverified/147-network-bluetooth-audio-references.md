# Tool docs: nmcli, bluetoothctl, audio controls references

Create reference files per the conventions in
`docs/agents/tool-docs/INDEX.md`: stamps `[version | date | source]`,
keyword-rich headings, add INDEX.md rows.

Bar: maximal verified info — man, `--help`, wiki, upstream docs,
installed version. Installed version wins on disagreement; note it.

- [x] Verify versions (`pacman -Q networkmanager bluez-utils
      pipewire pipewire-pulse playerctl`; were 1.58.1-3, 5.88-1,
      1:1.6.12-1, 2.4.1-5 on 2026-12-13).
- [x] `nmcli.md`: connection/device/radio subcommands, field output,
      editing profiles; repo usage: control-center wifi scripts,
      waybar-network.sh.
- [x] `bluetoothctl.md`: power/scan/pair/trust/connect flow,
      controller vs adapter; repo usage: control-center bt scripts.
- [x] `audio.md` (pactl + wpctl + playerctl): default sink/source,
      volume/mute, wpctl vs pactl equivalence, playerctl
      play-pause/next/prev; repo usage: volume binds and scripts.
- [x] Update INDEX.md.

---
date: 2026-12-17
commit: `none`
files: `docs/agents/tool-docs/nmcli.md docs/agents/tool-docs/bluetoothctl.md docs/agents/tool-docs/audio.md docs/agents/tool-docs/INDEX.md docs/agents/tool-docs/INVENTORY.md`
check: 1. Файли docs/agents/tool-docs/{nmcli,bluetoothctl,audio}.md існують, у INDEX.md додано 13 рядків про них. 2. Вибіркова перевірка штамів: порівняй список полів у nmcli.md з виводом помилки `nmcli -f bogus device status`; таблицю відповідності wpctl↔pactl в audio.md з `man wpctl`/`man pactl`; terminology controller/adapter у bluetoothctl.md з `man bluetoothctl`.
notes: Depends on: 085 (layout + stamp format). Created 2026-12-13 from 085 split.
  Versions verified 2026-12-17 via pacman -Q: networkmanager 1.58.1-3, bluez-utils 5.88-1, pipewire 1:1.6.12-1, pipewire-pulse 1:1.6.12-1, playerctl 2.4.1-5 — match the task's 2026-12-13 baseline.
  Field lists captured via nmcli client-side validation (no daemon needed): device status, device wifi list, connection show, general — see nmcli.md. pactl binary+man belong to libpulse 17.0+r134+g77d25a1e6-2, wpctl to wireplumber 0.5.21-1 (pacman -Qo); INVENTORY.md row 'pactl / wpctl | pipewire 1:1.6.12-1' misattributes them — fixing in this task. wpctl has no --version flag. bluetoothctl 5.88 CLI says 'controller', D-Bus API still org.bluez.Adapter1 (man + bluez client/main.c, terminology since >=5.40). Found, not fixing: waybar pulseaudio#output has no on-scroll binds (only #input does) despite the config comment 'scrolling changes it'.
  Done 2026-12-17: created nmcli.md, bluetoothctl.md, audio.md per 085 conventions (stamp [version | date | source], keyword-rich headings, INDEX rows). Sources: host man pages (nmcli(1), bluetoothctl(1)+submenu pages, pactl(1) from libpulse pkg, wpctl(1) from wireplumber pkg, playerctl(1)); nmcli field lists via client-side invalid-field validation (no daemon); upstream sources for claims man pages lack: bluez client/main.c (controller terminology since >=5.40, 'Device %s %s' output), doc/org.bluez.{Adapter,Device}.rst + src/device.c (show properties, trust auto-connect), NetworkManager src/nmcli/general.c (radio enabled/disabled strings) + NEWS 1.34 (device up|down aliases), SwayOSD src/actions/mpris.rs (--playerctl accepts prev|previous). Fixed INVENTORY pactl/wpctl row (ownership: libpulse 17.0+r134+g77d25a1e6-2 / wireplumber 0.5.21-1, not pipewire) + re-verification note. Docs-only, docs/agents/ git-ignored -> no commit. Checks: make lint ok; tests/check-task-files.sh 13 passed. Found, not fixed: waybar pulseaudio#output lacks on-scroll binds though the group comment says 'scrolling changes it' (recorded in audio.md Repo usage). Task said 'playerctl play-pause/next/prev': real playerctl command is 'previous' (no prev alias); swayosd-client --playerctl takes both — documented in audio.md.
