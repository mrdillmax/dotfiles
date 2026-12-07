#!/usr/bin/env bash
# Control Center behavior: pages, hardware gating and the lock entry. These
# checks call the functions instead of grepping for them.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CC="$ROOT/modules/control-center/home/.local/bin/dotfiles-control-center"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

# shellcheck source=/dev/null
source "$CC"

pages="$(control_center_pages)"
if [[ $pages != *Apps* ]]; then
    pass "Apps page is gone"
else
    fail "Apps page is still listed"
fi
if [[ $pages != *Docker* ]]; then
    pass "main menu has no Docker entry"
else
    fail "main menu still lists Docker"
fi
if ! declare -F apps_page >/dev/null || ! declare -F docker_page >/dev/null; then
    pass "apps_page and docker_page are removed"
else
    fail "dead pages still defined"
fi
if ! grep -q 'Maintenance help' "$CC"; then
    pass "Maintenance help is gone"
else
    fail "Maintenance help still exists"
fi

stub="$(mktemp -d)"
trap 'rm -rf "$stub"' EXIT
PATH="$stub:$PATH"

# Detection reads the kernel's sysfs. Pin the roots so the results do not
# depend on whether the host has radios.
mkdir -p "$stub/sysfs-net-empty" "$stub/sysfs-bt-empty"
export WIFI_SYSFS="$stub/sysfs-net-empty" BLUETOOTH_SYSFS="$stub/sysfs-bt-empty"

printf '#!/bin/sh\necho ethernet\necho loopback\n' >"$stub/nmcli"
printf '#!/bin/sh\nexit 0\n' >"$stub/bluetoothctl"
chmod +x "$stub/nmcli" "$stub/bluetoothctl"

if wifi_hardware_present; then
    fail "Wi-Fi reported without a Wi-Fi device"
else
    pass "Wi-Fi hidden when only ethernet exists"
fi
if bluetooth_hardware_present; then
    fail "Bluetooth reported without an adapter"
else
    pass "Bluetooth hidden without an adapter"
fi

printf '#!/bin/sh\necho wifi\necho ethernet\n' >"$stub/nmcli"
printf '#!/bin/sh\necho "Controller 00:11:22:33:44:55 host"\n' >"$stub/bluetoothctl"
chmod +x "$stub/nmcli" "$stub/bluetoothctl"

if wifi_hardware_present; then
    pass "Wi-Fi shown when the device exists"
else
    fail "Wi-Fi hidden despite a Wi-Fi device"
fi
mkdir -p "$stub/sysfs-bt/hci0"
if BLUETOOTH_SYSFS="$stub/sysfs-bt" bluetooth_hardware_present; then
    pass "Bluetooth shown when the kernel lists an adapter"
else
    fail "Bluetooth hidden despite an adapter"
fi

# Detection asks the kernel, not the daemons: bluez without a serving
# bluetoothd makes `bluetoothctl list` block forever, and the Bluetooth probe
# must not pay for it. bluetoothctl is stubbed to block forever and to leave
# a marker when invoked; the Bluetooth probe must still answer instantly from
# the empty sysfs roots without invoking it.
PROBE_CALLS="$stub/probe-calls"
export PROBE_CALLS
cat >"$stub/bluetoothctl" <<'BT'
#!/bin/sh
echo bluetoothctl >>"$PROBE_CALLS"
exec sleep 300
BT
printf '#!/bin/sh\nexec sleep 300\n' >"$stub/nmcli"
chmod +x "$stub/nmcli" "$stub/bluetoothctl"
rm -f "$stub/probe-calls"
(
    export -f bluetooth_hardware_present have
    timeout 3 bash -c 'bluetooth_hardware_present'
    printf '%s\n' "$?" >"$stub/probe-bt-rc"
)
bt_rc=$(<"$stub/probe-bt-rc")
# 124 is coreutils timeout's "timed out" code: the probe blocked on the
# hanging bluetoothctl stub instead of answering from sysfs.
if ((bt_rc != 0 && bt_rc != 124)) && [[ ! -e $stub/probe-calls ]]; then
    pass "the Bluetooth probe answers from sysfs without invoking bluetoothctl"
else
    fail "the Bluetooth probe still talks to bluetoothctl (rc=$bt_rc)"
