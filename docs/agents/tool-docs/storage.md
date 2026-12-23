# Storage: udiskie, udisksctl, ddcutil, brightnessctl, hdparm reference

Cluster file covering removable-media automounting, display brightness
control and ATA power management the repo invokes. Verified 2026-12-18
against the installed versions: **udiskie 2.8.2-1**, **udisks2 2.12.1-1**,
**ddcutil 3.0.2-1** (`pacman -Q`; the 2026-12-17 task run found the same),
and 2026-12-23 against **hdparm 9.65-3**. **brightnessctl is not installed on
this host** (2026-12-18) — its facts come from the upstream man page.

Sources, by trust order when they disagree:

- **man**: `man udiskie(8)` (Mdocdate 2026-11-20), `man udisksctl(1)`
  (udisks 2.12.1, November 2026), `man ddcutil(1)` (2024-01-11), dumped
  2026-12-17 in the sandbox (installed man pages); `man hdparm(8)`
  (hdparm 9.65) extracted with `zcat` from the installed man page,
  2026-12-23.
- **help**: `udiskie --help`, `udisksctl`, `ddcutil --help`, run 2026-12-17;
  `hdparm` usage (v9.65) on the live host, 2026-12-23.
- **upstream man (not installed)**: brightnessctl 1 from
  `raw.githubusercontent.com/Hummer12007/brightnessctl/master/brightnessctl.1`
  (header date 2024-11-18), fetched 2026-12-18.
- **repo**: `modules/udisks/{module.conf,.config/systemd/user/udiskie.service}`,
  `modules/hypr/.local/bin/{ddc-display.sh,panel-brightness.sh,brightness-adjust.sh}`,
  `lib/install.sh` (`ensure_i2c_group`), `modules/osd/.config/hypr/osd.lua`,
  `modules/waybar/.config/waybar/config.jsonc` + `waybar-brightness.sh`,
  `modules/idle/.local/bin/idle-dim.sh`,
  `modules/control-center/.local/bin/dotfiles-control-center` (Display page).

Stamp format: `[version | date | source]`, see `INDEX.md`. Stamps name the
tool they belong to, e.g. `[udiskie man | 2.8.2-1 | 2026-12-17]`.

## udiskie — removable media automounter

- Python udisks2 front-end; automounts removable media (CDs, flash drives)
  in a new directory under `/media` or `/run/media/USER/`, using the device
  name when possible. Optional mount notifications, a GTK tray icon, and
  user-level CLIs `udiskie-mount` / `udiskie-umount` for manual operation.
  `[udiskie man DESCRIPTION | 2.8.2-1 | 2026-12-17]`
- Daemon options: `-a/--automount` (default on), `-n/--notify` (default on),
  `-t/--tray`, `-s/--smart-tray` (auto-hides when no action available),
  `-T/--no-tray` (default), `-m/--menu flat|nested`, `--appindicator` vs
  `--no-appindicator` (default Gtk.StatusIcon), `-f/--file-manager PROGRAM`
  (default `xdg-open`, empty string disables), `--terminal PROGRAM`,
  `--password-cache MINUTES` (default off), `-p/--password-prompt COMMAND`
  (string formatted with device attributes, e.g.
  `"zenity --entry --text 'Enter password for {device_presentation}:'"`),
  `-P/--no-password-prompt`, `--event-hook COMMAND` (formatted with the
  event name + device attributes), `--no-event-hook` (default),
  `--menu-checkbox-workaround`, `--menu-update-workaround` (Wayland menu
  workaround). `[udiskie man OPTIONS; help | 2.8.2-1 | 2026-12-17]`
- Deprecated: `--notify-command` renamed to `--event-hook`.
  `[udiskie help DEPRECATED]`
