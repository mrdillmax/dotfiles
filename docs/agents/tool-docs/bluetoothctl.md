# bluetoothctl reference (bluez CLI: power, scan, pair, trust, connect)

Verified 2026-12-17 against the installed **bluez-utils 5.88-1**
(`pacman -Q bluez-utils`; `bluetoothctl --version` answers "5.88").
Man pages on the host belong to the same package: `bluetoothctl(1)`
plus the submenu man pages `bluetoothctl-advertise(1)`,
`bluetoothctl-scan(1)`, `bluetoothctl-monitor(1)`,
`bluetoothctl-gatt(1)`, `bluetoothctl-admin(1)`,
`bluetoothctl-player(1)`, `bluetoothctl-endpoint(1)`,
`bluetoothctl-transport(1)`, `bluetoothctl-mgmt(1)`,
`bluetoothctl-assistant(1)`, `bluetoothctl-le(1)`,
`bluetoothctl-bredr(1)`.

Sources, by trust order when they disagree:

- **man**: `bluetoothctl(1)` and the submenu man pages above — host man
  pages of bluez-utils 5.88-1, read 2026-12-17.
- **upstream**: bluez `client/main.c` (menu table, `print_adapter`,
  "Controller %s" output strings) — terminology check, same wording
  since at least the 5.40 tag; `doc/org.bluez.Adapter.rst` (properties
  `show` prints), `doc/org.bluez.Device.rst` (Trusted property) and
  `src/device.c` (`device_pause_auto_connect`) — property and trust
  semantics.
- **repo**: `modules/control-center/.local/bin/dotfiles-control-center`
  (`bluetooth_hardware_present`, `bluetooth_connect`,
  `bluetooth_powered`, `bluetooth_toggle`, `bluetooth_page`,
  `config_check_cmd`).

Stamp format: `[version | date | source]`, see `INDEX.md`.

Scope note: what the repo touches — controller power, discovery, the
pair/trust/connect flow, single-command non-interactive use. Media
endpoints, GATT, mgmt and LE-audio submenus are listed for orientation
only; their man pages carry the detail.

## Controller vs adapter terminology

- The CLI speaks of **controllers**: `list` ("List available
  controllers"), `show [ctrl]`, `select <ctrl>` ("Select default
  controller"), and output lines read `Controller <MAC> <Alias>
  [default]`. `[man bluetoothctl(1) | 5.88-1 | 2026-12-17; upstream
  client/main.c print_adapter]`
- The D-Bus API still names the interface **Adapter**: bluetoothctl
  communicates with bluetoothd via `org.bluez.Adapter1` and
  `org.bluez.Device1` (the man page cites `org.bluez.Adapter(5)` /
  `org.bluez.Device(5)` per command). So "adapter" in docs/scripts
  means the same object the CLI calls a controller. `[man
  bluetoothctl(1) DESCRIPTION | 5.88-1 | 2026-12-17]`
- There is no `adapter` command in 5.88 — the command table is `list`,
  `show`, `select`, `devices`, `system-alias`, `reset-alias`, `power`,
  `advertise` (submenu), `set-alias`, `scan`, `pair`, `pairable`,
  `discoverable`, `discoverable-timeout`, `agent`, `default-agent`,
  `trust`, `untrust`, `block`, `unblock`, `remove`, `connect`,
  `disconnect`, `info`, `bearer`, plus the submenus above. `[man
  bluetoothctl(1) | 5.88-1 | 2026-12-17]`

## Options and non-interactive mode

- `bluetoothctl [-a capability] [-e] [-m] [-s file] [-t seconds] [-v]
  [-h]`: `-a/--agent capability` registers an agent handler,
  `-e/--endpoints` registers media endpoints, `-m/--monitor` enables
  monitor output, `-s/--init-script file` runs commands from a script
  file, `-t/--timeout seconds` is the timeout for non-interactive
  mode. `[man bluetoothctl(1) | 5.88-1 | 2026-12-17]`
- Single commands run non-interactively: `bluetoothctl <command>
  [args]` (the repo pattern, usually with `--timeout`). Automation per
  the man page: here-docs (`bluetoothctl <<EOF ... EOF`) or
  `--init-script`; in script files lines starting with `#` are
  comments and further lines answer the commands' prompts in order.
  `[man bluetoothctl(1) AUTOMATION | 5.88-1 | 2026-12-17; repo
  control-center]`
- Without a serving bluetoothd, bluetoothctl blocks for the whole
  timeout — the repo wraps status reads in `timeout 5` and gives scan
  `--timeout 6` so a dead daemon cannot hang the UI. `[repo
  control-center bluetooth_page/bluetooth_connect comments]`

## Controller commands

- `power <on|off>`: sets the controller's power (`Powered` property).
  When powered off, the USB port the controller sits on is suspended.
  `[man bluetoothctl(1) | 5.88-1 | 2026-12-17]`
- `scan <on|off|bredr|le>`: start/stop discovery (`StartDiscovery` /
  `StopDiscovery`). For LE, scanning is a requirement before connecting
  or pairing: it finds devices advertising with the discoverable flag
  set, and only then can you pair or connect. `[man bluetoothctl(1) |
  5.88-1 | 2026-12-17]`
- `list` / `show [ctrl]` / `select <ctrl>`: enumerate controllers, show
  one controller's Adapter1 properties (`show` "uses org.bluez.Adapter
  properties": Address, Name, Alias, Class, Powered, Discoverable,
  Pairable, ... `[man bluetoothctl(1); upstream doc/org.bluez.Adapter.rst
  | 5.88-1 | 2026-12-17]`), set the default controller.