fi
rm -f "$stub/probe-bt-rc" "$stub/probe-calls"

# The Wi-Fi probe keeps its nmcli fallback, and nmcli can hang the same way;
# the timeout 5 backstop must degrade to "row hidden" on its own, never block
# the page.
(
    export -f wifi_hardware_present have
    timeout 8 bash -c 'wifi_hardware_present'
    printf '%s\n' "$?" >"$stub/probe-wifi-rc"
)
wifi_rc=$(<"$stub/probe-wifi-rc")
# 124 means the outer timeout fired before the probe's own backstop did: the
# probe must return bounded on its own.
if ((wifi_rc != 0 && wifi_rc != 124)); then
    pass "the Wi-Fi probe returns bounded when nmcli hangs"
else
    fail "the Wi-Fi probe blocks when nmcli hangs (rc=$wifi_rc)"
fi
rm -f "$stub/probe-wifi-rc"

# The page must still open while the probes hang: the radio rows stay hidden.
# setsid gives the tree its own process group so a red run can kill the
# blocking stubs instead of leaking them; the child records its own pid
# because setsid may fork, leaving $! a short-lived wrapper.
rm -f "$stub/page-pgid" "$stub/config-hang-rows"
setsid bash -c '
    source "$1"
    stub_dir=$2
    printf "%s\n" "$$" >"$stub_dir/page-pgid"
    host_is_laptop() { return 1; }
    pick_icon() { printf "%s\n" "$@" >"$stub_dir/config-hang-rows"; return 1; }
    notify() { :; }
    configuration_page
' _ "$CC" "$stub" &
page_pid=""
for _ in {1..200}; do
    [[ -z $page_pid && -e $stub/page-pgid ]] && page_pid=$(<"$stub/page-pgid")
    [[ -n $page_pid ]] && ! kill -0 "$page_pid" 2>/dev/null && break
    sleep 0.1
done
if [[ -e $stub/config-hang-rows ]] && [[ -n $page_pid ]] &&
    ! kill -0 "$page_pid" 2>/dev/null; then
    pass "the Configuration page opens while a hardware probe hangs"
else
    fail "Configuration page never reached the menu with hanging probes"
fi
[[ -n $page_pid ]] && kill -- "-$page_pid" 2>/dev/null
wait "$page_pid" 2>/dev/null
rm -f "$stub/page-pgid" "$stub/config-hang-rows"

printf '#!/bin/sh\necho ethernet\necho loopback\n' >"$stub/nmcli"
printf '#!/bin/sh\nexit 0\n' >"$stub/bluetoothctl"
chmod +x "$stub/nmcli" "$stub/bluetoothctl"

BT_CALLS="$stub/bt-calls" BT_ON="$stub/bt-on"
export BT_CALLS BT_ON
cat >"$stub/bluetoothctl" <<'BT'
#!/bin/sh
printf '%s\n' "$*" >>"$BT_CALLS"
case "$*" in
    show) [[ -e $BT_ON ]] && printf 'Powered: yes\n' || printf 'Powered: no\n' ;;
    'power on')  : >"$BT_ON" ;;
    'power off') rm -f "$BT_ON" ;;
    list) printf 'Controller 00:11:22:33:44:55 host\n' ;;
esac
BT
chmod +x "$stub/bluetoothctl"
(
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/bt-notes"; }
    bluetooth_label >"$stub/bt-before"
    bluetooth_toggle
    bluetooth_label >"$stub/bt-after"
)
if [[ $(cat "$stub/bt-before") == "Bluetooth: off" &&
    $(cat "$stub/bt-after") == "Bluetooth: on" ]] &&
    grep -q 'power on' "$stub/bt-calls"; then
    pass "Bluetooth has one stateful on/off action"
else
    fail "Bluetooth toggle: $(cat "$stub/bt-before" "$stub/bt-after" 2>/dev/null)"
fi
(
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/bt-page"; return 1; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/bluetooth-notify"; }
    bluetooth_page
)
if grep -q 'Bluetooth: on' "$stub/bt-page" &&
    ! grep -q 'Power on' "$stub/bt-page"; then
    pass "the Bluetooth page shows one toggle row, not two power buttons"
else
    fail "Bluetooth page rows: $(cat "$stub/bt-page" 2>/dev/null)"
fi