- Config: `~/.config/udiskie/config.yml` (YAML; an equivalent
  `config.json` works without PyYAML; `-c FILE` / `-C --no-config`). Top
  keys: `program_options` (CLI defaults), `device_config` (rule list —
  filters like `id_type`/`id_uuid`/`device_file` with actions `ignore`,
  `automount`, `options`, `keyfile`, `skip`; user rules are prepended to
  the builtin ones, so a catch-all rule overwrites the defaults),
  `notifications` (per-event timeout: positive seconds, `false` disables,
  `-1` = libnotify default; events `device_mounted`, `device_added`,
  `device_removed`, `device_unlocked`, `device_locked`, `job_failed`),
  `quickmenu_actions`, `notification_actions`, `icon_names`. All keys
  optional. `[udiskie man CONFIGURATION | 2.8.2-1 | 2026-12-17]`
- Device attributes usable in filters/hooks/format strings: `is_drive`,
  `is_block`, `is_filesystem`, `is_luks`, `device_file`,
  `device_presentation`, `id_type` (e.g. `ext4`, `crypto_LUKS`), `id_uuid`,
  `id_label`, `is_mounted`, `mount_paths`, `is_external`, `drive_model`,
  `drive_vendor`, `ui_label`, and more (full list in the man page).
  `[udiskie man DEVICE ATTRIBUTES]`
- `udiskie-mount`: `-a/--all`, `-r/--recursive` (mount cleartext LUKS
  partitions after unlock; default in the daemon), `-o OPTIONS`.
  `udiskie-umount`: `-a/--all`, `-d/--detach` (power down the port),
  `-e/--eject`, `-f/--force` (recursive unmount), `-l/--lock` (default:
  lock the device after unmounting). `[udiskie man MOUNT/UNMOUNT OPTIONS]`
- Repo ships no udiskie config — the defaults apply. The tray icon has a
  host: waybar's right bar includes a `tray` module; if the Gtk.StatusIcon
  ever fails to show, the man documents `--appindicator` as the fallback.
  `[repo grep udiskie modules/; waybar config.jsonc:40,321]`

## udisksctl — udisks2 command line

- CLI over the `udisksd(8)` daemon. Intended for **unprivileged** users
  (polkit authorization), and the man states it is **not intended for
  scripts** — options/commands may change incompatibly even in maintenance
  releases. `[udisksctl man AUDIENCE | udisks2 2.12.1-1 | 2026-12-17]`
- Commands: `status`, `info`, `mount`, `unmount`, `unlock`, `lock`,
  `loop-setup`, `loop-delete`, `power-off`, `smart-simulate`,
  `drive-set-standby`, `monitor`, `dump`, `help`. Ships bash completion.
  `[udisksctl man COMMANDS; help]`
- Device specification: `-b/--block-device /dev/sdX`,
  `-p/--object-path` (UDisks internal path without the
  `/org/freedesktop/UDisks2` prefix, e.g. `block_devices/sda`),
  `-d/--drive NAME` (info only). `--no-user-interaction` everywhere
  suppresses polkit dialogs. `[udisksctl man DEVICE SPECIFICATION]`
- `mount` mounts under `/run/media/...` and **prints the mount point to
  stdout**; `-t/--filesystem-type` overrides autodetection; `-o/--options`
  only accepts safe options (suid/dev-style requests are rejected).
  `[udisksctl man mount]`
- `unmount -f` is a lazy unmount. `unlock` asks for the passphrase on the
  controlling terminal and prints the cleartext device; `--key-file PATH`
  reads it from a file. `lock` works only on cleartext devices.
  `[udisksctl man unmount/unlock/lock]`
- `power-off` flushes caches then deconfigures the USB device and disables
  the upstream hub port; multi-LUN devices (4-in-1 card readers) may lose
  sibling drives — few guarantees. `[udisksctl man power-off]`
- `drive-set-standby -t VALUE` persists an ATA standby timeout in
  `/etc/udisks2/IDENTIFIER.conf`, applied on every connect; the 0-255
  encoding matches `hdparm -S`. `[udisksctl man drive-set-standby]`
- Repo: **no callers** — automounting is udiskie's job; udisksctl is for
  manual use (the INVENTORY "disk scripts" label was wrong, fixed 2026-12-18).
  `[repo grep udisksctl modules/ lib/ tests/]`

