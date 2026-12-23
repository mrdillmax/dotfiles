# nmcli reference (NetworkManager CLI: device, connection, radio)

Verified 2026-12-17 against the installed **NetworkManager 1.58.1-3**
(`pacman -Q networkmanager`; `nmcli --version` answers
"інструмент nmcli, версія 1.58.1-3" — host locale is Ukrainian). Man
pages on the host belong to the same package.

Sources, by trust order when they disagree:

- **man**: `nmcli(1)`, `nmcli-examples(7)` — host man pages of
  NetworkManager 1.58.1-3, read 2026-12-17.
- **host**: field-name lists captured by feeding `nmcli` an invalid
  `--fields` value (validation is client-side, no daemon needed),
  2026-12-17.
- **upstream**: NetworkManager `src/nmcli/general.c` — the exact
  `enabled`/`disabled` strings `nmcli radio` prints (main branch);
  `NEWS` — the 1.34 `device up|down` alias entry.
- **repo**: `modules/control-center/.local/bin/dotfiles-control-center`
  (`wifi_hardware_present`, `wifi_connect`, `wifi_radio_on`,
  `wifi_radio_toggle`, `wifi_page`, `network_status_notify`,
  `config_check_cmd`), `modules/waybar/.local/bin/waybar-network.sh`,
  `modules/hypr/.config/hypr/hyprland.lua` (floating-terminal comment).

Stamp format: `[version | date | source]`, see `INDEX.md`.

Scope note: what the repo touches — device status/scanning, Wi-Fi
connect, radio toggles, connectivity state, profile inspection, terse
output for scripts. Full profile-editing reference
(`nm-settings-nmcli(5)`, VPN/bridge types) is out of scope.

## Command shapes and global options

- `nmcli [OPTIONS...] {help | general | networking | radio | connection
  | device | agent | monitor} [COMMAND] [ARGUMENTS...]`. `[man
  nmcli(1) | 1.58.1-3 | 2026-12-17]`
- `-t | --terse`: machine-readable output for scripts. `-f | --fields
  {field1,field2... | all | common}` picks columns (default `common`);
  `-g | --get-values` is a shortcut for `--mode tabular --terse
  --fields` — values one per line, no headers. `[man nmcli(1) |
  1.58.1-3 | 2026-12-17]`