printf '#!/bin/sh\ncase "$*" in\n  *"connection show --active"*) echo Home ;;\n  *"connection down"*) printf "%%s\\n" "$*" >>"%s/nm-down" ;;\nesac\n' \
    "$stub" >"$stub/nmcli"
chmod +x "$stub/nmcli"
(
    # shellcheck disable=SC2329
    wifi_hardware_present() { return 0; }
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "Disconnect"; }
    # shellcheck disable=SC2329
    run_terminal() { printf '%s\n' "$*" >"$stub/wifi-terminal"; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/wifi-notes"; }
    # shellcheck disable=SC2329
    rofi_pick() { printf '%s\n' "Disconnect" >"$stub/wifi-rofi"; return 0; }
    wifi_page
)
if [[ ! -e $stub/wifi-terminal ]] &&
    grep -q 'Wi-Fi disconnected' "$stub/wifi-notes" &&
    grep -q 'connection down Home' "$stub/nm-down"; then
    pass "Wi-Fi disconnect acts in place without opening a terminal"
else
    fail "Wi-Fi disconnect still used a terminal or failed"
fi

# shellcheck disable=SC2016 # the stub expands $1 at its own runtime
printf '#!/bin/sh\ncase "$1" in --refresh) echo "up to date" ;; *) echo "3 commits behind" ;; esac\n' >"$stub/dotfiles-update-check.sh"
chmod +x "$stub/dotfiles-update-check.sh"
(
    # pick_icon runs in a command substitution, so the marker lives on disk.
    # shellcheck disable=SC2329 # both functions are called by update_page
    pick_icon() {
        [[ -e $stub/picked ]] && return 1
        : >"$stub/picked"
        printf '%s\n' "dotfiles: 3 commits behind"
    }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/notify"; }
    # shellcheck disable=SC2329
    rofi_pick() { printf '%s\n' "up to date" >"$stub/update-rofi"; return 0; }
    update_page
)
if grep -q 'dotfiles: up to date' "$stub/notify" 2>/dev/null; then
    pass "selecting the update row refreshes the status"
else
    fail "update row did not refresh the status"
fi

# shellcheck disable=SC2016 # the stub expands $1 at its own runtime
printf '#!/bin/sh
printf "%%s\\n" "$*" >>"%s/nightlight.calls"
case "$1" in
    status) echo "night light: enabled" ;;
    get) case "$2" in
        enabled) echo 1 ;;
        schedule) echo times ;;
        on-time) echo 18:00 ;;
        off-time) echo 07:00 ;;
        location) echo 50.45,30.52 ;;
        temperature) echo 4000 ;;
    esac ;;
    temp) ;;
esac
' "$stub" >"$stub/nightlight.sh"
chmod +x "$stub/nightlight.sh"

if [[ $(nightlight_label) == "Disable night light" ]]; then
    pass "night light label: Disable night light"
else
    fail "night light label: $(nightlight_label)"
fi

(
    # shellcheck disable=SC2329 # called by nightlight_toggle
    notify() { printf '%s\n' "$*" >"$stub/nightlight-error"; }
    # shellcheck disable=SC2329 # overrides the stub for this subshell
    nightlight.sh() { printf 'hyprsunset is not installed\n' >&2; return 1; }
    nightlight_toggle
)
if grep -q 'hyprsunset is not installed' "$stub/nightlight-error" 2>/dev/null; then
    pass "a failed night light toggle reports the helper's reason"
else
    fail "the toggle failure reason was hidden"
fi

(
    # shellcheck disable=SC2329 # called by nightlight_page
    pick_icon() {
        printf '%s\n' "$@" >"$stub/nightlight-rows"
        return 1
    }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/nightlight-notify"; }
    nightlight_page
)
if grep -q 'Temperature:' "$stub/nightlight-rows"; then
    pass "nightlight page lists the Temperature row"
else
    fail "nightlight page misses Temperature: $(cat "$stub/nightlight-rows")"
fi

(
    # shellcheck disable=SC2329 # subshell override, called by nightlight_temp_page
    pick_icon() {
        printf '3500 K'
        return 0
    }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/nightlight-notify"; }
    nightlight_temp_page
)
if grep -q 'temp 3500' "$stub/nightlight.calls"; then
    pass "nightlight_temp_page applies the selected temperature"