## ddcutil — DDC/CI monitor control

- Queries and changes monitor settings (the OSD-equivalent knobs) over the
  MCCS command set via DDC/CI on I2C; the video driver exposes the bus as
  `/dev/i2c-n`. USB monitors meeting the USB Monitor Control Class
  specification also work. Each VCP (Virtual Control Panel) feature is one
  byte; **0x10 is brightness**. `[ddcutil man DESCRIPTION | 3.0.2-1 |
  2026-12-17]`
- **No laptop panel support**: internal monitors do not implement DDC/CI.
  `[ddcutil man RESTRICTIONS]`
- Commands — primary: `detect`, `vcpinfo [code|group]`, `capabilities`,
  `getvcp [code|group]...`, `setvcp code [+|-] value` (relative `+`/`-`
  must be blank-surrounded); secondary: `dumpvcp`/`loadvcp` (color-profile
  VCP save/restore, files under `$HOME/.local/share/ddcutil` when unnamed),
  `scs` (Save Current Settings — a few monitors need it for setvcp to
  stick), `chkusbmon`, `discard all|capabilities|dsa cache[s]`,
  `traceable-functions`, `noop`; diagnostics: `environment`, `usbenv`,
  `probe`, `interrogate`. `[ddcutil man COMMANDS]`
- Feature codes: 2-char hex with or without `0x` (`10`, `0x10`). Groups
  `ALL|KNOWN`, `COLOR`, `PROFILE`, `SCAN` (all codes 0x00..0xff minus
  write-only), abbreviable to 3 chars, case-insensitive. New values are
  decimal 0..255 (two-byte x00..xffff on some monitors).
  `[ddcutil man COMMAND ARGUMENTS]`
- Monitor selection (default: first detected monitor): `-d/--display N`
  (logical number from 1), `-b/--bus`, `--hiddev N`, `-u/--usb
  busnum.devicenum`, `-g/--mfg ABC`, `-l/--model`, `-n/--sn`, `-e/--edid`.
  `[ddcutil man OPTIONS]`
- Execution tuning: `--sleep-multiplier N` scales the DDC/CI spec waits
  (well-behaved monitors accept < 1.0), `--enable-dynamic-sleep` (default;
  adjusts the multiplier across invocations), `--min-dynamic-multiplier`,
  `--enable-capabilities-cache` (default), `--skip-ddc-checks`,
  `--maxtries`, `--mccs 2.1`, `--noconfig`. `[ddcutil man OPTIONS]`
- Behavior: `--use-file-io` vs `--use-ioctl-io` (default ioctl; the Nvidia
  proprietary driver can fail ioctl and ddcutil falls back to file IO),
  `--enable-cross-instance-locks` (default), `--enable-udf` (default),
  `--enable-usb` (default **off**), `--ignore-bus/--ignore-mmid/
  --ignore-usb-vid-pid/--ignore-hiddev`, `--i2c-source-addr` (unlocks some
  LG control functions), `--edid-read-size 128|256` (default 256),
  `--force-slave-address` (file-io only), `--permit-unknown-feature`.
  `[ddcutil man OPTIONS]`
- Exit: 0 success, 1 failure; requesting help counts as success.
  `[ddcutil man DIAGNOSTICS]`
- **Verify default disagreement**: the man page (dated 2024-01-11) says
  `--noverify` is the default; the installed 3.0.2-1 `--help` says
  `--verify` is the default. The installed binary wins: **verify is on by
  default** in 3.0.2-1. `[help | 3.0.2-1 | 2026-12-17 vs man 2024-01-11]`
- Permissions: `/dev/i2c-*` is `root:i2c`; `lib/install.sh:492`
  `ensure_i2c_group` adds the user to the `i2c` group (idempotent, re-login
  needed). Without it every ddcutil call fails with a permission error.
  `[repo lib/install.sh:489-510; ddc-display.sh header]`