- `-e | --escape`: in terse tabular mode, `:` and `\` in values are
  escaped with `\`; default yes. Matters for the repo's `awk -F:`
  parsing: values containing `:` shift fields unless escaped. `[man
  nmcli(1) | 1.58.1-3 | 2026-12-17]`
- `-a | --ask`: stop and ask for missing required arguments (e.g. a
  missing Wi-Fi password) — needs a terminal, so the repo's
  control-center does not use it (see "Repo usage" below). `[man
  nmcli(1) | 1.58.1-3 | 2026-12-17]`
- `-w | --wait seconds`: how long nmcli waits for NetworkManager to
  finish an operation (e.g. activation). `0` exits immediately without
  waiting. Per-command defaults: `device up`/`connect` and
  `device wifi connect` 90 seconds; `device down`/`disconnect` and
  `device delete` 10 seconds. `[man nmcli(1) | 1.58.1-3 | 2026-12-17]`
- `--offline`: work without the daemon; `connection add`/`modify` then
  read/write keyfile connection data on stdin/stdout. `[man nmcli(1) |
  1.58.1-3 | 2026-12-17]`
- `--show-secrets` (with `connection show`): display the profile's
  stored secrets. `[man nmcli(1) | 1.58.1-3 | 2026-12-17]`

## Exit codes

`0` success; `1` unknown/unspecified error; `2` invalid user input or
wrong invocation; `3` timeout expired (see `--wait`); `4` connection
activation failed; `5` connection deactivation failed; `6` disconnecting
device failed; `7` connection deletion failed; `8` NetworkManager is not
running; `10` connection, device, or access point does not exist; `65`
with `--complete-args`, a file name is expected next. `[man nmcli(1)
EXIT STATUS | 1.58.1-3 | 2026-12-17]`

## radio — Wi-Fi/WWAN switches

- `nmcli radio {all | wifi | wwan} [on | off]`: no argument prints the
  switch status, `on`/`off` set it. `[man nmcli(1) | 1.58.1-3 |
  2026-12-17]`
- `nmcli radio wifi` prints exactly `enabled` or `disabled` — the repo
  compares against `enabled` (`wifi_radio_on`). `[man nmcli(1), radio;
  NetworkManager src/nmcli/general.c enabled_out ("enabled"/"disabled")
  | 1.58.1-3 | 2026-12-17; repo control-center]`

## networking — on/off and connectivity state

- `nmcli networking {on | off}`: enable/disable NetworkManager control;
  disabling deactivates all managed interfaces. `[man nmcli(1) |
  1.58.1-3 | 2026-12-17]`
- `nmcli networking connectivity [check]`: connectivity state; the
  optional `check` argument forces NM to re-check, otherwise the most
  recent known state is displayed. States: `none` (no network),
  `portal` (behind a captive portal, no full internet), `limited`
  (connected, no internet access), `full` (full internet access),
  `unknown` (cannot be determined). `[man nmcli(1) | 1.58.1-3 |
  2026-12-17]`
- The repo's waybar-network.sh treats `full` as "internet reachable"
  and anything else as "no-internet", because a connected link is not a
  working connection (captive portals, dead uplinks). `[repo
  waybar-network.sh online_check]`

## device — interfaces, status, Wi-Fi scanning and connect

`nmcli device {status | show | set | up | connect | reapply | modify |
down | disconnect | delete | monitor | wifi | lldp | checkpoint}`.
`[man nmcli(1) | 1.58.1-3 | 2026-12-17]`

- `device status` is the default action with no subcommand; `device
  show [ifname]` prints detailed per-device information. `[man
  nmcli(1) | 1.58.1-3 | 2026-12-17]`
- `device connect ifname` (the original name; `up` is an alias added in
  1.34.0 — NEWS "add aliases `nmcli device up|down` beside
  connect|disconnect"): find and activate a suitable connection,
  including ones without autoconnect; creates a default profile if none
  fits. `device disconnect` (alias `down` since 1.34.0): deactivate and
  block further auto-activation until user action or reboot. `device
  delete` only works for software devices (bonds, bridges, ...), not
  hardware. `[man nmcli(1); NetworkManager NEWS 1.34 | 1.58.1-3 |
  2026-12-17]`
- `device modify ifname {option value | [+|-]setting.property
  value}...`: temporary changes to the active configuration; not
  preserved in the connection profile. `[man nmcli(1) | 1.58.1-3 |
  2026-12-17]`
- `device monitor [ifname...]`: prints a line whenever the specified
  devices change state; terminates when all specified devices
  disappear. For device *addition* events use the global `nmcli
  monitor` instead. `[man nmcli(1) | 1.58.1-3 | 2026-12-17]`

### device wifi list

- `device wifi [list [--rescan | auto | no | yes] [ifname ifname]
  [bssid BSSID]]`: list available access points. By default nmcli
  ensures the AP list is no older than 30 seconds and triggers a scan
  if necessary; `--rescan yes|no|auto` forces, disables, or auto-decides
  the scan regardless of freshness. `[man nmcli(1) | 1.58.1-3 |
  2026-12-17]`
- Allowed fields (captured by invalid-field error, client-side
  validation, no daemon): `NAME, SSID, SSID-HEX, BSSID, MODE, CHAN,
  BAND, FREQ, RATE, BANDWIDTH, SIGNAL, BARS, SECURITY, WPA-FLAGS,
  RSN-FLAGS, DEVICE, ACTIVE, IN-USE, DBUS-PATH`. `SECURITY` is empty
  for open networks — the repo uses it to decide whether to ask for a
  password. `[host nmcli -f <invalid> device wifi list | 1.58.1-3 |
  2026-12-17; repo control-center wifi_connect]`

### device wifi connect

- `device wifi connect (B)SSID [password password] [wep-key-type {key
  | phrase}] [ifname ifname] [bssid BSSID] [name name] [private {yes |
  no}] [hidden {yes | no}]`: the CLI counterpart of clicking an SSID in
  a GUI — finds a matching connection or creates one, then activates
  it. If a connection for the network already exists, it can also be
  activated directly with `nmcli con up id NAME`. Without a previous
  connection only open, WEP and WPA-PSK networks are supported; IP
  configuration is assumed to be DHCP. Default timeout 90 seconds
  (override with `--wait`). `[man nmcli(1) | 1.58.1-3 | 2026-12-17]`
- A saved profile carries its own secrets, so `device wifi connect
  "$ssid"` activates without a prompt when the profile exists; the
  password argument is only needed for first-time connections. `[repo
  control-center wifi_connect; man nmcli(1) | 1.58.1-3 | 2026-12-17]`

## connection — profiles

`nmcli connection {show | up | down | modify | add | edit | clone |
delete | monitor | reload | load | import | export | migrate}`.
NetworkManager stores all configuration as "connections" (profiles); a
connection is *active* when a device uses it. Multiple connections may
apply to a device but only one is active at a time. `[man nmcli(1) |
1.58.1-3 | 2026-12-17]`

- `connection show [--active] [id | uuid | path | apath] ID...`: list
  or inspect profiles; `--show-secrets` reveals stored secrets.
  Allowed fields: `NAME, UUID, TYPE, TIMESTAMP, TIMESTAMP-REAL,
  AUTOCONNECT, AUTOCONNECT-PRIORITY, READONLY, DBUS-PATH, ACTIVE,
  DEVICE, STATE, ACTIVE-PATH, PORT, FILENAME`. `[man nmcli(1), host
  invalid-field error | 1.58.1-3 | 2026-12-17]`
- `connection up [id | uuid | path] ID [ifname ifname] [ap BSSID]
  [passwd-file file]`: activate a profile (optionally pinned to a
  device/AP). `connection down [id | uuid | path | apath] ID...`:
  deactivate without preventing further auto-activation — but the
  deactivated profile is internally blocked from autoconnecting again
  until reboot or an action that unblocks it (modify profile, explicit
  activate); for a full stop use `device down` instead. `[man
  nmcli(1) | 1.58.1-3 | 2026-12-17]`
- `connection modify [--temporary] [id | uuid | path] ID {option value
  | [+|-]setting.property value}...`: set/reset properties (`""` resets
  to default), append with `+` prefix, remove items/flags with `-`
  prefix (container/flag properties like `ipv4.dns`,
  `ipv4.addresses`). Property names and aliases can be abbreviated
  when unique; full reference in `nm-settings-nmcli(5)`.
  `connection modify ... ID remove setting` removes a whole setting.
  `[man nmcli(1) | 1.58.1-3 | 2026-12-17]`
- `connection edit {[id | uuid | path] ID | [type type] [con-name
  name]}`: menu-driven interactive editor; no ID means a new connection
  is added. `connection add [save {yes|no}] {option value |
  [+|-]setting.property value}...` creates a profile — at minimum set
  `connection.type` (aliases: `wifi` = 802-11-wireless, `ethernet` =
  802-3-ethernet, ...). `[man nmcli(1) | 1.58.1-3 | 2026-12-17]`
- `connection reload`: re-read all connection files from disk (NM does
  not watch them); `connection load filename...`: reload specific
  files after manual edits. `[man nmcli(1) | 1.58.1-3 | 2026-12-17]`

## general and monitor

- `nmcli general`: overall status. Allowed fields: `RUNNING, VERSION,
  STATE, STARTUP, CONNECTIVITY, NETWORKING, WIFI-HW, WIFI, WWAN-HW,
  WWAN, METERED`. Examples: `nmcli -t -f RUNNING general`, `nmcli -t -f
  STATE general`. `[man nmcli(1) EXIT STATUS section examples, host
  invalid-field error | 1.58.1-3 | 2026-12-17]`
- `nmcli monitor` (global): observe NetworkManager activity — changes
  in connectivity state, devices or connection profiles; prints a line
  per event and blocks. Narrower variants: `nmcli device monitor`
  (device state lines) and `nmcli connection monitor` (profile
  changes). `[man nmcli(1) | 1.58.1-3 | 2026-12-17]`

## Field lists (verified client-side, no daemon needed)

Feeding an invalid `--fields` value makes nmcli print the allowed
fields without contacting the daemon — a quick way to enumerate fields
on the installed version. `[host nmcli -f bogusfield ... | 1.58.1-3 |
2026-12-17]`

- `device status` / `device`: `DEVICE, TYPE, STATE, IP4-CONNECTIVITY,
  IP6-CONNECTIVITY, DBUS-PATH, CONNECTION, CON-UUID, CON-PATH`
- `device wifi list`: see above
- `connection show`: see above
- `general`: see above
- `networking`: only `NETWORKING`

## Repo usage

- **Hardware detection** (`wifi_hardware_present`,
  `dotfiles-control-center`): sysfs first (`/sys/class/net/*/wireless`
  glob — instant, no daemon), then `nmcli -t -f TYPE device` behind
  `timeout 5` as a last resort because nmcli has no native timeout for
  `device`. Process substitution instead of a pipe: under `pipefail`,
  `grep -q` exiting early SIGPIPE-kills the producer. `[repo
  control-center]`
- **Wi-Fi connect flow** (`wifi_connect`): scan with `-t -f SSID device
  wifi list --rescan yes` (dedup, cap 50), rofi pick; if the SSID is a
  saved profile (`-t -f NAME connection show`), connect without a
  prompt; otherwise look up `SECURITY` from the cached scan
  (no `--rescan`) and ask for a password via a masked rofi prompt for
  secured networks. `nmcli --ask` is deliberately not used — it needs a
  terminal. `[repo control-center wifi_connect]`
- **Radio toggle** (`wifi_radio_on`/`wifi_radio_toggle`):
  `nmcli radio wifi` string-compared against `enabled`;
  `nmcli radio wifi on|off`. `[repo control-center]`
- **Status page** (`wifi_page`): `-t -f DEVICE,TYPE,STATE,CONNECTION
  device status` rendered read-only in rofi (rows `:` → ` · `). `[repo
  control-center]`
- **waybar-network.sh**: link state from `-t -f
  TYPE,STATE,CONNECTION,DEVICE device status` (first connected
  wifi/ethernet row wins), internet reachability from
  `-t networking connectivity check` == `full`; streaming mode wakes on
  `nmcli monitor` events plus a 60-second periodic check through a
  FIFO, so ISP outages surface even when the link stays up and nmcli
  emits no event. `--once` one-shot mode for tests and waybar. `[repo
  waybar-network.sh]`
- **Availability check** (`config_check_cmd`): the control-center Wi-Fi
  page checks `nmcli` exists on the host. `[repo control-center]`