else
    fail "temp_page did not call temp: $(cat "$stub/nightlight.calls")"
fi

(
    : >"$stub/nightlight.calls"  # clear calls from previous test
    # shellcheck disable=SC2329 # subshell override, called by nightlight_temp_page
    pick_icon() {
        return 1
    }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/nightlight-notify"; }
    nightlight_temp_page
)
if ! grep -q 'temp ' "$stub/nightlight.calls"; then
    pass "nightlight_temp_page exits cleanly on rofi cancel"
else
    fail "temp was called after cancel: $(cat "$stub/nightlight.calls")"
fi

(
    # shellcheck disable=SC2329 # subshell override, nightlight.sh fails
    pick_icon() {
        printf '5000 K'
        return 0
    }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/nightlight-notify"; }
    # Override nightlight.sh to fail on temp
    # shellcheck disable=SC2329 # subshell override, called by nightlight_temp_page
    nightlight.sh() {
        [[ "$1" == "temp" ]] && return 1
        # shellcheck disable=SC2120
        :
    }
    nightlight_temp_page
)
if grep -q 'Could not set temperature' "$stub/nightlight-notify"; then
    pass "nightlight_temp_page shows error on temp failure"
else
    fail "no error notification on temp failure: $(cat "$stub/nightlight-notify")"
fi

(
    # shellcheck disable=SC2329 # called by menu_page
    pick_icon() {
        printf '%s\n' "$@" >"$stub/menu-rows"
        return 1
    }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/menu-notify"; }
    menu_page
)
if grep -q 'Disable night light' "$stub/menu-rows"; then
    pass "the Menu carries the stateful night light row"
else
    fail "the Menu does not list the night light"
fi

(
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/style-rows"; return 1; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/style-notify"; }
    style_page
)
if ! grep -q "Night light" "$stub/style-rows"; then
    pass "the night light moved out of the Style page"
else
    fail "the Style page still lists the night light"
fi

(
    # shellcheck disable=SC2329 # called by configuration_page
    host_is_laptop() { return 0; }
    # shellcheck disable=SC2329 # called by configuration_page
    pick_icon() {
        printf '%s\n' "$@" >"$stub/config-rows"
        return 1
    }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/config-notify"; }
    configuration_page
)
missing=0
for label in Sound Monitors Keybinds Tide "Night light"; do
    grep -q "$label" "$stub/config-rows" || missing=1
done
if ((missing == 0)); then
    pass "Configuration lists the installable entries on laptops"
else
    fail "Configuration hid an installable entry: $(cat "$stub/config-rows")"
fi

(
    # shellcheck disable=SC2329 # called by configuration_page
    host_is_laptop() { return 1; }
    # shellcheck disable=SC2329 # called by configuration_page
    pick_icon() {
        printf '%s\n' "$@" >"$stub/config-rows-desktop"
        return 1
    }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/config-notify-desktop"; }
    configuration_page
)
if ! grep -q "Monitors" "$stub/config-rows-desktop"; then
    pass "Configuration hides Monitors on desktops"
else
    fail "Configuration showed Monitors on a desktop"
fi

if [[ $(config_check_cmd Sound) == pavucontrol &&
    $(config_check_cmd "Night light") == nightlight.sh &&
    $(config_install_cmd Monitors) == *"--modules monitor-profiles"* &&
    $(config_install_cmd "Night light") == *"--modules nightlight"* &&
    $(config_install_cmd Tide) == *"--modules fish"* ]]; then
    pass "Configuration knows how to install what each entry needs"
else
    fail "Configuration dependency map is incomplete"
fi

mkdir -p "$stub/sysfs/wlan0/wireless" "$stub/sysfs-bt/hci0"
if WIFI_SYSFS="$stub/sysfs" wifi_hardware_present; then
    pass "Wi-Fi hardware is detected without nmcli"
else
    fail "Wi-Fi hardware was missed when nmcli is absent"
fi
if BLUETOOTH_SYSFS="$stub/sysfs-bt" bluetooth_hardware_present; then
    pass "Bluetooth hardware is detected without bluetoothctl"
else
    fail "Bluetooth hardware was missed when bluetoothctl is absent"
fi