## brightnessctl — panel backlight (not installed)

- Not installed on this host (2026-12-18); the desktop brightness path is
  DDC/CI (above). The laptop path stays guarded in the repo scripts.
- Operations: `info`/`i`, `get`/`g`, `max`/`m`, `set`/`s VALUE`. Set
  values: absolute (`500`, `50%`) or delta (`+10`, `50-`, `50%-`, `+10%`).
  `[upstream man brightnessctl.1 | not installed | 2026-12-18]`
- Options: `-l/--list`, `-m/--machine-readable`, `-P/--percentage` (get as
  percent), `-q/--quiet`, `-p/--pretend` (no writes), `-n/--min-value`
  (delta floor, default 1), `-e/--exponent K` (percent curve, default 4:
  `% = value^K * MAX * 100^-K`), `-s/--save` (state in a temp file),
  `-r/--restore`, `-d/--device NAME` (wildcards; `*` selects brightness
  class only), `-c/--class CLASS`. `[upstream man]`
- `-m` output (one CSV line per device): `id,class,curr,percent%,max` —
  percent is field 4 with a literal `%`, max is field 5; the order is not
  alphabetical, so parsers must not guess it from the option letters.
  Stub-shaped example: `intel_backlight,backlight,3570,50%,7140`.
  `[upstream source print_device, Hummer12007/brightnessctl master | not installed | 2026-12-18]`
- Repo usage (guarded laptop path, `panel-brightness.sh`): probes with
  `brightnessctl -m | head -n1` (machine-readable CSV, field 4 = percent
  with `%`), sets with `set N%`, dims with `-s set N%` (save+set in one
  call), restores with `-r` **plus an explicit `set`** — the saved slot can
  be overwritten by other processes, so the script keeps its own marker
  (`$XDG_STATE_HOME/dotfiles/panel-brightness-internal`).
  `[repo panel-brightness.sh:24-32,59,73-98; upstream man -m/-s/-r]`
- `modules/idle/module.conf` PACKAGES still lists brightnessctl (installed
  on laptops); on this host it is absent and every call site guards with
  `command -v`. `[repo idle/module.conf; pacman -Q 2026-12-18]`

## hdparm — ATA power management

- Reads and writes ATA/SATA parameters through the kernel libata interface;
  every operation the repo uses needs root. `[hdparm man | 9.65-3 | 2026-12-23]`
- `-B value` sets Advanced Power Management: 1-127 permit spin-down (1 = most
  aggressive), 128-254 do not (254 = highest I/O performance), 255 disables
  APM altogether where the drive supports it. `[hdparm man | 9.65-3 | 2026-12-23]`
- `-S value` sets the standby (spindown) timeout and puts the drive into
  idle: 0 disables; 1-240 are value×5 seconds (5 seconds to 20 minutes);
  241-251 are 1-11 units of 30 minutes (30 minutes to 5.5 hours); 252 =
  21 minutes; 253 = vendor-defined 8-12 hours; 254 reserved; 255 =
  21 minutes 15 seconds. `[hdparm man | 9.65-3 | 2026-12-23]`
- `-y` forces an immediate standby; `-C` reports the power mode: unknown,
  active/idle, standby or sleeping. `[hdparm man | 9.65-3 | 2026-12-23]`
- Repo: task 193 ships `system/hdd-power/` — a udev rule hands every
  rotational disk to `/usr/local/sbin/dotfiles-hdd-power`, which applies
  `-B 254 -S <S>` from `/etc/dotfiles/hdd-power.conf` (per-disk records keyed
  by `/dev/disk/by-id` plus a `default` record); sudo allows only the helper
  and the validation lives in the helper
  (`docs/adr/0001-hdd-power-privilege-boundary.md`).
  `[repo system/hdd-power/, task 193]`

## Repo usage