- `system-alias <name>` / `reset-alias`: controller alias (.Adapter's
  `Alias` property; quotes needed for names with spaces). `[man
  bluetoothctl(1) | 5.88-1 | 2026-12-17]`
- `pairable <on|off>`: accept or reject pairing requests. `discoverable
  <on|off>` + `discoverable-timeout [value]`: whether the controller
  responds to scans, and for how long (0 = unlimited; `discoverable on`
  uses a random address if supported). `[man bluetoothctl(1) |
  5.88-1 | 2026-12-17]`

## Device commands and the pair flow

- `devices [Paired|Bonded|Trusted|Connected]`: list discovered (or
  filtered) devices, one `Device <MAC> <Name>` line each (upstream
  `client/main.c`: `"Device %s %s\n"`). `[man bluetoothctl(1);
  upstream client/main.c | 5.88-1 | 2026-12-17]`
- `pair [dev]`: pair with a device and then **trust and connect** to
  it. If already paired this connects instead (the bond exists) — use
  `remove` first to re-pair. Works while connected; without an address
  it needs an active scan report to initiate the connection first.
  `[man bluetoothctl(1) | 5.88-1 | 2026-12-17]`
- Pairing needs an agent for confirmation: `agent <on|off|auto[:cap]>`
  chooses the local IO capability (DisplayOnly, DisplayYesNo,
  KeyboardDisplay, KeyboardOnly, NoInputNoOutput; `auto` accepts
  without confirmation — insecure, test automation only) and
  `default-agent` makes the registered agent the default
  (`RequestDefaultAgent`). `[man bluetoothctl(1) | 5.88-1 | 2026-12-17]`