printf '#!/bin/sh\nexit 0\n' >"$stub/idle-tune.sh"
chmod +x "$stub/idle-tune.sh"
(
    # shellcheck disable=SC2034 # read by idle_label
    STATE_DIR="$stub/state"
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/menu-specs"; return 1; }
    # shellcheck disable=SC2329
    pgrep() { return 1; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/menu-specs-notify"; }
    menu_page
) >/dev/null
(
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/config-specs"; return 1; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/config-specs-notify"; }
    configuration_page
) >/dev/null
(
    # shellcheck disable=SC2329
    host_is_laptop() { return 0; }
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/idle-specs"; return 1; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/idle-specs-notify"; }
    idle_page
) >/dev/null
if grep -q 'Disable idle' "$stub/menu-specs" &&
    grep -q 'Idle' "$stub/config-specs" &&
    grep -q 'Battery dim' "$stub/idle-specs" &&
    ! grep -q 'Configure' "$stub/idle-specs"; then
    pass "idle pages are split correctly"
else
    fail "idle pages are split incorrectly"
fi

# idle_page reloads values from idle.conf and toggles without opening a terminal.
mkdir -p "$stub/idle-state"
printf 'AC_DIM=420\nENABLED=1\n' >"$stub/idle-state/idle.conf"
(
    # shellcheck disable=SC2034 # read by idle_page
    STATE_DIR="$stub/idle-state"
    # shellcheck disable=SC2329
    host_is_laptop() { return 1; }
    # shellcheck disable=SC2329
    run_terminal() { touch "$stub/idle-opened-terminal"; }
    # shellcheck disable=SC2329
    idle-tune.sh() {
        if [[ ${1:-} == toggle ]]; then
            sed -i 's/^ENABLED=1/ENABLED=0/' "$stub/idle-state/idle.conf"
        fi
    }
    # shellcheck disable=SC2329
    pick_icon() {
        printf '%s\n' "$@" >>"$stub/idle-reload-specs"
        if [[ ! -e $stub/idle-toggled ]]; then
            : >"$stub/idle-toggled"
            printf 'Disable idle\n'
            return 0
        fi
        return 1
    }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/idle-reload-notify"; }
    idle_page
) >/dev/null
if grep -q 'AC dim: 420 s' "$stub/idle-reload-specs" &&
    ! grep -q 'Battery dim' "$stub/idle-reload-specs" &&
    grep -q 'Enable idle' "$stub/idle-reload-specs" &&
    [[ ! -e $stub/idle-opened-terminal ]]; then
    pass "idle_page reads idle.conf, hides battery on desktop, and toggles without a terminal"
else
    fail "idle_page reload/toggle: $(cat "$stub/idle-reload-specs" 2>/dev/null)"
fi

mkdir -p "$stub/wp-home/.local/share/wallpapers"
: >"$stub/wp-home/.local/share/wallpapers/plain.png"
(
    # shellcheck disable=SC2034 # read by wallpaper_page
    REAL_HOME="$stub/wp-home"
    # shellcheck disable=SC2034
    STATE_DIR="$stub/wp-state"
    # shellcheck disable=SC2034
    CACHE_DIR="$stub/wp-cache"
    # shellcheck disable=SC2329
    have() { [[ $1 == magick ]] && return 1; command -v "$1" >/dev/null 2>&1; }
    # shellcheck disable=SC2329
    rofi_pick() { cat >"$stub/wp-rows"; return 1; }
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/wp-rows"; return 1; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/wp-notify"; }
    wallpaper_page
)
if grep -qx 'plain.png' "$stub/wp-rows" &&
    ! grep -q 'icon' "$stub/wp-rows"; then
    pass "the wallpaper picker falls back to plain rows without ImageMagick"
else
    fail "wallpaper fallback: $(cat "$stub/wp-rows" 2>/dev/null)"
fi

wifi_dispatch="$(
    # shellcheck disable=SC2329
    wifi_page() { printf 'wifi'; }
    control_center_main --wifi
)"
bluetooth_dispatch="$(
    # shellcheck disable=SC2329
    bluetooth_page() { printf 'bluetooth'; }
    control_center_main --bluetooth
)"
if [[ $wifi_dispatch == wifi && $bluetooth_dispatch == bluetooth ]]; then
    pass "Waybar can open the Wi-Fi and Bluetooth pages directly"