- **udiskie**: `modules/udisks` ships only
  `.config/systemd/user/udiskie.service` —
  `ExecStart=/usr/bin/udiskie --automount --notify --tray`,
  `Restart=on-failure`, `WantedBy=default.target`. Control-center toggles
  it as "Automounting" via `service_toggle`
  (`dotfiles-control-center:1110,1131`); `tests/optional-modules.sh` pins
  the ExecStart flags.
- **ddcutil**: `ddc-display.sh` wraps it for the whole desktop —
  `detect --brief` (one `Monitor:` line per display; the normal report
  lists the EDID under `Model:` instead), `getvcp --brief` parsed as
  `VCP C <current> <max>`, `setvcp` always with `--display N` and
  `--sleep-multiplier 0.05` (spec defaults feel slow on keys). Percent ↔
  raw scaling against the VCP max; enumerated codes stay raw. VCP codes in
  use: 10 brightness, 12 contrast, 18 colour preset, 60 input source, 62
  audio, 87 sharpness, 0x6C/0x6E/0x70 red/green/blue gain. Session cache
  of the display table: `$XDG_RUNTIME_DIR/dotfiles-ddc.d/displays` (0700,
  owner-checked; `available --cached` never runs detection). Saved levels:
  `$XDG_STATE_HOME/dotfiles/ddc-levels/<code>[-display]`.
  `[repo ddc-display.sh:38-57,104-108,26-36]`
- Callers of `ddc-display.sh`: `brightness-adjust.sh` → `panel-brightness.sh`
  chain (DDC backend), `osd.lua:18-19` binds XF86MonBrightnessUp/Down →
  `brightness-adjust.sh up|down --osd` (repeating), waybar
  `custom/brightness` on-click/scroll → `brightness-adjust.sh` (the waybar
  readout itself reads `/sys/class/backlight` directly via
  `waybar-brightness.sh` + `udevadm monitor`, no ddcutil), `idle-dim.sh` →
  `panel-brightness.sh dim/restore`, control-center Display page (per-target
  `ddc-values` cache, one background probe per render; row hidden on cold
  cache, warmed in background). `[repo osd.lua; waybar config.jsonc:109-116;
  idle-dim.sh:17; dotfiles-control-center:2191-2206,2587-2599]`
- **brightnessctl**: only `panel-brightness.sh` (guarded) — see above.
- **udisksctl**: none (manual use).
- **hdparm**: only the task 193 chain above; no module script calls it.

## Disagreements and gotchas

- **ddcutil verify default**: man says `--noverify`, installed `--help`
  says `--verify` (default). Installed wins — see the ddcutil section.
  `[help vs man | 3.0.2-1 | 2026-12-17]`
- **ddcutil man page is old** (2024-01-11) relative to package 3.0.2-1;
  option names checked against `--help` line by line, no other conflicts
  found. `[man footer; help | 2026-12-17]`
- **Invalid displays carry a Monitor line**: `ddcutil detect --brief`
  lists eDP panels without DDC/CI too, flagged `Invalid display`;
  ddc-display.sh's awk skips everything after that marker until the next
  `Display N`. `[repo ddc-display.sh:44-57]`
- **udiskie man `-V` text is a copy-paste bug**: it says "Show help
  message and exit" for `--version`; `--help` output says "Show version
  information". `[man COMMON OPTIONS vs help | 2.8.2-1]`
- **udisksctl is explicitly not a scripting API** (man AUDIENCE); repo
  scripts must not grow udisksctl calls. `[udisksctl man AUDIENCE]`
- **brightnessctl facts are upstream-only** on this host (package absent);
  re-verify with `man brightnessctl(1)` if it ever gets installed.
  `[pacman -Q | 2026-12-18]`
- **`-S 242` is 60 minutes, not 2 minutes**: the 5-second-step reading ends
  at 240 (20 minutes); 241-251 are units of 30 minutes.
  `[hdparm man | 9.65-3 | 2026-12-23]`
- **Sudoers must not glob hdparm arguments**: `hdparm -y *` also matches
  dangerous trailing flags; the privilege boundary is the validating helper.
  `[docs/adr/0001-hdd-power-privilege-boundary.md]`