- `trust [dev]` / `untrust [dev]`: the device's `Trusted` property
  ("indicates if the remote is seen as trusted"). Trusted devices stay
  in bluetoothd's auto-connect list: for untrusted devices, auto-connect
  through passive scanning is disabled until `Connect` is called
  (`device_pause_auto_connect`, "If device is not trusted disable
  connections through passive scanning until Connect is called").
  `block [dev]` / `unblock [dev]`: the `Blocked` property. `[man
  bluetoothctl(1); upstream doc/org.bluez.Device.rst Trusted,
  src/device.c | 5.88-1 | 2026-12-17]`
- `connect [dev] [uuid]`: initiate a connection. By default it tries
  all profiles the remote device supports that are flagged
  auto-connectable; a UUID argument connects only that service — short
  (16-bit) or long (128-bit) form, or the well-known names `a2dp-sink`,
  `a2dp-source`, `hfp-hf`, `hfp-ag`, `ftp`, `spp`. For LE the controller
  must have an active scan report of the device. `[man bluetoothctl(1)
  | 5.88-1 | 2026-12-17]`
- `disconnect [dev] [uuid]`: disconnect all profiles (or one service)
  and terminate the connection. `[man bluetoothctl(1) | 5.88-1 |
  2026-12-17]`
- `info [dev/set]`: full `org.bluez.Device1` property dump for a device
  (MAC, object path, or DeviceSet). `set-alias <alias>`: rename a
  *device* (not the controller — that is `system-alias`). `[man
  bluetoothctl(1) | 5.88-1 | 2026-12-17]`
- `remove <dev>`: remove the device (unpair; `.Adapter`'s
  `RemoveDevice`). `[man bluetoothctl(1) | 5.88-1 | 2026-12-17]`
- `bearer <dev> [last-seen|bredr|le]`: get/set the device's preferred
  bearer (Classic vs Low Energy). `[man bluetoothctl(1) | 5.88-1 |
  2026-12-17]`

Canonical flow for a new device (repo-relevant subset):
`power on` → `agent`/`default-agent` (or `-a <capability>`) →
`scan on` → `devices` → `pair <MAC>` (pairs, trusts, connects) →
optionally `trust <MAC>` explicitly for an already-paired device.
`[synthesis of man bluetoothctl(1) pair/trust entries | 5.88-1 |
2026-12-17]`

## Submenus (5.88)

Subcommands live in their own menus, each documented in
`bluetoothctl-<name>(1)`: `advertise` (peripheral/broadcast advertising,
RSI), `monitor`, `scan` (discovery filters via `SetDiscoveryFilter`:
`uuids`, transport, etc.), `gatt`, `admin`, `player`, `endpoint` (media
endpoints), `transport`, `mgmt` (btmgmt functionality), `assistant`,
`le`, `bredr`. `[man bluetoothctl(1) submenu index | 5.88-1 |
2026-12-17]`

Role setup scripts ship in bluez `client/scripts/*.bt` (power-on,
scan-on, a2dp-source/sink, BAP source/sink, broadcast, channel
sounding, gatt-batt); the tool stays interactive after `--init-script`
finishes. `[man bluetoothctl(1) SCRIPTS | 5.88-1 | 2026-12-17]`

## Repo usage

- **Hardware detection** (`bluetooth_hardware_present`): sysfs glob
  `/sys/class/bluetooth/hci*` — the kernel registers hci devices as
  soon as an adapter is detected, daemon or not. No nmcli-style
  fallback: bluetoothctl needs a serving bluetoothd and blocks for its
  whole timeout without one. `[repo control-center]`
- **Connect flow** (`bluetooth_connect`): `bluetoothctl --timeout 6
  scan on` (best-effort, `|| true`), then `bluetoothctl devices`,
  strip the leading `Device ` prefix with sed, rofi pick, take the MAC
  as the first field, `bluetoothctl connect "$mac"` behind
  `run_and_notify`. `[repo control-center]`
- **Power state** (`bluetooth_powered`):
  `bluetoothctl show` grepped for `^[[:space:]]*Powered: yes` —
  process substitution, not a pipe (pipefail + SIGPIPE, same pattern as
  `wifi_hardware_present`). Toggle: `bluetoothctl power on|off`. `[repo
  control-center]`
- **Status page** (`bluetooth_page`): `timeout 5 bluetoothctl show`
  filtered to the `Name|Alias|Powered|Discoverable|Pairable` fields
  (leading whitespace stripped), rendered read-only in rofi. `[repo
  control-center]`
- **Availability check** (`config_check_cmd`): the control-center
  Bluetooth page checks `bluetoothctl` exists on the host. `[repo
  control-center]`