else
    fail "direct page dispatch: wifi=$wifi_dispatch bluetooth=$bluetooth_dispatch"
fi

# keybinds_page routes each row to the binds-cheatsheet mode it names
printf '#!/bin/sh\nprintf "no broken keybinds\\n"\n' >"$stub/binds-cheatsheet.sh"
chmod +x "$stub/binds-cheatsheet.sh"
(
    # shellcheck disable=SC2329
    pick_icon() {
        local n; n=$(cat "$stub/cc-picks" 2>/dev/null || echo 0); n=$((n + 1))
        echo "$n" >"$stub/cc-picks"
        if ((n == 1)); then printf '%s\n' "Check broken binds"; return 0; fi
        return 1
    }
    # shellcheck disable=SC2329
    message() { printf '%s\n' "$*" >"$stub/cc-message"; }
    keybinds_page
)
if [[ $(cat "$stub/cc-message" 2>/dev/null) == "no broken keybinds" ]]; then
    pass "keybinds_page shows the --broken output"
else
    fail "keybinds_page --broken output: $(cat "$stub/cc-message" 2>/dev/null)"
fi

# shellcheck disable=SC2016
printf '#!/bin/sh\ncase "$1" in\n  --rofi-delete) printf "deleted\\n" >>"%s/cc-delete"; exit 0 ;;\nesac\nexit 0\n' \
    "$stub" >"$stub/binds-cheatsheet.sh"
printf '#!/bin/sh\nprintf "reload\\n" >>"%s/cc-reload"\n' "$stub" >"$stub/hyprctl"
chmod +x "$stub/binds-cheatsheet.sh" "$stub/hyprctl"
rm -f "$stub/cc-delete" "$stub/cc-reload" "$stub/cc-picks"
(
    # shellcheck disable=SC2329
    pick_icon() {
        local n; n=$(cat "$stub/cc-picks" 2>/dev/null || echo 0); n=$((n + 1))
        echo "$n" >"$stub/cc-picks"
        if ((n == 1)); then printf '%s\n' "Delete a bind"; return 0; fi
        return 1
    }
    # shellcheck disable=SC2329
    notify() { :; }
    keybinds_page
)
if [[ -e $stub/cc-delete && -e $stub/cc-reload ]]; then
    pass "keybinds_page delete runs --rofi-delete and reloads Hyprland"
else
    fail "keybinds_page delete: delete=$(ls "$stub/cc-delete" 2>/dev/null) reload=$(ls "$stub/cc-reload" 2>/dev/null)"
fi

# the Configuration page routes its Keybinds row to keybinds_page
rm -f "$stub/cc-cfg-picks" "$stub/cc-config-page"
(
    # shellcheck disable=SC2329
    pick_icon() {
        local n; n=$(cat "$stub/cc-cfg-picks" 2>/dev/null || echo 0); n=$((n + 1))
        echo "$n" >"$stub/cc-cfg-picks"
        if ((n == 1)); then printf '%s\n' "Keybinds"; return 0; fi
        return 1
    }
    # shellcheck disable=SC2329
    ensure_config_dep() { return 0; }
    # shellcheck disable=SC2329
    keybinds_page() { printf 'keybinds\n' >>"$stub/cc-config-page"; }
    configuration_page
)
if [[ -e $stub/cc-config-page ]]; then
    pass "the Configuration page opens the Keybinds submenu"
else
    fail "the Configuration page did not open the Keybinds submenu"
fi

# the View row runs the --rofi viewer
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/cc-args"\n' "$stub" >"$stub/binds-cheatsheet.sh"
chmod +x "$stub/binds-cheatsheet.sh"
rm -f "$stub/cc-args" "$stub/cc-picks"
(
    # shellcheck disable=SC2329
    pick_icon() {
        local n; n=$(cat "$stub/cc-picks" 2>/dev/null || echo 0); n=$((n + 1))
        echo "$n" >"$stub/cc-picks"
        if ((n == 1)); then printf '%s\n' "View binds"; return 0; fi
        return 1
    }
    keybinds_page
)
if grep -qxF -- '--rofi' "$stub/cc-args" 2>/dev/null; then
    pass "keybinds_page View runs --rofi"
else
    fail "keybinds_page View args: $(cat "$stub/cc-args" 2>/dev/null)"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
