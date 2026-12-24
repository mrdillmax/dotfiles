#!/usr/bin/env bash
# Control Center behavior: pages, hardware gating and the lock entry. These
# checks call the functions instead of grepping for them.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CC="$ROOT/modules/control-center/.local/bin/dotfiles-control-center"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
# The host session exports the XDG base directories: a live feature toggle
# (e.g. greeter.conf ENABLED=0) or the stowed rofi theme would otherwise
# steer the functions under test. The source below computes
# STATE_DIR/CONFIG_HOME/CACHE_DIR from the environment, so pin them first.
export XDG_STATE_HOME="$work/state" \
    XDG_CONFIG_HOME="$work/config" \
    XDG_CACHE_HOME="$work/cache"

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
if [[ $pages == *"Configuration"$'\n'Configs$'\n'"Install"* ]]; then
    pass "the Configs tab sits right after Configuration"
else
    fail "main menu has no Configs tab after Configuration"
fi
if [[ $pages == *"Update"$'\n'Disks$'\n'Power* ]]; then
    pass "the Disks tab sits between Update and Power"
else
    fail "main menu has no Disks tab between Update and Power"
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

stub="$work/stub"
mkdir -p "$stub"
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
if [[ $(cat "$stub/bt-before") == "Enable Bluetooth" &&
    $(cat "$stub/bt-after") == "Disable Bluetooth" ]] &&
    grep -q 'power on' "$stub/bt-calls"; then
    pass "Bluetooth has one stateful enable/disable action"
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
if grep -q 'Disable Bluetooth' "$stub/bt-page" &&
    ! grep -q 'Power on' "$stub/bt-page"; then
    pass "the Bluetooth page shows one toggle row, not two power buttons"
else
    fail "Bluetooth page rows: $(cat "$stub/bt-page" 2>/dev/null)"
fi

# The Disconnect row became a stateful radio toggle: the row label follows
# `nmcli radio wifi` and the toggle flips the radio without a terminal.
# shellcheck disable=SC2016 # the stub expands $* and the state var at run time
printf '#!/bin/sh
printf "%%s\\n" "$*" >>"%s/wifi-radio-calls"
case "$*" in
    "radio wifi") echo "${WIFI_RADIO_STATE:-enabled}" ;;
    "radio wifi off"|"radio wifi on") exit 0 ;;
esac
' "$stub" >"$stub/nmcli"
chmod +x "$stub/nmcli"
rm -f "$stub/wifi-radio-calls" "$stub/wifi-rows" "$stub/wifi-notes" "$stub/wifi-terminal"
(
    # shellcheck disable=SC2329
    wifi_hardware_present() { return 0; }
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/wifi-rows"; printf '%s\n' "Disable Wi-Fi"; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/wifi-notes"; }
    # shellcheck disable=SC2329
    run_terminal() { printf '%s\n' "$*" >"$stub/wifi-terminal"; }
    wifi_page
)
if grep -q 'Disable Wi-Fi' "$stub/wifi-rows" &&
    grep -qxF 'radio wifi off' "$stub/wifi-radio-calls" &&
    grep -q 'Wi-Fi off' "$stub/wifi-notes" &&
    [[ ! -e $stub/wifi-terminal ]]; then
    pass "the Wi-Fi row toggles the radio off and labels itself from the radio state"
else
    fail "Wi-Fi radio toggle: rows=$(cat "$stub/wifi-rows" 2>/dev/null) calls=$(cat "$stub/wifi-radio-calls" 2>/dev/null) notes=$(cat "$stub/wifi-notes" 2>/dev/null)"
fi

rm -f "$stub/wifi-radio-calls" "$stub/wifi-rows" "$stub/wifi-notes" "$stub/wifi-terminal"
(
    # shellcheck disable=SC2030 # scoped to this subshell
    export WIFI_RADIO_STATE=disabled
    # shellcheck disable=SC2329
    wifi_hardware_present() { return 0; }
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/wifi-rows"; printf '%s\n' "Enable Wi-Fi"; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/wifi-notes"; }
    # shellcheck disable=SC2329
    run_terminal() { printf '%s\n' "$*" >"$stub/wifi-terminal"; }
    wifi_page
)
if grep -q 'Enable Wi-Fi' "$stub/wifi-rows" &&
    grep -qxF 'radio wifi on' "$stub/wifi-radio-calls" &&
    grep -q 'Wi-Fi on' "$stub/wifi-notes" &&
    [[ ! -e $stub/wifi-terminal ]]; then
    pass "the Wi-Fi row toggles the radio on when it is off"
else
    fail "Wi-Fi radio toggle (off state): rows=$(cat "$stub/wifi-rows" 2>/dev/null) calls=$(cat "$stub/wifi-radio-calls" 2>/dev/null) notes=$(cat "$stub/wifi-notes" 2>/dev/null)"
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
# The pick_icon stub captures raw icon|label rows, so the toggle check has to
# match the label after the pipe (the title line has no pipe).
if grep -q 'Temperature:' "$stub/nightlight-rows" &&
    ! grep -qE '\|(Enable|Disable) night light' "$stub/nightlight-rows"; then
    pass "nightlight page lists the Temperature row and no toggle row"
else
    fail "nightlight page rows: $(cat "$stub/nightlight-rows")"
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
        printf '%s\n' "$@" >"$stub/menu-nightlight-rows"
        return 1
    }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/nightlight-notify"; }
    menu_page
)
if grep -q 'Disable night light' "$stub/menu-nightlight-rows"; then
    pass "the Menu page carries the stateful night light row"
else
    fail "the Menu page does not list the night light"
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
for label in Sound Monitors Keybinds "Night light"; do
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
    $(config_check_cmd Monitors) == monitor-profiles.sh &&
    $(config_check_cmd Display) == ddcutil &&
    $(config_check_cmd "System info") == fastfetch ]]; then
    pass "Configuration knows the tool each entry needs"
else
    fail "Configuration dependency map is incomplete"
fi

# The control center installs nothing (056 decision): a missing tool only
# notifies and points at the Install page; nothing shells out to the
# installer.
rm -f "$stub/dep-notify" "$stub/dep-terminal"
(
    # shellcheck disable=SC2329
    have() { return 1; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >"$stub/dep-notify"; }
    # shellcheck disable=SC2329
    run_terminal() { printf '%s\n' "$*" >"$stub/dep-terminal"; }
    ensure_config_dep "Night light"
)
if grep -q 'nightlight.sh is not installed' "$stub/dep-notify" 2>/dev/null &&
    [[ ! -e $stub/dep-terminal ]]; then
    pass "ensure_config_dep reports a missing tool without running anything"
else
    fail "ensure_config_dep ran something: notify=$(cat "$stub/dep-notify" 2>/dev/null) terminal=$(cat "$stub/dep-terminal" 2>/dev/null)"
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
    pick_icon() { printf '%s\n' "$@" >"$stub/features-specs"; return 1; }
    # shellcheck disable=SC2329
    pgrep() { return 1; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/features-specs-notify"; }
    features_page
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
if grep -q 'Disable idle' "$stub/features-specs" &&
    grep -q 'Idle' "$stub/config-specs" &&
    grep -q 'Battery dim' "$stub/idle-specs" &&
    ! grep -q 'Configure' "$stub/idle-specs"; then
    pass "the feature toggles and idle settings pages are split correctly"
else
    fail "the feature toggles and idle settings pages are split incorrectly"
fi

# idle_page reloads values from idle.conf and hides battery on desktops. The
# enable/disable row moved to the Features page (task 181): idle_page lists
# timers only and never reaches idle-tune.sh.
mkdir -p "$stub/idle-state"
printf 'AC_DIM=420\nENABLED=1\n' >"$stub/idle-state/idle.conf"
rm -f "$stub/idle-reload-specs" "$stub/idle-opened-terminal" "$stub/idle-tune-calls"
(
    # shellcheck disable=SC2034 # read by idle_page
    STATE_DIR="$stub/idle-state"
    # shellcheck disable=SC2329
    host_is_laptop() { return 1; }
    # shellcheck disable=SC2329
    run_terminal() { touch "$stub/idle-opened-terminal"; }
    # shellcheck disable=SC2329
    idle-tune.sh() { printf '%s\n' "$*" >>"$stub/idle-tune-calls"; }
    # shellcheck disable=SC2329
    pick_icon() {
        printf '%s\n' "$@" >>"$stub/idle-reload-specs"
        return 1
    }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/idle-reload-notify"; }
    idle_page
) >/dev/null
if grep -q 'AC dim: 420 s' "$stub/idle-reload-specs" &&
    ! grep -q 'Battery dim' "$stub/idle-reload-specs" &&
    ! grep -Eq '\|(Enable|Disable) idle' "$stub/idle-reload-specs" &&
    [[ ! -e $stub/idle-opened-terminal ]] &&
    [[ ! -e $stub/idle-tune-calls ]]; then
    pass "idle_page reads idle.conf, hides battery on desktop, and lists no toggle row"
else
    fail "idle_page reload: $(cat "$stub/idle-reload-specs" 2>/dev/null)"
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

# --- focus follows mouse ----------------------------------------------------

# input_lua_set_follow_mouse replaces an existing line and keeps other fields.
mkdir -p "$stub/fm"
printf 'hl.config({\n    input = {\n        sensitivity = -0.3,\n        follow_mouse = 1,\n    },\n})\n' \
    >"$stub/fm/update.lua"
if input_lua_set_follow_mouse "$stub/fm/update.lua" 2 &&
    grep -q 'follow_mouse = 2,' "$stub/fm/update.lua" &&
    ! grep -q 'follow_mouse = 1' "$stub/fm/update.lua" &&
    grep -q 'sensitivity = -0.3' "$stub/fm/update.lua" &&
    luac -p "$stub/fm/update.lua" 2>/dev/null; then
    pass "input_lua_set_follow_mouse replaces the existing line"
else
    fail "input_lua_set_follow_mouse replace: $(cat "$stub/fm/update.lua")"
fi

# A file whose input block lacks the field gets the line inserted, like the
# shipped hosts/<host>/input.lua files.
printf 'hl.config({\n    input = {\n        sensitivity = -0.3,\n    },\n})\n' \
    >"$stub/fm/insert.lua"
if input_lua_set_follow_mouse "$stub/fm/insert.lua" 3 &&
    grep -q 'follow_mouse = 3,' "$stub/fm/insert.lua" &&
    grep -q 'sensitivity = -0.3' "$stub/fm/insert.lua" &&
    luac -p "$stub/fm/insert.lua" 2>/dev/null; then
    pass "input_lua_set_follow_mouse inserts a missing line"
else
    fail "input_lua_set_follow_mouse insert: $(cat "$stub/fm/insert.lua")"
fi

# A file without an input block gets a fresh one appended; a missing file is
# created. Both must stay valid Lua.
printf 'hl.config({\n    gestures = {\n        workspace_swipe = true,\n    },\n})\n' \
    >"$stub/fm/append.lua"
input_lua_set_follow_mouse "$stub/fm/append.lua" 1
input_lua_set_follow_mouse "$stub/fm/create.lua" 2
if luac -p "$stub/fm/append.lua" 2>/dev/null &&
    grep -q 'follow_mouse = 1,' "$stub/fm/append.lua" &&
    grep -q 'workspace_swipe = true' "$stub/fm/append.lua" &&
    luac -p "$stub/fm/create.lua" 2>/dev/null &&
    grep -q 'follow_mouse = 2,' "$stub/fm/create.lua"; then
    pass "input_lua_set_follow_mouse appends or creates a valid block"
else
    fail "input_lua_set_follow_mouse append/create produced broken Lua"
fi

# An out-of-range mode is refused and leaves the file untouched.
cp "$stub/fm/update.lua" "$stub/fm/refuse.lua"
if input_lua_set_follow_mouse "$stub/fm/refuse.lua" 9; then
    fail "input_lua_set_follow_mouse accepted mode 9"
else
    pass "input_lua_set_follow_mouse refuses mode 9"
fi

# follow_mouse_current reads the live session value and rejects garbage.
cat >"$stub/hyprctl" <<'EOF'
#!/bin/sh
case "$1" in
    getoption)
        case "${FM_MODE:-1}" in
            nope) printf 'no such option\n' ;;
            *) printf 'int: %s\n' "${FM_MODE:-1}" ;;
        esac
        ;;
    eval) printf '%s\n' "$2" >>"$FM_EVAL_LOG" ;;
esac
exit 0
EOF
chmod +x "$stub/hyprctl"
if [[ $(FM_MODE=2 follow_mouse_current) == 2 ]]; then
    pass "follow_mouse_current reads the session value"
else
    fail "follow_mouse_current: $(FM_MODE=2 follow_mouse_current)"
fi
if FM_MODE=nope follow_mouse_current >/dev/null 2>&1; then
    fail "follow_mouse_current accepted 'no such option'"
else
    pass "follow_mouse_current rejects a missing option"
fi

# focus_mouse_page marks the current mode, applies the pick at runtime and
# skips the file when the save question is answered No.
export FM_EVAL_LOG="$stub/fm-eval"
export FM_MODE=1
rm -f "$FM_EVAL_LOG"
(
    # shellcheck disable=SC2329
    pick_icon() {
        printf '%s\n' "$@" >"$stub/fm-rows"
        printf '%s\n' "2 - Detached: clicking moves keyboard focus to the window"
    }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/fm-notify"; }
    # shellcheck disable=SC2329
    ask_confirm() { return 1; }
    CONFIG_HOME="$stub/fm-home"
    focus_mouse_page
)
if grep -qF '1 - Always: the window under the cursor gets focus (current)' "$stub/fm-rows" &&
    grep -qxF $'\uf10c|3 - Separate: clicking does not move keyboard focus' "$stub/fm-rows" &&
    [[ $(<"$FM_EVAL_LOG") == "hl.config({ input = { follow_mouse = 2 } })" ]] &&
    [[ ! -e $stub/fm-home/hypr/input.lua ]]; then
    pass "focus_mouse_page marks the current mode and applies at runtime"
else
    fail "focus_mouse_page rows=$(cat "$stub/fm-rows" 2>/dev/null) eval=$(cat "$FM_EVAL_LOG" 2>/dev/null)"
fi

# Answering Yes to the save question writes both the per-host repository file
# and the installed live copy.
rm -f "$FM_EVAL_LOG"
mkdir -p "$stub/fm-repo/hosts/desktop" "$stub/fm-home/hypr"
printf 'hl.config({\n    input = {\n        sensitivity = -0.3,\n    },\n})\n' \
    >"$stub/fm-repo/hosts/desktop/input.lua"
(
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "3 - Separate: clicking does not move keyboard focus"; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/fm-notify-save"; }
    # shellcheck disable=SC2329
    ask_confirm() { return 0; }
    ROOT="$stub/fm-repo"
    # shellcheck disable=SC2034 # read by focus_mouse_persist
    CONFIG_HOME="$stub/fm-home"
    # shellcheck disable=SC2329 # called by focus_mouse_persist
    host_is_laptop() { return 1; }
    focus_mouse_page
)
if grep -q 'follow_mouse = 3,' "$stub/fm-repo/hosts/desktop/input.lua" &&
    grep -q 'sensitivity = -0.3' "$stub/fm-repo/hosts/desktop/input.lua" &&
    grep -q 'follow_mouse = 3,' "$stub/fm-home/hypr/input.lua" &&
    luac -p "$stub/fm-repo/hosts/desktop/input.lua" 2>/dev/null &&
    luac -p "$stub/fm-home/hypr/input.lua" 2>/dev/null; then
    pass "focus_mouse_page saves the mode to the repo and the live copy"
else
    fail "focus_mouse_page save: repo=$(cat "$stub/fm-repo/hosts/desktop/input.lua" 2>/dev/null) live=$(cat "$stub/fm-home/hypr/input.lua" 2>/dev/null)"
fi

# The Configuration page lists the entry only when hyprctl exists, and routes
# the row to focus_mouse_page.
rm -f "$stub/fm-route" "$stub/fm-cfg-rows" "$stub/fm-cfg-rows-nohyprctl"
(
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/fm-cfg-rows"; return 1; }
    # shellcheck disable=SC2329
    notify() { :; }
    configuration_page
) >/dev/null
(
    # shellcheck disable=SC2329
    have() { return 1; }
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/fm-cfg-rows-nohyprctl"; return 1; }
    # shellcheck disable=SC2329
    notify() { :; }
    configuration_page
) >/dev/null
(
    # shellcheck disable=SC2329
    pick_icon() {
        local n; n=$(cat "$stub/fm-cfg-picks" 2>/dev/null || echo 0); n=$((n + 1))
        echo "$n" >"$stub/fm-cfg-picks"
        if ((n == 1)); then printf '%s\n' "Focus follows mouse"; return 0; fi
        return 1
    }
    # shellcheck disable=SC2329
    notify() { :; }
    # shellcheck disable=SC2329
    focus_mouse_page() { printf 'routed\n' >"$stub/fm-route"; }
    configuration_page
) >/dev/null
rm -f "$stub/fm-cfg-picks"
if grep -q 'Focus follows mouse' "$stub/fm-cfg-rows" &&
    ! grep -q 'Focus follows mouse' "$stub/fm-cfg-rows-nohyprctl" &&
    [[ -e $stub/fm-route ]]; then
    pass "Configuration gates and routes the Focus follows mouse entry"
else
    fail "Configuration entry: rows=$(cat "$stub/fm-cfg-rows" 2>/dev/null) nohyprctl=$(cat "$stub/fm-cfg-rows-nohyprctl" 2>/dev/null) route=$(cat "$stub/fm-route" 2>/dev/null)"
fi

# The Uninstall page routes "Clean caches" to clean_caches, a port of the
# fish `fc` function: drop leftover download dirs, remove unneeded
# dependencies, clean package caches and vacuum old journal logs.
(
    # shellcheck disable=SC2329
    ask_confirm() { return 0; }
    # shellcheck disable=SC2329
    run_terminal() { printf '%s\n' "$*" >"$stub/fc-yay"; }
    clean_caches
)
if [[ $(<"$stub/fc-yay") == '--hold sudo rm -rf /var/cache/pacman/pkg/download-*; yay -Yc; sudo pacman -Scc; yay -Scc; sudo journalctl --vacuum-time=2d' ]]; then
    pass "clean_caches runs the fc sequence with yay"
else
    fail "clean_caches with yay: $(cat "$stub/fc-yay" 2>/dev/null)"
fi

rm -f "$stub/fc-cancel"
(
    # shellcheck disable=SC2329
    ask_confirm() { return 1; }
    # shellcheck disable=SC2329
    run_terminal() { printf '%s\n' "$*" >"$stub/fc-cancel"; }
    clean_caches
)
if [[ ! -e $stub/fc-cancel ]]; then
    pass "clean_caches stops when the confirmation is declined"
else
    fail "clean_caches ran despite a declined confirmation"
fi

rm -f "$stub/fc-route"
(
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "Clean caches"; }
    # shellcheck disable=SC2329 # called by uninstall_page
    clean_caches() { printf 'routed\n' >"$stub/fc-route"; }
    uninstall_page
) >/dev/null
if [[ -e $stub/fc-route ]]; then
    pass "Uninstall page routes Clean caches to clean_caches"
else
    fail "Uninstall page does not route Clean caches"
fi

# --- background cache refreshes (task 071) ----------------------------------

# The Update page answers from the cache: a warm cache shows the status at
# once, a cold cache shows "checking…" without waiting for the API, and the
# background check notifies with the result when it lands.
# shellcheck disable=SC2016 # the stub expands $1 at its own runtime
printf '#!/bin/sh
case "$1" in
    --cached) echo "5 commits behind" ;;
    *) printf "full-check\\n" >>"%s/update-warm-full"; exit 1 ;;
esac
' "$stub" >"$stub/dotfiles-update-check.sh"
chmod +x "$stub/dotfiles-update-check.sh"
rm -f "$stub/update-warm-rows" "$stub/update-warm-full"
(
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/update-warm-rows"; return 1; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/update-warm-notify"; }
    update_page
)
# Give a wrongly spawned background probe a moment to write its marker
# before the negative assertions.
sleep 0.5
if grep -q 'dotfiles: 5 commits behind' "$stub/update-warm-rows" &&
    ! grep -q 'checking' "$stub/update-warm-rows" && [[ ! -e $stub/update-warm-full ]]; then
    pass "the Update page serves a warm cache without a full check"
else
    fail "warm update rows: $(cat "$stub/update-warm-rows" 2>/dev/null) full=$(cat "$stub/update-warm-full" 2>/dev/null)"
fi

# shellcheck disable=SC2016 # the stub expands $1 at its own runtime
printf '#!/bin/sh
case "$1" in
    --cached) exit 1 ;;
    *) sleep 0.3; echo "2 commits behind" ;;
esac
' >"$stub/dotfiles-update-check.sh"
chmod +x "$stub/dotfiles-update-check.sh"
rm -f "$stub/update-cold-rows" "$stub/update-cold-notify"
(
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/update-cold-rows"; return 1; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/update-cold-notify"; }
    update_page
)
# The menu is up before the background check answers: the row reads
# "checking…" and the notification arrives afterwards.
for _ in {1..50}; do
    [[ -s $stub/update-cold-notify ]] && break
    sleep 0.1
done
if grep -q 'dotfiles: checking' "$stub/update-cold-rows" &&
    grep -q 'dotfiles: 2 commits behind' "$stub/update-cold-notify"; then
    pass "a cold cache shows checking… and the background check notifies"
else
    fail "cold update: rows=$(cat "$stub/update-cold-rows" 2>/dev/null) notify=$(cat "$stub/update-cold-notify" 2>/dev/null)"
fi

# The Update page pulls the repo without installer flags and never runs
# install.sh itself; the "Apply configs" row is gone (056: the control center
# installs nothing — the Installer row opens the menu).
# shellcheck disable=SC2016 # the stub expands $1 at its own runtime
printf '#!/bin/sh\ncase "$1" in\n  --cached) echo "5 commits behind" ;;\n  *) exit 1 ;;\nesac\n' >"$stub/dotfiles-update-check.sh"
chmod +x "$stub/dotfiles-update-check.sh"
rm -f "$stub/update-pull-rows" "$stub/update-pull-terminal"
(
    # shellcheck disable=SC2329
    pick_icon() {
        if [[ ! -e $stub/update-pull-rows ]]; then
            printf '%s\n' "$@" >"$stub/update-pull-rows"
            printf '%s\n' "Pull repo"
            return 0
        fi
        return 1
    }
    # shellcheck disable=SC2329
    notify() { :; }
    # shellcheck disable=SC2329
    run_terminal() { printf '%s\n' "$*" >"$stub/update-pull-terminal"; }
    update_page
)
if grep -q '|Pull repo' "$stub/update-pull-rows" &&
    ! grep -q 'Apply configs' "$stub/update-pull-rows" &&
    grep -q 'pull --ff-only' "$stub/update-pull-terminal" &&
    ! grep -q 'install.sh' "$stub/update-pull-terminal"; then
    pass "the Update page pulls the repo and never shells out to install.sh"
else
    fail "update pull: rows=$(cat "$stub/update-pull-rows" 2>/dev/null) terminal=$(cat "$stub/update-pull-terminal" 2>/dev/null)"
fi

# The Configuration page gates the Display row on the session cache: a warm
# cache shows the row, a cold cache hides it and warms it in the background
# without stalling the menu.
printf '#!/bin/sh
printf "%%s\\n" "$*" >>"%s/ddc-warm-calls"
case "$*" in
    "available --cached") exit 0 ;;
esac
exit 1
' "$stub" >"$stub/ddc-display.sh"
chmod +x "$stub/ddc-display.sh"
rm -f "$stub/cfg-warm-rows" "$stub/ddc-warm-calls" "$stub/cfg-warm-notify"
(
    # shellcheck disable=SC2329
    host_is_laptop() { return 1; }
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/cfg-warm-rows"; return 1; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/cfg-warm-notify"; }
    configuration_page
)
# Give a wrongly spawned background probe a moment to log its call before
# the negative assertions.
sleep 0.5
if grep -q '|Display' "$stub/cfg-warm-rows" &&
    ! grep -qx 'available' "$stub/ddc-warm-calls" &&
    [[ ! -e $stub/cfg-warm-notify ]]; then
    pass "a warm DDC cache shows the Display row without a background probe"
else
    fail "warm ddc: rows=$(cat "$stub/cfg-warm-rows" 2>/dev/null) calls=$(cat "$stub/ddc-warm-calls" 2>/dev/null)"
fi

printf '#!/bin/sh
printf "%%s\\n" "$*" >>"%s/ddc-cold-calls"
case "$*" in
    "available --cached") exit 1 ;;
    available) sleep 0.2; exit 0 ;;
esac
exit 1
' "$stub" >"$stub/ddc-display.sh"
chmod +x "$stub/ddc-display.sh"
rm -f "$stub/cfg-cold-rows" "$stub/cfg-cold-notify" "$stub/ddc-cold-calls"
(
    # shellcheck disable=SC2329
    host_is_laptop() { return 1; }
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/cfg-cold-rows"; return 1; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/cfg-cold-notify"; }
    configuration_page
)
for _ in {1..50}; do
    [[ -s $stub/cfg-cold-notify ]] && break
    sleep 0.1
done
if grep -q 'available --cached' "$stub/ddc-cold-calls" &&
    ! grep -q '|Display' "$stub/cfg-cold-rows" &&
    grep -q 'External displays ready' "$stub/cfg-cold-notify"; then
    pass "a cold DDC cache hides the Display row and warms it in the background"
else
    fail "cold ddc: rows=$(cat "$stub/cfg-cold-rows" 2>/dev/null) calls=$(cat "$stub/ddc-cold-calls" 2>/dev/null) notify=$(cat "$stub/cfg-cold-notify" 2>/dev/null)"
fi

# --- Wi-Fi/Bluetooth connect notifies instead of a terminal (task 072) -------

# The connect rows used to open a held terminal (`nmcli ... --ask`,
# `bluetoothctl connect`). They run in-process now: the picker stays SSID-only,
# a cached scan answers the security question, a secured network takes the
# password from a masked rofi prompt, and run_and_notify reports the result.

# shellcheck disable=SC2016 # the stub expands %s and $* at its own runtime
printf '#!/bin/sh
printf "%%s\\n" "$*" >>"%s/wc-calls"
case "$*" in
    *"wifi list --rescan yes"*) printf "HomeNet\\nOfficeNet\\n" ;;
    *"SSID,SECURITY"*) printf "HomeNet:WPA2\\nOfficeNet:\\n" ;;
    *"connection show"*) echo "${PROFILES:-}" ;;
    *"wifi connect"*)
        [ -n "${WC_CONNECT_FAIL:-}" ] && { echo "Error: Connection activation failed: No valid secrets" >&2; exit 1; }
        exit 0 ;;
esac
' "$stub" >"$stub/nmcli"
chmod +x "$stub/nmcli"

rm -f "$stub/wc-calls" "$stub/wc-notes" "$stub/wc-terminal" "$stub/wc-ask"
(
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/wc-notes"; }
    # shellcheck disable=SC2329
    rofi_pick() { printf '%s\n' "HomeNet"; }
    # shellcheck disable=SC2329
    ask_text() { printf '%s\n' "$*" >"$stub/wc-ask"; printf '%s\n' "s3cret"; }
    # shellcheck disable=SC2329 # the real helper would spawn rofi
    rofi_loading_start() { :; }
    # shellcheck disable=SC2329
    rofi_loading_stop() { :; }
    # shellcheck disable=SC2329 # a call here means the terminal regression is back
    run_terminal() { printf '%s\n' "$*" >"$stub/wc-terminal"; }
    wifi_connect
)
if grep -qxF 'device wifi connect HomeNet password s3cret' "$stub/wc-calls" &&
    grep -qxF -- '--password Wi-Fi password for HomeNet' "$stub/wc-ask" &&
    [[ ! -e $stub/wc-terminal ]] &&
    grep -q 'Wi-Fi connected' "$stub/wc-notes"; then
    pass "a secured Wi-Fi connect asks for the password via rofi and notifies"
else
    fail "secured Wi-Fi connect: calls=$(cat "$stub/wc-calls" 2>/dev/null) ask=$(cat "$stub/wc-ask" 2>/dev/null) notes=$(cat "$stub/wc-notes" 2>/dev/null)"
fi

rm -f "$stub/wc-calls" "$stub/wc-notes" "$stub/wc-ask"
(
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/wc-notes"; }
    # shellcheck disable=SC2329
    rofi_pick() { printf '%s\n' "OfficeNet"; }
    # shellcheck disable=SC2329 # an open network must not reach the prompt
    ask_text() { printf 'asked\n' >"$stub/wc-ask"; }
    # shellcheck disable=SC2329 # the real helper would spawn rofi
    rofi_loading_start() { :; }
    # shellcheck disable=SC2329
    rofi_loading_stop() { :; }
    # shellcheck disable=SC2329
    run_terminal() { printf '%s\n' "$*" >"$stub/wc-terminal"; }
    wifi_connect
)
if grep -qxF 'device wifi connect OfficeNet' "$stub/wc-calls" &&
    ! grep -q 'password' "$stub/wc-calls" &&
    [[ ! -e $stub/wc-ask ]] &&
    grep -q 'Wi-Fi connected' "$stub/wc-notes"; then
    pass "an open Wi-Fi connect skips the password prompt"
else
    fail "open Wi-Fi connect: calls=$(cat "$stub/wc-calls" 2>/dev/null) ask=$(cat "$stub/wc-ask" 2>/dev/null)"
fi

rm -f "$stub/wc-calls" "$stub/wc-notes"
(
    # shellcheck disable=SC2030 # WC_CONNECT_FAIL is scoped to this subshell
    export WC_CONNECT_FAIL=1
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/wc-notes"; }
    # shellcheck disable=SC2329
    rofi_pick() { printf '%s\n' "HomeNet"; }
    # shellcheck disable=SC2329
    ask_text() { printf '%s\n' "s3cret"; }
    # shellcheck disable=SC2329 # the real helper would spawn rofi
    rofi_loading_start() { :; }
    # shellcheck disable=SC2329
    rofi_loading_stop() { :; }
    # shellcheck disable=SC2329
    run_terminal() { printf '%s\n' "$*" >"$stub/wc-terminal"; }
    wifi_connect
)
if grep -q 'Wi-Fi connected failed' "$stub/wc-notes" &&
    grep -q 'No valid secrets' "$stub/wc-notes"; then
    pass "a failed Wi-Fi connect notifies with nmcli's reason"
else
    fail "failed Wi-Fi connect: notes=$(cat "$stub/wc-notes" 2>/dev/null)"
fi

# A network connected before has a saved profile carrying its secrets: the
# connect must not ask for the password again (the old --ask asked only when
# secrets were missing).
rm -f "$stub/wc-calls" "$stub/wc-notes" "$stub/wc-ask"
(
    # shellcheck disable=SC2030 # PROFILES is scoped to this subshell
    export PROFILES=HomeNet
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/wc-notes"; }
    # shellcheck disable=SC2329
    rofi_pick() { printf '%s\n' "HomeNet"; }
    # shellcheck disable=SC2329 # a saved profile must not reach the prompt
    ask_text() { printf 'asked\n' >"$stub/wc-ask"; }
    # shellcheck disable=SC2329 # the real helper would spawn rofi
    rofi_loading_start() { :; }
    # shellcheck disable=SC2329
    rofi_loading_stop() { :; }
    # shellcheck disable=SC2329
    run_terminal() { printf '%s\n' "$*" >"$stub/wc-terminal"; }
    wifi_connect
)
if grep -qxF 'device wifi connect HomeNet' "$stub/wc-calls" &&
    ! grep -q 'password' "$stub/wc-calls" &&
    [[ ! -e $stub/wc-ask ]] &&
    grep -q 'Wi-Fi connected' "$stub/wc-notes"; then
    pass "a saved Wi-Fi profile connects without asking for the password"
else
    fail "saved Wi-Fi profile: calls=$(cat "$stub/wc-calls" 2>/dev/null) ask=$(cat "$stub/wc-ask" 2>/dev/null) notes=$(cat "$stub/wc-notes" 2>/dev/null)"
fi

# --- Wi-Fi SSIDs with ":" or "\" connect under their real name (task 135) -----

# nmcli -t backslash-escapes ":" and "\" in every field, so the picker lists
# "Home\:Net" for "Home:Net" and "Back\\slash" for "Back\slash". The connect
# must use the real SSID, and the SECURITY lookup must not split at the
# escaped colon (the old awk -F: $1 == ssid never matched such a row).

# The stub answers the escaped form nmcli really emits (verified against the
# NetworkManager 1.58.1 source); the exact bytes travel through the env.
WC2_LIST="$(printf 'Home\\:Net\nBack\\\\slash\n')"
WC2_SEC="$(printf 'Home\\:Net:WPA2\nBack\\\\slash:\n')"

# shellcheck disable=SC2016 # the stub expands %s and $* at its own runtime
printf '#!/bin/sh
printf "%%s\\n" "$*" >>"%s/wc2-calls"
case "$*" in
    *"wifi list --rescan yes"*) printf "%%s\\n" "$WC2_LIST" ;;
    *"SSID,SECURITY"*) printf "%%s\\n" "$WC2_SEC" ;;
    *"connection show"*) printf "%%s\\n" "${WC2_PROFILES:-}" ;;
    *"wifi connect"*) exit 0 ;;
esac
' "$stub" >"$stub/nmcli"
chmod +x "$stub/nmcli"

rm -f "$stub/wc2-calls" "$stub/wc2-notes" "$stub/wc2-ask" "$stub/wc2-terminal"
(
    export WC2_LIST WC2_SEC
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/wc2-notes"; }
    # shellcheck disable=SC2329
    rofi_pick() { printf '%s\n' 'Home\:Net'; }
    # shellcheck disable=SC2329
    ask_text() { printf '%s\n' "$*" >"$stub/wc2-ask"; printf '%s\n' "s3cret"; }
    # shellcheck disable=SC2329 # the real helper would spawn rofi
    rofi_loading_start() { :; }
    # shellcheck disable=SC2329
    rofi_loading_stop() { :; }
    # shellcheck disable=SC2329 # a call here means the terminal regression is back
    run_terminal() { printf '%s\n' "$*" >"$stub/wc2-terminal"; }
    wifi_connect
)
if grep -qxF 'device wifi connect Home:Net password s3cret' "$stub/wc2-calls" &&
    grep -qxF -- '--password Wi-Fi password for Home:Net' "$stub/wc2-ask" &&
    grep -q 'Wi-Fi connected' "$stub/wc2-notes" &&
    [[ ! -e $stub/wc2-terminal ]]; then
    pass "a Wi-Fi SSID with a colon connects under its real name and finds its security"
else
    fail "colon SSID: calls=$(cat "$stub/wc2-calls" 2>/dev/null) ask=$(cat "$stub/wc2-ask" 2>/dev/null) notes=$(cat "$stub/wc2-notes" 2>/dev/null)"
fi

rm -f "$stub/wc2-calls" "$stub/wc2-notes" "$stub/wc2-ask" "$stub/wc2-terminal"
(
    export WC2_LIST WC2_SEC
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/wc2-notes"; }
    # shellcheck disable=SC2329
    rofi_pick() { printf '%s\n' 'Back\\slash'; }
    # shellcheck disable=SC2329 # an open network must not reach the prompt
    ask_text() { printf 'asked\n' >"$stub/wc2-ask"; }
    # shellcheck disable=SC2329 # the real helper would spawn rofi
    rofi_loading_start() { :; }
    # shellcheck disable=SC2329
    rofi_loading_stop() { :; }
    # shellcheck disable=SC2329 # a call here means the terminal regression is back
    run_terminal() { printf '%s\n' "$*" >"$stub/wc2-terminal"; }
    wifi_connect
)
if grep -qxF 'device wifi connect Back\slash' "$stub/wc2-calls" &&
    ! grep -q 'password' "$stub/wc2-calls" &&
    [[ ! -e $stub/wc2-ask ]] &&
    [[ ! -e $stub/wc2-terminal ]]; then
    pass "a Wi-Fi SSID with a backslash connects under its real name"
else
    fail "backslash SSID: calls=$(cat "$stub/wc2-calls" 2>/dev/null) ask=$(cat "$stub/wc2-ask" 2>/dev/null)"
fi

# A saved profile is listed by `connection show` in the escaped form too: the
# saved-profile fast path must match the real SSID against it.
rm -f "$stub/wc2-calls" "$stub/wc2-notes" "$stub/wc2-ask" "$stub/wc2-terminal"
(
    export WC2_LIST WC2_SEC
    export WC2_PROFILES='Home\:Net'
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/wc2-notes"; }
    # shellcheck disable=SC2329
    rofi_pick() { printf '%s\n' 'Home\:Net'; }
    # shellcheck disable=SC2329 # a saved profile must not reach the prompt
    ask_text() { printf 'asked\n' >"$stub/wc2-ask"; }
    # shellcheck disable=SC2329 # the real helper would spawn rofi
    rofi_loading_start() { :; }
    # shellcheck disable=SC2329
    rofi_loading_stop() { :; }
    # shellcheck disable=SC2329 # a call here means the terminal regression is back
    run_terminal() { printf '%s\n' "$*" >"$stub/wc2-terminal"; }
    wifi_connect
)
if grep -qxF 'device wifi connect Home:Net' "$stub/wc2-calls" &&
    ! grep -q 'password' "$stub/wc2-calls" &&
    [[ ! -e $stub/wc2-ask ]] &&
    [[ ! -e $stub/wc2-terminal ]]; then
    pass "a saved profile with a colon in its name connects without asking again"
else
    fail "saved colon profile: calls=$(cat "$stub/wc2-calls" 2>/dev/null) ask=$(cat "$stub/wc2-ask" 2>/dev/null)"
fi

# shellcheck disable=SC2016 # the stub expands %s and $* at its own runtime
printf '#!/bin/sh
printf "%%s\\n" "$*" >>"%s/bc-calls"
case "$*" in
    *"scan on"*) exit 0 ;;
    devices) printf "Device AA:BB:CC:DD:EE:FF Headphones\\n" ;;
    connect*) exit 0 ;;
esac
' "$stub" >"$stub/bluetoothctl"
chmod +x "$stub/bluetoothctl"

rm -f "$stub/bc-calls" "$stub/bc-notes" "$stub/bc-terminal"
(
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/bc-notes"; }
    # shellcheck disable=SC2329
    rofi_pick() { printf '%s\n' "AA:BB:CC:DD:EE:FF Headphones"; }
    # shellcheck disable=SC2329 # the real helper would spawn rofi
    rofi_loading_start() { :; }
    # shellcheck disable=SC2329
    rofi_loading_stop() { :; }
    # shellcheck disable=SC2329 # a call here means the terminal regression is back
    run_terminal() { printf '%s\n' "$*" >"$stub/bc-terminal"; }
    bluetooth_connect
)
if grep -qxF 'connect AA:BB:CC:DD:EE:FF' "$stub/bc-calls" &&
    [[ ! -e $stub/bc-terminal ]] &&
    grep -q 'Bluetooth connected' "$stub/bc-notes"; then
    pass "a Bluetooth connect runs without a terminal and notifies"
else
    fail "Bluetooth connect: calls=$(cat "$stub/bc-calls" 2>/dev/null) notes=$(cat "$stub/bc-notes" 2>/dev/null)"
fi

# The Status rows used to hold a terminal on `nmcli device status` /
# `bluetoothctl show`; they render read-only in rofi now.

printf '#!/bin/sh
case "$*" in
    *"device status"*) printf "wlan0:wifi:connected:HomeNet\\nlo:loopback:unmanaged:--\\n" ;;
    *) exit 0 ;;
esac
' >"$stub/nmcli"
chmod +x "$stub/nmcli"
rm -f "$stub/wifi-status-rows" "$stub/wifi-status-notify" "$stub/wc-terminal"
(
    # shellcheck disable=SC2329
    wifi_hardware_present() { return 0; }
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "Status"; }
    # shellcheck disable=SC2329 # captures the rendered rows
    show_info() { printf '%s\n' "$*" >"$stub/wifi-status-rows"; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/wifi-status-notify"; }
    # shellcheck disable=SC2329 # a call here means the terminal regression is back
    run_terminal() { printf '%s\n' "$*" >"$stub/wc-terminal"; }
    wifi_page
)
if grep -q 'wlan0 · wifi · connected · HomeNet' "$stub/wifi-status-rows" &&
    [[ ! -e $stub/wc-terminal ]]; then
    pass "the Wi-Fi Status row renders device rows in rofi"
else
    fail "Wi-Fi status: rows=$(cat "$stub/wifi-status-rows" 2>/dev/null) terminal=$(cat "$stub/wc-terminal" 2>/dev/null)"
fi

printf '#!/bin/sh
case "$*" in
    show) printf "Controller 00:11:22:33:44:55 (public)\\n\\tName: testbox\\n\\tAlias: testbox\\n\\tPowered: yes\\n\\tDiscoverable: no\\n\\tPairable: yes\\n\\tClass: 0x00000000 (00:00:00)\\n" ;;
    *) exit 0 ;;
esac
' >"$stub/bluetoothctl"
chmod +x "$stub/bluetoothctl"
rm -f "$stub/bt-status-rows" "$stub/bt-status-notify" "$stub/bc-terminal"
(
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "Status"; }
    # shellcheck disable=SC2329 # captures the rendered rows
    show_info() { printf '%s\n' "$*" >"$stub/bt-status-rows"; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/bt-status-notify"; }
    # shellcheck disable=SC2329 # a call here means the terminal regression is back
    run_terminal() { printf '%s\n' "$*" >"$stub/bc-terminal"; }
    bluetooth_page
)
if grep -q 'Powered: yes' "$stub/bt-status-rows" &&
    grep -q 'Name: testbox' "$stub/bt-status-rows" &&
    ! grep -q 'Class:' "$stub/bt-status-rows" &&
    [[ ! -e $stub/bc-terminal ]]; then
    pass "the Bluetooth Status row renders controller fields in rofi"
else
    fail "Bluetooth status: rows=$(cat "$stub/bt-status-rows" 2>/dev/null) terminal=$(cat "$stub/bc-terminal" 2>/dev/null)"
fi

# The Menu page's float-mode row follows the gamemode pattern: gated on the
# helper, the label follows the helper's is-on (state file plus the live
# rule), the row calls toggle. The stub answers is-on from the state file
# the tests drive below.
# shellcheck disable=SC2016 # the stub expands $* and the path at its runtime
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/float-calls"\ncase "$1" in\n    is-on) [ -e "%s/float-state/hypr-float.conf" ] && exit 0; exit 1 ;;\nesac\nexit 0\n' "$stub" "$stub" \
    >"$stub/hypr-float.sh"
chmod +x "$stub/hypr-float.sh"
mkdir -p "$stub/float-state" "$stub/float-empty-bin"

rm -f "$stub/float-calls" "$stub/float-rows" "$stub/float-notes" "$stub/float-picked"
(
    # shellcheck disable=SC2034 # read by float_label
    STATE_DIR="$stub/float-state"
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/float-rows"; return 1; }
    # shellcheck disable=SC2329
    pgrep() { return 1; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/float-notes"; }
    menu_page
) >/dev/null
if grep -q 'Enable float mode' "$stub/float-rows" &&
    ! grep -q 'Disable float mode' "$stub/float-rows" &&
    grep -qxF 'is-on' "$stub/float-calls"; then
    pass "the Menu page offers float mode while it is off, asked of the helper"
else
    fail "float mode row (off state): rows=$(cat "$stub/float-rows" 2>/dev/null) calls=$(cat "$stub/float-calls" 2>/dev/null)"
fi

touch "$stub/float-state/hypr-float.conf"
rm -f "$stub/float-rows"
(
    # shellcheck disable=SC2034 # read by float_label
    STATE_DIR="$stub/float-state"
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/float-rows"; return 1; }
    # shellcheck disable=SC2329
    pgrep() { return 1; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/float-notes"; }
    menu_page
) >/dev/null
if grep -q 'Disable float mode' "$stub/float-rows" &&
    ! grep -q 'Enable float mode' "$stub/float-rows"; then
    pass "the float mode label flips while the mode is on"
else
    fail "float mode label (on state): $(cat "$stub/float-rows" 2>/dev/null)"
fi
rm -f "$stub/float-state/hypr-float.conf"

# Without the helper the row must vanish; the empty PATH also keeps the host's
# ~/.local/bin (which carries the real helper) out of the picture.
rm -f "$stub/float-rows"
(
    # shellcheck disable=SC2123 # deliberately a one-directory PATH
    PATH="$stub/float-empty-bin"
    # shellcheck disable=SC2034 # read by float_label
    STATE_DIR="$stub/float-state"
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/float-rows"; return 1; }
    # shellcheck disable=SC2329
    pgrep() { return 1; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/float-notes"; }
    menu_page
) >/dev/null
if [[ -e $stub/float-rows ]] && ! grep -q 'float mode' "$stub/float-rows"; then
    pass "the float mode row hides without hypr-float.sh"
else
    fail "float mode row without the helper: $(cat "$stub/float-rows" 2>/dev/null)"
fi

rm -f "$stub/float-calls" "$stub/float-notes" "$stub/float-picked"
(
    # shellcheck disable=SC2034 # read by float_label
    STATE_DIR="$stub/float-state"
    # shellcheck disable=SC2329
    pick_icon() {
        [[ -e $stub/float-picked ]] && return 1
        : >"$stub/float-picked"
        printf '%s\n' "Enable float mode"
    }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/float-notes"; }
    menu_page
) >/dev/null
if grep -qxF 'toggle' "$stub/float-calls" &&
    grep -q 'Float mode toggled' "$stub/float-notes"; then
    pass "the float mode row calls hypr-float.sh toggle and notifies"
else
    fail "float mode toggle: calls=$(cat "$stub/float-calls" 2>/dev/null) notes=$(cat "$stub/float-notes" 2>/dev/null)"
fi

# --- Features page (task 105) --------------------------------------------------

# The page list carries every top-level page (Features since task 105,
# Configs since task 182, Disks since task 194).
if [[ $(control_center_pages | wc -l) == 11 ]] &&
    grep -qx Features <<<"$(control_center_pages)" &&
    grep -qx Configs <<<"$(control_center_pages)" &&
    grep -qx Disks <<<"$(control_center_pages)"; then
    pass "the control center lists eleven pages including Features, Configs and Disks"
else
    fail "page list: $(control_center_pages | tr '\n' ' ')"
fi

# Helper stubs so every Features row renders deterministically, whatever the
# host has on PATH.
for helper in dunstctl gamemode.sh rofimoji record.sh greeter.sh lid-handler.sh; do
    printf '#!/bin/sh\nexit 0\n' >"$stub/$helper"
    chmod +x "$stub/$helper"
done
# The gamemode.sh stub also answers is-on for the Menu label row and logs
# every call: no state file here (the tests drive feat-state), so is-on
# exits 1 → "Enable game mode".
# shellcheck disable=SC2016 # the stub expands $* and the path at its runtime
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/gamemode-calls"\ncase "$1" in is-on) exit 1 ;; esac\nexit 0\n' "$stub" \
    >"$stub/gamemode.sh"
chmod +x "$stub/gamemode.sh"

# systemctl answers the four unit queries the page makes: the units exist,
# battery-alert.service is enabled, psd and udiskie are not.
# shellcheck disable=SC2016 # the stub expands $* and %s at its own runtime
printf '#!/bin/sh
printf "%%s\\n" "$*" >>"%s/systemctl-calls"
case "$*" in
    *"list-unit-files --no-legend swayosd-server.service"*) echo "swayosd-server.service enabled disabled" ;;
    *"list-unit-files --no-legend battery-alert.service"*) echo "battery-alert.service enabled disabled" ;;
    *"list-unit-files --no-legend psd.service"*) echo "psd.service enabled disabled" ;;
    *"list-unit-files --no-legend udiskie.service"*) echo "udiskie.service enabled disabled" ;;
    *"is-enabled battery-alert.service"*) exit 0 ;;
    *"is-enabled psd.service"*) exit 1 ;;
    *"is-enabled udiskie.service"*) exit 1 ;;
esac
exit 0
' "$stub" >"$stub/systemctl"
chmod +x "$stub/systemctl"
# hyprctl logs every call when HYPRCTL_LOG points somewhere.
# shellcheck disable=SC2016 # the stub expands $* and ${HYPRCTL_LOG} at run time
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"${HYPRCTL_LOG:-/dev/null}"\n' \
    >"$stub/hyprctl"
chmod +x "$stub/hyprctl"

# Every row renders, labelled from its own state: state-file features start
# enabled ("Disable X"), service rows follow the unit's enabled state, and
# the workspace label follows the (absent) symlink.
rm -rf "$stub/feat-home" "$stub/feat-state" "$stub/features-full-rows"
mkdir -p "$stub/feat-state"
(
    # shellcheck disable=SC2034 # read by the row labels
    REAL_HOME="$stub/feat-home"
    # shellcheck disable=SC2034
    STATE_DIR="$stub/feat-state"
    # shellcheck disable=SC2329
    host_is_laptop() { return 0; }
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/features-full-rows"; return 1; }
    # shellcheck disable=SC2329
    notify() { :; }
    features_page
) >/dev/null
missing=0
for label in "Disable idle" "Disable OSD" \
    "Disable emoji picker" "Disable screen recording" "Disable startup lock" \
    "Disable lid handling" "Disable battery alerts" "Enable RAM cache" \
    "Enable automounting" "Use plugin workspaces"; do
    grep -qF -- "$label" "$stub/features-full-rows" || missing=1
done
# The four quick toggles moved to the Menu page (task 181): Features must not
# list them anymore.
moved=0
for label in "Pause notifications" "Disable night light" \
    "Enable game mode" "Enable float mode"; do
    grep -qF -- "$label" "$stub/features-full-rows" && moved=1
done
if ((missing == 0 && moved == 0)); then
    pass "the Features page lists every remaining toggle row with its state label"
else
    fail "the Features page rows are wrong: $(cat "$stub/features-full-rows" 2>/dev/null)"
fi

# The Menu carries the four frequent quick toggles (task 181) and still none
# of the other feature rows. The game-mode row must ask the helper (is-on),
# not read the state file directly — the label follows the live state.
rm -f "$stub/menu-rows-toggles" "$stub/gamemode-calls"
(
    # shellcheck disable=SC2034 # read by the row labels
    REAL_HOME="$stub/feat-home"
    # shellcheck disable=SC2034
    STATE_DIR="$stub/feat-state"
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/menu-rows-toggles"; return 1; }
    # shellcheck disable=SC2329
    notify() { :; }
    menu_page
) >/dev/null
menu_rows="$(cat "$stub/menu-rows-toggles" 2>/dev/null)"
missing=0
for label in "Pause notifications" "Disable night light" \
    "Enable game mode" "Enable float mode"; do
    grep -qF -- "$label" <<<"$menu_rows" || missing=1
done
if ((missing == 0)) &&
    grep -qxF 'is-on' "$stub/gamemode-calls" 2>/dev/null &&
    ! grep -Eq 'idle|OSD|emoji|screen recording|startup lock|lid handling|battery|RAM cache|automounting|workspaces' \
        <<<"$menu_rows"; then
    pass "the Menu carries the four quick toggles and no other feature rows"
else
    fail "menu quick toggles: $menu_rows (gamemode calls: $(cat "$stub/gamemode-calls" 2>/dev/null))"
fi

# feature_state reads ENABLED=0 (absent = enabled), feature_flip stores the
# flipped value and prints it, feature_label follows the state.
rm -rf "$stub/feat-helpers"
mkdir -p "$stub/feat-helpers"
(
    # shellcheck disable=SC2034 # read by the helpers
    STATE_DIR="$stub/feat-helpers"
    [[ $(feature_state osd) == 1 ]] || exit 11
    printf 'ENABLED=0\n' >"$STATE_DIR/osd.conf"
    [[ $(feature_state osd) == 0 ]] || exit 12
    [[ $(feature_flip osd) == 1 ]] || exit 13
    [[ $(<"$STATE_DIR/osd.conf") == "ENABLED=1" ]] || exit 14
    [[ $(feature_flip osd) == 0 ]] || exit 15
    [[ $(<"$STATE_DIR/osd.conf") == "ENABLED=0" ]] || exit 16
    [[ $(feature_label osd OSD) == "Enable OSD" ]] || exit 17
    [[ $(feature_flip osd) == 1 && $(feature_label osd OSD) == "Disable OSD" ]] || exit 18
)
rc=$?
if ((rc == 0)); then
    pass "feature_state, feature_flip and feature_label round-trip"
else
    fail "feature helpers failed at step $rc"
fi

# guarded_toggle flips the state file, reloads Hyprland and reports; the
# second call flips back (idempotent round-trip).
rm -rf "$stub/guard-state" "$stub/guard-notes" "$stub/guard-hyprctl"
mkdir -p "$stub/guard-state"
(
    # shellcheck disable=SC2034 # read by guarded_toggle
    STATE_DIR="$stub/guard-state"
    export HYPRCTL_LOG="$stub/guard-hyprctl"
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/guard-notes"; }
    guarded_toggle "Emoji picker" emoji || exit 11
    [[ $(<"$stub/guard-state/emoji.conf") == "ENABLED=0" ]] || exit 12
    grep -qx reload "$stub/guard-hyprctl" || exit 13
    grep -q "Emoji picker disabled" "$stub/guard-notes" || exit 14
    guarded_toggle "Emoji picker" emoji || exit 15
    [[ $(<"$stub/guard-state/emoji.conf") == "ENABLED=1" ]] || exit 16
    grep -q "Emoji picker enabled" "$stub/guard-notes" || exit 17
)
rc=$?
if ((rc == 0)); then
    pass "guarded_toggle flips the state, reloads and reports both ways"
else
    fail "guarded_toggle failed at step $rc"
fi

# The greeter guard runs at Hyprland start: no reload, and the notification
# says the change takes effect at the next login.
rm -rf "$stub/greeter-state" "$stub/greeter-notes" "$stub/greeter-hyprctl"
mkdir -p "$stub/greeter-state"
(
    # shellcheck disable=SC2034 # read by greeter_toggle
    STATE_DIR="$stub/greeter-state"
    export HYPRCTL_LOG="$stub/greeter-hyprctl"
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/greeter-notes"; }
    greeter_toggle || exit 11
    [[ $(<"$stub/greeter-state/greeter.conf") == "ENABLED=0" ]] || exit 12
    grep -q "takes effect at the next login" "$stub/greeter-notes" || exit 13
    [[ ! -e $stub/greeter-hyprctl ]] || exit 14
    # back on: the state flips, still no reload
    greeter_toggle || exit 15
    [[ $(<"$stub/greeter-state/greeter.conf") == "ENABLED=1" ]] || exit 16
    grep -q "Startup lock enabled — takes effect at the next login" "$stub/greeter-notes" || exit 17
    [[ ! -e $stub/greeter-hyprctl ]] || exit 18
)
rc=$?
if ((rc == 0)); then
    pass "greeter_toggle records the state without a reload and says next login"
else
    fail "greeter_toggle failed at step $rc"
fi

# service_toggle flips the unit through systemctl: enabled -> disable --now,
# disabled -> enable --now, each with a notification.
rm -f "$stub/systemctl-calls" "$stub/svc-notes"
(
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/svc-notes"; }
    service_toggle "Battery alerts" battery-alert.service || exit 11
    grep -q -- '--user disable --now battery-alert.service' "$stub/systemctl-calls" || exit 12
    grep -q "Battery alerts disabled" "$stub/svc-notes" || exit 13
    service_toggle "RAM cache" psd.service || exit 14
    grep -q -- '--user enable --now psd.service' "$stub/systemctl-calls" || exit 15
    grep -q "RAM cache enabled" "$stub/svc-notes" || exit 16
    service_toggle "Automounting" udiskie.service || exit 17
    grep -q -- '--user enable --now udiskie.service' "$stub/systemctl-calls" || exit 18
    grep -q "Automounting enabled" "$stub/svc-notes" || exit 19
)
rc=$?
if ((rc == 0)); then
    pass "service_toggle drives enable/disable --now and reports both ways"
else
    fail "service_toggle failed at step $rc"
fi

# OSD has two halves: the state file flips, the unit follows it, and the
# binds reload.
rm -rf "$stub/osd-state" "$stub/osd-notes" "$stub/osd-hyprctl"
mkdir -p "$stub/osd-state"
: >"$stub/systemctl-calls"
(
    # shellcheck disable=SC2034 # read by osd_toggle
    STATE_DIR="$stub/osd-state"
    export HYPRCTL_LOG="$stub/osd-hyprctl"
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/osd-notes"; }
    osd_toggle || exit 11
    [[ $(<"$stub/osd-state/osd.conf") == "ENABLED=0" ]] || exit 12
    grep -q -- '--user disable --now swayosd-server.service' "$stub/systemctl-calls" || exit 13
    grep -qx reload "$stub/osd-hyprctl" || exit 14
    grep -q "OSD disabled" "$stub/osd-notes" || exit 15
    # and back on: the state flips, the unit follows, the binds reload
    osd_toggle || exit 16
    [[ $(<"$stub/osd-state/osd.conf") == "ENABLED=1" ]] || exit 17
    grep -q -- '--user enable --now swayosd-server.service' "$stub/systemctl-calls" || exit 18
    grep -q "OSD enabled" "$stub/osd-notes" || exit 19
)
rc=$?
if ((rc == 0)); then
    pass "osd_toggle flips the state file, the unit and the binds both ways"
else
    fail "osd_toggle failed at step $rc"
fi

# The workspace variant toggle reconciles the symlink with the state file and
# says a full restart is required; the label follows the symlink.
rm -rf "$stub/ws-home" "$stub/ws-repo" "$stub/ws-state" "$stub/ws-notes"
mkdir -p "$stub/ws-home" "$stub/ws-repo/modules/split-monitor-workspaces/plugin" \
    "$stub/ws-state"
(
    # shellcheck disable=SC2034 # read by the toggle and the label
    REAL_HOME="$stub/ws-home"
    ROOT="$stub/ws-repo"
    STATE_DIR="$stub/ws-state"
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/ws-notes"; }
    link="$stub/ws-home/.config/hypr/plugins/split-monitor-workspaces"
    # off -> on
    workspaces_variant_toggle || exit 11
    [[ -L $link ]] || exit 12
    [[ $(readlink -- "$link") == "$stub/ws-repo/modules/split-monitor-workspaces/plugin" ]] || exit 13
    [[ $(<"$stub/ws-state/workspaces-plugin.conf") == "ENABLED=1" ]] || exit 14
    grep -q "log out and back in" "$stub/ws-notes" || exit 15
    [[ $(workspaces_variant_label) == "Use native workspaces" ]] || exit 16
    # on -> off
    workspaces_variant_toggle || exit 17
    [[ ! -e $link ]] || exit 18
    [[ $(<"$stub/ws-state/workspaces-plugin.conf") == "ENABLED=0" ]] || exit 19
    [[ $(workspaces_variant_label) == "Use plugin workspaces" ]] || exit 20
    # and back on again (idempotent round-trip)
    workspaces_variant_toggle || exit 21
    [[ -L $link && $(<"$stub/ws-state/workspaces-plugin.conf") == "ENABLED=1" ]] || exit 22
)
rc=$?
if ((rc == 0)); then
    pass "the workspace variant toggle reconciles symlink, state and label"
else
    fail "workspace variant toggle failed at step $rc"
fi

# The page routes a row to its toggle: picking the emoji row flips its state
# file and notifies.
rm -rf "$stub/route-state" "$stub/route-picked" "$stub/route-notes"
mkdir -p "$stub/route-state"
(
    # shellcheck disable=SC2034 # read by feature_label
    STATE_DIR="$stub/route-state"
    # shellcheck disable=SC2329
    pick_icon() {
        [[ -e $stub/route-picked ]] && return 1
        : >"$stub/route-picked"
        printf '%s\n' "Disable emoji picker"
    }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/route-notes"; }
    features_page
) >/dev/null
if [[ $(cat "$stub/route-state/emoji.conf" 2>/dev/null) == "ENABLED=0" ]] &&
    grep -q "Emoji picker disabled" "$stub/route-notes" 2>/dev/null; then
    pass "the Features page routes a toggle row to its state flip"
else
    fail "Features routing: state=$(cat "$stub/route-state/emoji.conf" 2>/dev/null) notes=$(cat "$stub/route-notes" 2>/dev/null)"
fi

# --- Disks page (task 194) ----------------------------------------------------

# Fake disk tree: sda rotational with a by-id link, sdb rotational without
# one, sdc non-rotational (excluded from the list). The sda model file
# carries trailing spaces to prove the listing trims them. HDD_POWER_ROOT
# prefixes the sysfs and by-id trees, as in the root helper.
hdd_root="$stub/hdd-root"
mkdir -p "$hdd_root/sys/block/sda/queue" "$hdd_root/sys/block/sda/device" \
    "$hdd_root/sys/block/sdb/queue" "$hdd_root/sys/block/sdb/device" \
    "$hdd_root/sys/block/sdc/queue" "$hdd_root/dev/disk/by-id"
# The by-id links resolve through the device nodes, so the tree carries them
# as empty files, as tests/hdd-power.sh does.
: >"$hdd_root/dev/sda"
: >"$hdd_root/dev/sdb"
printf '1\n' >"$hdd_root/sys/block/sda/queue/rotational"
printf 'Fake HDD 1   \n' >"$hdd_root/sys/block/sda/device/model"
printf '1\n' >"$hdd_root/sys/block/sdb/queue/rotational"
printf 'Fake HDD 2\n' >"$hdd_root/sys/block/sdb/device/model"
printf '0\n' >"$hdd_root/sys/block/sdc/queue/rotational"
ln -s ../../sda "$hdd_root/dev/disk/by-id/ata-Fake_HDD_1"

# The stubs: hdparm answers nothing (the page only checks its presence), sudo
# logs every invocation and answers status all in the verbatim hdparm -C
# format, dunstify captures the notification text.
printf '#!/bin/sh\nexit 0\n' >"$stub/hdparm"
# shellcheck disable=SC2016 # the stub expands $* and %s at its own runtime
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/hdd-sudo-calls"\ncase "$*" in *"status all"*) printf "/dev/sda: standby\\n/dev/sdb: active/idle\\n" ;; esac\nexit 0\n' "$stub" >"$stub/sudo"
# shellcheck disable=SC2016 # the stub expands $* and %s at its own runtime
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/hdd-notes"\n' "$stub" >"$stub/dunstify"
chmod +x "$stub/hdparm" "$stub/sudo" "$stub/dunstify"

# The page lists every rotational disk of the tree: model and device name in
# one row, the non-rotational disk absent.
rm -f "$stub/hdd-rows"
(
    export HDD_POWER_ROOT="$hdd_root"
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/hdd-rows"; return 1; }
    disks_page
) >/dev/null
hdd_rows="$(cat "$stub/hdd-rows" 2>/dev/null)"
if grep -qF 'Fake HDD 1 (sda)' <<<"$hdd_rows" &&
    grep -qF 'Fake HDD 2 (sdb)' <<<"$hdd_rows" &&
    ! grep -q 'sdc' <<<"$hdd_rows"; then
    pass "the Disks page lists rotational disks with model and device name"
else
    fail "Disks rows: $hdd_rows"
fi

# The Standby now row walks the listed drives through sudo -n: only sda has a
# by-id link, so only its id is commanded and the skip counts into the
# notification.
rm -f "$stub/hdd-sudo-calls" "$stub/hdd-notes" "$stub/hdd-picked-standby"
(
    export HDD_POWER_ROOT="$hdd_root"
    # shellcheck disable=SC2329
    pick_icon() {
        [[ -e $stub/hdd-picked-standby ]] && return 1
        : >"$stub/hdd-picked-standby"
        printf '%s\n' "Standby now"
    }
    disks_page
) >/dev/null
sudo_calls="$(cat "$stub/hdd-sudo-calls" 2>/dev/null)"
if grep -qxF -- '-n /usr/local/sbin/dotfiles-hdd-power sleep ata-Fake_HDD_1' <<<"$sudo_calls" &&
    grep -qF 'HDD standby: disks spun down (1 skipped, no drive id)' "$stub/hdd-notes" 2>/dev/null; then
    pass "the Standby now row commands each drive id over sudo -n and notifies"
else
    fail "Standby now: calls=$sudo_calls notes=$(cat "$stub/hdd-notes" 2>/dev/null)"
fi

# The Power state row asks the helper for every disk and notifies the states.
rm -f "$stub/hdd-sudo-calls" "$stub/hdd-notes" "$stub/hdd-picked-state"
(
    export HDD_POWER_ROOT="$hdd_root"
    # shellcheck disable=SC2329
    pick_icon() {
        [[ -e $stub/hdd-picked-state ]] && return 1
        : >"$stub/hdd-picked-state"
        printf '%s\n' "Power state"
    }
    disks_page
) >/dev/null
sudo_calls="$(cat "$stub/hdd-sudo-calls" 2>/dev/null)"
if grep -qxF -- '-n /usr/local/sbin/dotfiles-hdd-power status all' <<<"$sudo_calls" &&
    grep -qF 'HDD power state: /dev/sda: standby; /dev/sdb: active/idle' "$stub/hdd-notes" 2>/dev/null; then
    pass "the Power state row notifies the helper's states"
else
    fail "Power state: calls=$sudo_calls notes=$(cat "$stub/hdd-notes" 2>/dev/null)"
fi

# A failing helper call notifies its error text, exit code included.
# shellcheck disable=SC2016 # the stub expands $* and %s at its own runtime
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/hdd-sudo-calls"\nprintf "sudo: a password is required\\n" >&2\nexit 1\n' "$stub" >"$stub/sudo"
chmod +x "$stub/sudo"
rm -f "$stub/hdd-sudo-calls" "$stub/hdd-notes" "$stub/hdd-picked-fail"
(
    export HDD_POWER_ROOT="$hdd_root"
    # shellcheck disable=SC2329
    pick_icon() {
        [[ -e $stub/hdd-picked-fail ]] && return 1
        : >"$stub/hdd-picked-fail"
        printf '%s\n' "Standby now"
    }
    disks_page
) >/dev/null
if grep -qF 'HDD standby failed: ata-Fake_HDD_1: sudo: a password is required' "$stub/hdd-notes" 2>/dev/null; then
    pass "a failing helper call notifies its error text"
else
    fail "standby failure: notes=$(cat "$stub/hdd-notes" 2>/dev/null)"
fi

# The Power state row notifies a failing query the same way.
rm -f "$stub/hdd-sudo-calls" "$stub/hdd-notes" "$stub/hdd-picked-state-fail"
(
    export HDD_POWER_ROOT="$hdd_root"
    # shellcheck disable=SC2329
    pick_icon() {
        [[ -e $stub/hdd-picked-state-fail ]] && return 1
        : >"$stub/hdd-picked-state-fail"
        printf '%s\n' "Power state"
    }
    disks_page
) >/dev/null
if grep -qF 'HDD power state failed: sudo: a password is required' "$stub/hdd-notes" 2>/dev/null; then
    pass "the Power state row notifies a failing query with its error text"
else
    fail "power state failure: notes=$(cat "$stub/hdd-notes" 2>/dev/null)"
fi

# A tree whose disks carry no by-id link cannot be commanded: the standby row
# says so instead of claiming success, and sudo is never invoked.
mkdir -p "$stub/hdd-noid-root/sys/block/sda/queue"
printf '1\n' >"$stub/hdd-noid-root/sys/block/sda/queue/rotational"
rm -f "$stub/hdd-sudo-calls" "$stub/hdd-notes" "$stub/hdd-picked-noid"
(
    export HDD_POWER_ROOT="$stub/hdd-noid-root"
    # shellcheck disable=SC2329
    pick_icon() {
        [[ -e $stub/hdd-picked-noid ]] && return 1
        : >"$stub/hdd-picked-noid"
        printf '%s\n' "Standby now"
    }
    disks_page
) >/dev/null
if grep -qF 'HDD standby skipped: no disk has a drive id' "$stub/hdd-notes" 2>/dev/null &&
    [[ ! -s $stub/hdd-sudo-calls ]]; then
    pass "standby without any drive id notifies the skip instead of success"
else
    fail "no-drive-id skip: notes=$(cat "$stub/hdd-notes" 2>/dev/null) calls=$(cat "$stub/hdd-sudo-calls" 2>/dev/null)"
fi

# The page hides without hdparm: an empty PATH leaves only shell builtins, and
# the reason notifies instead of opening a pick.
rm -f "$stub/hdd-notes" "$stub/hdd-rows-nohdparm"
mkdir -p "$stub/hdd-empty-path"
(
    # shellcheck disable=SC2123 # deliberately a one-directory PATH
    PATH="$stub/hdd-empty-path"
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*"; }
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/hdd-rows-nohdparm"; return 1; }
    disks_page
) >"$stub/hdd-hidden-out" 2>/dev/null
if grep -qF 'hdparm is not installed' "$stub/hdd-hidden-out" 2>/dev/null &&
    [[ ! -e $stub/hdd-rows-nohdparm ]]; then
    pass "the Disks page hides without hdparm"
else
    fail "no-hdparm hiding: out=$(cat "$stub/hdd-hidden-out" 2>/dev/null)"
fi

# The page hides without a rotational disk: a missing sysfs tree lists
# nothing and no pick opens.
rm -f "$stub/hdd-notes" "$stub/hdd-rows-nodisk"
(
    export HDD_POWER_ROOT="$stub/hdd-no-such-root"
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/hdd-rows-nodisk"; return 1; }
    disks_page
) >/dev/null
if grep -qF 'No rotational disks' "$stub/hdd-notes" 2>/dev/null &&
    [[ ! -e $stub/hdd-rows-nodisk ]]; then
    pass "the Disks page hides without a rotational disk"
else
    fail "no-disk hiding: notes=$(cat "$stub/hdd-notes" 2>/dev/null)"
fi

# --- Disk settings behind Configuration (task 195) ---------------------------

# The config the settings page reads: the default record plus one own record
# for sda's drive id. sdb has no by-id link, sdc is not listed at all.
mkdir -p "$hdd_root/etc/dotfiles"
printf 'default 1 242\nata-Fake_HDD_1 1 240\n' \
    >"$hdd_root/etc/dotfiles/hdd-power.conf"
# The disks section left a failing sudo stub behind; the settings tests need
# the logging success one again.
# shellcheck disable=SC2016 # the stub expands $* and %s at its own runtime
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/hdd-cfg-sudo"\nexit 0\n' "$stub" >"$stub/sudo"
chmod +x "$stub/sudo"

# The Configuration page lists the Disks row only with hdparm and a rotational
# disk, and hides it silently without them.
rm -f "$stub/cfg-rows-disks" "$stub/cfg-rows-nodisk"
(
    export HDD_POWER_ROOT="$hdd_root"
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/cfg-rows-disks"; return 1; }
    # shellcheck disable=SC2329
    notify() { :; }
    configuration_page
) >/dev/null
(
    export HDD_POWER_ROOT="$stub/hdd-no-such-root"
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/cfg-rows-nodisk"; return 1; }
    # shellcheck disable=SC2329
    notify() { :; }
    configuration_page
) >/dev/null
if grep -q '|Disks$' "$stub/cfg-rows-disks" 2>/dev/null &&
    ! grep -q '|Disks' "$stub/cfg-rows-nodisk" 2>/dev/null; then
    pass "Configuration lists the Disks settings row only with a rotational disk"
else
    fail "Configuration Disks row: with=$(cat "$stub/cfg-rows-disks" 2>/dev/null) without=$(cat "$stub/cfg-rows-nodisk" 2>/dev/null)"
fi

# The row routes to the settings page.
rm -f "$stub/cfg-route-disks" "$stub/cfg-pick-disks"
(
    export HDD_POWER_ROOT="$hdd_root"
    # shellcheck disable=SC2329
    pick_icon() {
        [[ -e $stub/cfg-pick-disks ]] && return 1
        : >"$stub/cfg-pick-disks"
        printf '%s\n' "Disks"
    }
    # shellcheck disable=SC2329
    hdd_settings_page() { printf 'settings\n' >"$stub/cfg-route-disks"; }
    configuration_page
) >/dev/null
if [[ $(cat "$stub/cfg-route-disks" 2>/dev/null) == settings ]]; then
    pass "the Configuration page routes the Disks row to the settings page"
else
    fail "Configuration routing: $(cat "$stub/cfg-route-disks" 2>/dev/null)"
fi

# The settings page lists every rotational disk with its current record and
# the default row; a disk without a drive id says so.
rm -f "$stub/hdd-cfg-rows"
(
    export HDD_POWER_ROOT="$hdd_root"
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/hdd-cfg-rows"; return 1; }
    hdd_settings_page
) >/dev/null
hdd_cfg_rows="$(cat "$stub/hdd-cfg-rows" 2>/dev/null)"
if grep -qF 'Fake HDD 1 (sda) — 20 min' <<<"$hdd_cfg_rows" &&
    grep -qF 'Fake HDD 2 (sdb) — no drive id' <<<"$hdd_cfg_rows" &&
    grep -qF 'Default — 60 min' <<<"$hdd_cfg_rows" &&
    ! grep -q 'sdc' <<<"$hdd_cfg_rows"; then
    pass "the settings page lists each disk's record and the default row"
else
    fail "settings rows: $hdd_cfg_rows"
fi

# Picking a disk saves through the helper over sudo -n and notifies: the
# disabled toggle keeps the current timer value. The pick sequence helper
# answers by scenario and step count.
hdd_cfg_pick() {
    local n=0
    [[ -e $stub/hdd-cfg-seq ]] && n="$(<"$stub/hdd-cfg-seq")"
    n=$((n + 1))
    printf '%s' "$n" >"$stub/hdd-cfg-seq"
    case "$1:$n" in
        sda:1) printf '%s\n' "Fake HDD 1 (sda) — 20 min" ;;
        sda:2) printf '%s\n' "Disable disk" ;;
        preset:1) printf '%s\n' "Fake HDD 1 (sda) — 20 min" ;;
        preset:2) printf '%s\n' "Spindown preset: 20 min" ;;
        preset:3) printf '%s\n' "30 min" ;;
        default:1) printf '%s\n' "Default — 60 min" ;;
        default:2) printf '%s\n' "Disable disk" ;;
        noid:1) printf '%s\n' "Fake HDD 2 (sdb) — no drive id" ;;
        *) return 1 ;;
    esac
}
rm -f "$stub/hdd-cfg-sudo" "$stub/hdd-notes" "$stub/hdd-cfg-seq"
(
    export HDD_POWER_ROOT="$hdd_root"
    # shellcheck disable=SC2329
    pick_icon() { hdd_cfg_pick sda; }
    hdd_settings_page
) >/dev/null
if grep -qxF -- '-n /usr/local/sbin/dotfiles-hdd-power set ata-Fake_HDD_1 0 240' "$stub/hdd-cfg-sudo" 2>/dev/null &&
    grep -qF 'HDD settings saved: Fake HDD 1 (sda)' "$stub/hdd-notes" 2>/dev/null; then
    pass "the disabled toggle saves through sudo -n and notifies"
else
    fail "disable toggle: calls=$(cat "$stub/hdd-cfg-sudo" 2>/dev/null) notes=$(cat "$stub/hdd-notes" 2>/dev/null)"
fi

# The preset row picks the timer and keeps the current enabled state.
rm -f "$stub/hdd-cfg-sudo" "$stub/hdd-notes" "$stub/hdd-cfg-seq"
(
    export HDD_POWER_ROOT="$hdd_root"
    # shellcheck disable=SC2329
    pick_icon() { hdd_cfg_pick preset; }
    hdd_settings_page
) >/dev/null
if grep -qxF -- '-n /usr/local/sbin/dotfiles-hdd-power set ata-Fake_HDD_1 1 241' "$stub/hdd-cfg-sudo" 2>/dev/null; then
    pass "the preset row saves the chosen timer over sudo -n"
else
    fail "preset row: calls=$(cat "$stub/hdd-cfg-sudo" 2>/dev/null)"
fi

# The default row edits the global record.
rm -f "$stub/hdd-cfg-sudo" "$stub/hdd-notes" "$stub/hdd-cfg-seq"
(
    export HDD_POWER_ROOT="$hdd_root"
    # shellcheck disable=SC2329
    pick_icon() { hdd_cfg_pick default; }
    hdd_settings_page
) >/dev/null
if grep -qxF -- '-n /usr/local/sbin/dotfiles-hdd-power set default 0 242' "$stub/hdd-cfg-sudo" 2>/dev/null &&
    grep -qF 'HDD settings saved: Default' "$stub/hdd-notes" 2>/dev/null; then
    pass "the default row saves the global record over sudo -n"
else
    fail "default row: calls=$(cat "$stub/hdd-cfg-sudo" 2>/dev/null)"
fi

# A disk without a drive id cannot be configured: the page notifies and never
# reaches sudo.
rm -f "$stub/hdd-cfg-sudo" "$stub/hdd-notes" "$stub/hdd-cfg-seq"
(
    export HDD_POWER_ROOT="$hdd_root"
    # shellcheck disable=SC2329
    pick_icon() { hdd_cfg_pick noid; }
    hdd_settings_page
) >/dev/null
if grep -qF 'HDD settings skipped: no drive id for this disk' "$stub/hdd-notes" 2>/dev/null &&
    [[ ! -s $stub/hdd-cfg-sudo ]]; then
    pass "a disk without a drive id notifies instead of saving"
else
    fail "no-drive-id settings: notes=$(cat "$stub/hdd-notes" 2>/dev/null) calls=$(cat "$stub/hdd-cfg-sudo" 2>/dev/null)"
fi

# A rejected save notifies the helper's error text, never a terminal.
# shellcheck disable=SC2016 # the stub expands $* and %s at its own runtime
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/hdd-cfg-sudo"\nprintf "hdd-power: spindown value out of range 0..251: 300\\n" >&2\nexit 1\n' "$stub" >"$stub/sudo"
chmod +x "$stub/sudo"
rm -f "$stub/hdd-cfg-sudo" "$stub/hdd-notes" "$stub/hdd-cfg-seq"
(
    export HDD_POWER_ROOT="$hdd_root"
    # shellcheck disable=SC2329
    pick_icon() { hdd_cfg_pick sda; }
    hdd_settings_page
) >/dev/null
if grep -qF 'HDD settings failed: hdd-power: spindown value out of range 0..251: 300' "$stub/hdd-notes" 2>/dev/null; then
    pass "a rejected save notifies the helper's error text"
else
    fail "rejected save: notes=$(cat "$stub/hdd-notes" 2>/dev/null)"
fi

# The main menu routes index 2 (the page after Menu) to features_page.
rm -f "$stub/mm-route" "$stub/mm-picks"
(
    # shellcheck disable=SC2329
    rofi_index() {
        [[ -e $stub/mm-picks ]] && return 1
        : >"$stub/mm-picks"
        printf '2\n'
    }
    # shellcheck disable=SC2329
    features_page() { printf 'features\n' >"$stub/mm-route"; }
    # shellcheck disable=SC2329
    docs_page() { printf 'docs\n' >"$stub/mm-route"; }
    main_menu
) >/dev/null
if [[ $(cat "$stub/mm-route" 2>/dev/null) == features ]]; then
    pass "the main menu routes index 2 to the Features page"
else
    fail "main menu routing: $(cat "$stub/mm-route" 2>/dev/null)"
fi

# The main menu routes index 9 (Disks since task 194) to disks_page.
rm -f "$stub/mm-route-disks" "$stub/mm-picks-disks"
(
    # shellcheck disable=SC2329
    rofi_index() {
        [[ -e $stub/mm-picks-disks ]] && return 1
        : >"$stub/mm-picks-disks"
        printf '9\n'
    }
    # shellcheck disable=SC2329
    disks_page() { printf 'disks\n' >"$stub/mm-route-disks"; }
    # shellcheck disable=SC2329
    docs_page() { printf 'docs\n' >"$stub/mm-route-disks"; }
    main_menu
) >/dev/null
if [[ $(cat "$stub/mm-route-disks" 2>/dev/null) == disks ]]; then
    pass "the main menu routes index 9 to the Disks page"
else
    fail "main menu disks routing: $(cat "$stub/mm-route-disks" 2>/dev/null)"
fi

# --- Workspaces layout editor (task 113) --------------------------------------

# Fixture: a repo with the installer libs, a desktop preset that records an
# explicit layout (plus a hand-written comment the sed path must keep), and
# the installed copy render_monitors would have written. The repo sources are
# captured independently of $ROOT, which earlier subshells reassign.
ws_src="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ws_repo="$stub/ws-repo"
ws_home="$stub/ws-home"
mkdir -p "$ws_repo/hosts/desktop" "$ws_home/.config/hypr" "$stub/ws-state"
cp -R "$ws_src/lib" "$ws_repo/lib"
cat >"$ws_repo/hosts/desktop/monitors.conf.sh" <<'EOF'
# shellcheck shell=bash disable=SC2034
# Monitor layout for host desktop (generated by install.sh).
# Hand-written note that must survive the editor.

MON_COUNT=2
MON_NAME=("HDMI-A-1" "DP-1")
MON_MODE=("1920x1080@60" "2560x1440@144")
MON_POSITION=("0x0" "1920x0")
MON_SCALE=("1" "1")
MON_WS_FIRST=(1 6)
MON_WS_COUNT=(5 5)

# Workspaces for apps that should always open on a fixed workspace.
APP_WS_VESKTOP=7
APP_WS_OBSIDIAN=8
EOF
cp "$ws_repo/hosts/desktop/monitors.conf.sh" "$ws_home/.config/hypr/monitors.conf.sh"
cp "$ws_repo/hosts/desktop/monitors.conf.sh" "$stub/ws-preset-before"

# The happy path edits the second monitor (DP-1, ws 6-10 -> 6-11): the preset
# keeps every other line, monitors.lua and the installed copy re-render, and
# hyprctl reloads.
rm -f "$stub/ws-rows" "$stub/ws-picks" "$stub/ws-num-picks" "$stub/ws-notify" \
    "$stub/ws-message" "$stub/ws-reload"
(
    # shellcheck disable=SC2034 # read by the editor
    REAL_HOME="$ws_home"
    # shellcheck disable=SC2034 # read by the editor
    ROOT="$ws_repo"
    # shellcheck disable=SC2034 # read by the editor
    STATE_DIR="$stub/ws-state"
    # shellcheck disable=SC2034 # read by the hyprctl stub
    export HYPRCTL_LOG="$stub/ws-reload"
    # shellcheck disable=SC2329 # called by the editor
    host_is_laptop() { return 1; }
    # shellcheck disable=SC2329 # called by the editor
    pick_icon() {
        printf '%s\n' "$@" >"$stub/ws-rows"
        [[ -e $stub/ws-picks ]] && return 1
        : >"$stub/ws-picks"
        printf '%s\n' 'DP-1 · ws 6-10 (5)'
    }
    # shellcheck disable=SC2329 # called by ws_pick_number
    rofi_pick() {
        local n; n=$(cat "$stub/ws-num-picks" 2>/dev/null || echo 0); n=$((n + 1))
        echo "$n" >"$stub/ws-num-picks"
        case "$n" in
            # The real rofi echoes the selected row: "N (current)" when the
            # pick is the monitor's current value, plain "N" otherwise.
            1) printf '6 (current)\n' ;;
            2) printf '6\n' ;;
        esac
    }
    # shellcheck disable=SC2329 # called by the editor
    notify() { printf '%s\n' "$*" >>"$stub/ws-notify"; }
    # shellcheck disable=SC2329 # called by the editor
    message() { printf '%s\n' "$*" >"$stub/ws-message"; }
    workspaces_page
) >/dev/null 2>&1
preset="$ws_repo/hosts/desktop/monitors.conf.sh"
if grep -q '^MON_WS_FIRST=(1 6)$' "$preset" &&
    grep -q '^MON_WS_COUNT=(5 6)$' "$preset" &&
    grep -q 'Hand-written note' "$preset" &&
    grep -q 'MON_NAME=("HDMI-A-1" "DP-1")' "$preset"; then
    pass "the Workspaces editor writes the new range and preserves the preset"
else
    fail "editor preset write: $(grep -E 'MON_WS_|MON_NAME|Hand-written' "$preset" 2>/dev/null)"
fi
if grep -q 'name = "DP-1".*ws_first = 6, ws_count = 6' "$ws_home/.config/hypr/monitors.lua" &&
    grep -q '^MON_WS_COUNT=(5 6)$' "$ws_home/.config/hypr/monitors.conf.sh"; then
    pass "the applied layout re-renders monitors.lua and the installed copy"
else
    fail "editor render: lua=$(grep 'DP-1' "$ws_home/.config/hypr/monitors.lua" 2>/dev/null)"
fi
if grep -qx reload "$stub/ws-reload" 2>/dev/null &&
    grep -q 'Workspaces applied' "$stub/ws-notify" 2>/dev/null &&
    [[ ! -e $stub/ws-message ]]; then
    pass "the applied layout reloads Hyprland and notifies"
else
    fail "editor apply: reload=$(cat "$stub/ws-reload" 2>/dev/null) notify=$(cat "$stub/ws-notify" 2>/dev/null)"
fi
# The redrawn page shows the updated range.
if grep -q 'DP-1 · ws 6-11 (6)' "$stub/ws-rows" 2>/dev/null &&
    grep -q 'HDMI-A-1 · ws 1-5 (5)' "$stub/ws-rows"; then
    pass "the Workspaces page lists the current per-monitor ranges"
else
    fail "Workspaces rows: $(cat "$stub/ws-rows" 2>/dev/null)"
fi

# An overlapping range is rejected with the installer's message and nothing
# is written: the preset, the live configs and Hyprland stay untouched.
cp "$preset" "$stub/ws-preset-before"
rm -f "$stub/ws-picks" "$stub/ws-num-picks" "$stub/ws-notify" "$stub/ws-message" \
    "$stub/ws-reload" "$stub/ws-rows"
(
    # shellcheck disable=SC2034 # read by the editor
    REAL_HOME="$ws_home"
    # shellcheck disable=SC2034 # read by the editor
    ROOT="$ws_repo"
    # shellcheck disable=SC2034 # read by the editor
    STATE_DIR="$stub/ws-state"
    # shellcheck disable=SC2329 # called by the editor
    host_is_laptop() { return 1; }
    # shellcheck disable=SC2329 # called by the editor
    pick_icon() {
        [[ -e $stub/ws-picks ]] && return 1
        : >"$stub/ws-picks"
        printf '%s\n' 'DP-1 · ws 6-10 (5)'
    }
    # shellcheck disable=SC2329 # called by ws_pick_number
    rofi_pick() {
        local n; n=$(cat "$stub/ws-num-picks" 2>/dev/null || echo 0); n=$((n + 1))
        echo "$n" >"$stub/ws-num-picks"
        case "$n" in
            1) printf '1\n' ;;
            2) printf '5 (current)\n' ;;
        esac
    }
    # shellcheck disable=SC2329 # called by the editor
    notify() { printf '%s\n' "$*" >>"$stub/ws-notify"; }
    # shellcheck disable=SC2329 # called by the editor
    message() { printf '%s\n' "$*" >"$stub/ws-message"; }
    workspaces_page
) >/dev/null 2>&1
if grep -q 'share workspace numbers' "$stub/ws-message" 2>/dev/null &&
    cmp -s "$preset" "$stub/ws-preset-before" &&
    [[ ! -e $stub/ws-reload ]] &&
    ! grep -q 'Workspaces applied' "$stub/ws-notify" 2>/dev/null; then
    pass "an overlapping layout is rejected and nothing is written"
else
    fail "overlap rejection: message=$(cat "$stub/ws-message" 2>/dev/null) reload=$(cat "$stub/ws-reload" 2>/dev/null)"
fi

# A layout above the bindable-key pool is rejected the same way: the
# installer's message, and nothing written.
cp "$preset" "$stub/ws-preset-before"
rm -f "$stub/ws-picks" "$stub/ws-num-picks" "$stub/ws-notify" "$stub/ws-message" \
    "$stub/ws-reload" "$stub/ws-rows"
(
    # shellcheck disable=SC2034 # read by the editor
    REAL_HOME="$ws_home"
    # shellcheck disable=SC2034 # read by the editor
    ROOT="$ws_repo"
    # shellcheck disable=SC2034 # read by the editor
    STATE_DIR="$stub/ws-state"
    # shellcheck disable=SC2329 # called by the editor
    host_is_laptop() { return 1; }
    # shellcheck disable=SC2329 # called by the editor
    pick_icon() {
        [[ -e $stub/ws-picks ]] && return 1
        : >"$stub/ws-picks"
        printf '%s\n' 'DP-1 · ws 6-10 (5)'
    }
    # shellcheck disable=SC2329 # called by ws_pick_number
    rofi_pick() {
        local n; n=$(cat "$stub/ws-num-picks" 2>/dev/null || echo 0); n=$((n + 1))
        echo "$n" >"$stub/ws-num-picks"
        case "$n" in
            1) printf '6 (current)\n' ;;
            2) printf '12\n' ;;
        esac
    }
    # shellcheck disable=SC2329 # called by the editor
    notify() { printf '%s\n' "$*" >>"$stub/ws-notify"; }
    # shellcheck disable=SC2329 # called by the editor
    message() { printf '%s\n' "$*" >"$stub/ws-message"; }
    workspaces_page
) >/dev/null 2>&1
if grep -q 'exceed the 12 bindable keys' "$stub/ws-message" 2>/dev/null &&
    cmp -s "$preset" "$stub/ws-preset-before" &&
    [[ ! -e $stub/ws-reload ]]; then
    pass "an over-pool layout is rejected with the installer's message"
else
    fail "over-pool rejection: message=$(cat "$stub/ws-message" 2>/dev/null) reload=$(cat "$stub/ws-reload" 2>/dev/null)"
fi

# With no recorded layout (the shipped desktop preset, MON_COUNT=0) the editor
# generates the whole preset from the live layout in the installer's format.
ws_repo2="$stub/ws-repo2"
ws_home2="$stub/ws-home2"
mkdir -p "$ws_repo2/hosts/desktop" "$ws_home2/.config/hypr" "$stub/ws2-state"
cp -R "$ws_src/lib" "$ws_repo2/lib"
cp "$ws_src/hosts/desktop/monitors.conf.sh" "$ws_repo2/hosts/desktop/monitors.conf.sh"
cat >"$ws_home2/.config/hypr/monitors.conf.sh" <<'EOF'
MON_COUNT=2
MON_NAME=("HDMI-A-1" "DP-1")
MON_MODE=("1920x1080@60" "2560x1440@144")
MON_POSITION=("0x0" "1920x0")
MON_SCALE=("1" "1")
MON_WS_FIRST=(1 7)
MON_WS_COUNT=(6 6)
APP_WS_VESKTOP=8
APP_WS_OBSIDIAN=9
EOF
rm -f "$stub/ws2-num-picks" "$stub/ws2-notify" "$stub/ws2-reload"
(
    # shellcheck disable=SC2034 # read by the editor
    REAL_HOME="$ws_home2"
    # shellcheck disable=SC2034 # read by the editor
    ROOT="$ws_repo2"
    # shellcheck disable=SC2034 # read by the editor
    STATE_DIR="$stub/ws2-state"
    # shellcheck disable=SC2034 # read by the hyprctl stub
    export HYPRCTL_LOG="$stub/ws2-reload"
    # shellcheck disable=SC2329 # called by the editor
    host_is_laptop() { return 1; }
    # shellcheck disable=SC2329 # called by the editor
    pick_icon() {
        [[ -e $stub/ws2-picks ]] && return 1
        : >"$stub/ws2-picks"
        printf '%s\n' 'HDMI-A-1 · ws 1-6 (6)'
    }
    # shellcheck disable=SC2329 # called by ws_pick_number
    rofi_pick() {
        local n; n=$(cat "$stub/ws2-num-picks" 2>/dev/null || echo 0); n=$((n + 1))
        echo "$n" >"$stub/ws2-num-picks"
        case "$n" in
            1) printf '1 (current)\n' ;;
            2) printf '5\n' ;;
        esac
    }
    # shellcheck disable=SC2329 # called by the editor
    notify() { printf '%s\n' "$*" >>"$stub/ws2-notify"; }
    # shellcheck disable=SC2329 # called by the editor
    message() { printf '%s\n' "$*" >"$stub/ws2-message"; }
    workspaces_page
) >/dev/null 2>&1
preset2="$ws_repo2/hosts/desktop/monitors.conf.sh"
if grep -q '^MON_COUNT=2$' "$preset2" &&
    grep -q '^MON_WS_FIRST=(1 7)$' "$preset2" &&
    grep -q '^MON_WS_COUNT=(5 6)$' "$preset2" &&
    grep -q '^APP_WS_VESKTOP=8$' "$preset2" &&
    grep -q 'name = "HDMI-A-1".*ws_first = 1, ws_count = 5' "$ws_home2/.config/hypr/monitors.lua"; then
    pass "the editor generates a preset when the host has none recorded"
else
    fail "generated preset: $(grep -E 'MON_COUNT|MON_WS_|APP_WS' "$preset2" 2>/dev/null)"
fi

# The Configuration page lists Workspaces only with hyprctl and a repository,
# and routes the row to workspaces_page.
rm -f "$stub/ws-cfg-rows" "$stub/ws-cfg-rows-norepo" "$stub/ws-route" "$stub/ws-cfg-picks"
(
    # shellcheck disable=SC2329 # called by configuration_page
    pick_icon() { printf '%s\n' "$@" >"$stub/ws-cfg-rows"; return 1; }
    # shellcheck disable=SC2329 # called by configuration_page
    notify() { :; }
    configuration_page
) >/dev/null
(
    # shellcheck disable=SC2034 # read by configuration_page
    ROOT=""
    # shellcheck disable=SC2329 # called by configuration_page
    pick_icon() { printf '%s\n' "$@" >"$stub/ws-cfg-rows-norepo"; return 1; }
    # shellcheck disable=SC2329 # called by configuration_page
    notify() { :; }
    configuration_page
) >/dev/null
(
    # shellcheck disable=SC2329 # called by configuration_page
    pick_icon() {
        local n; n=$(cat "$stub/ws-cfg-picks" 2>/dev/null || echo 0); n=$((n + 1))
        echo "$n" >"$stub/ws-cfg-picks"
        if ((n == 1)); then printf '%s\n' "Workspaces"; return 0; fi
        return 1
    }
    # shellcheck disable=SC2329 # called by configuration_page
    notify() { :; }
    # shellcheck disable=SC2329 # called by configuration_page
    workspaces_page() { printf 'routed\n' >"$stub/ws-route"; }
    configuration_page
) >/dev/null
if grep -q '|Workspaces' "$stub/ws-cfg-rows" 2>/dev/null &&
    ! grep -q '|Workspaces' "$stub/ws-cfg-rows-norepo" 2>/dev/null &&
    [[ -e $stub/ws-route ]]; then
    pass "Configuration gates and routes the Workspaces entry"
else
    fail "Workspaces entry: rows=$(cat "$stub/ws-cfg-rows" 2>/dev/null) norepo=$(cat "$stub/ws-cfg-rows-norepo" 2>/dev/null)"
fi

# --- Monitor layout entry (task 121) -----------------------------------------

# Fixture: a repo with the installer libs and a dummy install.sh (the helper
# resolves the repository through its own location and only requires
# install.sh to exist), plus a copy of the helper at its installed path.
ml_src="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ml_repo="$stub/ml-repo"
ml_home="$stub/ml-home"
ml_state="$stub/ml-state"
mkdir -p "$ml_repo/hosts/test" \
    "$ml_repo/modules/control-center/.local/bin" \
    "$ml_home" "$ml_state"
cp -R "$ml_src/lib" "$ml_repo/lib"
printf '#!/bin/sh\nexit 0\n' >"$ml_repo/install.sh"
chmod +x "$ml_repo/install.sh"
cp "$ml_src/modules/control-center/.local/bin/dotfiles-monitor-layout.sh" \
    "$ml_repo/modules/control-center/.local/bin/"
ml_helper="$ml_repo/modules/control-center/.local/bin/dotfiles-monitor-layout.sh"

# The Configuration page lists Monitor layout on desktop and laptop hosts
# (the entry is not laptop-gated) and hides it without a repository. The row
# runs the helper directly (task 164: the picker is rofi-native, no terminal
# hop); a stub helper at the installed path records how the row calls it.
ml_route_repo="$stub/ml-route-repo"
mkdir -p "$ml_route_repo/modules/control-center/.local/bin"
cp "$ml_repo/install.sh" "$ml_route_repo/install.sh"
# shellcheck disable=SC2016 # the stub expands $ML_HELPER_LOG at run time
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"${ML_HELPER_LOG:-/dev/null}"\n' \
    >"$ml_route_repo/modules/control-center/.local/bin/dotfiles-monitor-layout.sh"
chmod +x "$ml_route_repo/modules/control-center/.local/bin/dotfiles-monitor-layout.sh"
export ML_HELPER_LOG="$stub/ml-helper-log"

rm -f "$stub/ml-cfg-rows" "$stub/ml-cfg-rows-laptop" "$stub/ml-cfg-rows-norepo" \
    "$stub/ml-helper-log" "$stub/ml-route-terminal" "$stub/ml-route-terminal-laptop" \
    "$stub/ml-cfg-picks" "$stub/ml-cfg-picks-laptop"
(
    # shellcheck disable=SC2329 # called by configuration_page
    host_is_laptop() { return 1; }
    # shellcheck disable=SC2329 # called by configuration_page
    pick_icon() { printf '%s\n' "$@" >"$stub/ml-cfg-rows"; return 1; }
    # shellcheck disable=SC2329 # called by configuration_page
    notify() { :; }
    # shellcheck disable=SC2034 # read by configuration_page
    ROOT="$ml_route_repo"
    configuration_page
) >/dev/null
(
    # shellcheck disable=SC2329 # called by configuration_page
    host_is_laptop() { return 0; }
    # shellcheck disable=SC2329 # called by configuration_page
    pick_icon() { printf '%s\n' "$@" >"$stub/ml-cfg-rows-laptop"; return 1; }
    # shellcheck disable=SC2329 # called by configuration_page
    notify() { :; }
    # shellcheck disable=SC2034 # read by configuration_page
    ROOT="$ml_route_repo"
    configuration_page
) >/dev/null
(
    # shellcheck disable=SC2329 # called by configuration_page
    host_is_laptop() { return 1; }
    # shellcheck disable=SC2329 # called by configuration_page
    pick_icon() { printf '%s\n' "$@" >"$stub/ml-cfg-rows-norepo"; return 1; }
    # shellcheck disable=SC2329 # called by configuration_page
    notify() { :; }
    # shellcheck disable=SC2034 # read by configuration_page
    ROOT=""
    configuration_page
) >/dev/null
# Routing: the row calls the helper directly on both host types and never a
# terminal.
(
    # shellcheck disable=SC2329 # called by configuration_page
    host_is_laptop() { return 1; }
    # shellcheck disable=SC2329 # called by configuration_page
    pick_icon() {
        local n; n=$(cat "$stub/ml-cfg-picks" 2>/dev/null || echo 0); n=$((n + 1))
        echo "$n" >"$stub/ml-cfg-picks"
        if ((n == 1)); then printf '%s\n' "Monitor layout"; return 0; fi
        return 1
    }
    # shellcheck disable=SC2329 # called by configuration_page
    notify() { :; }
    # shellcheck disable=SC2034 # read by configuration_page
    ROOT="$ml_route_repo"
    # shellcheck disable=SC2329 # called by configuration_page
    run_terminal() { printf '%s\n' "$*" >"$stub/ml-route-terminal"; }
    configuration_page
) >/dev/null
(
    # shellcheck disable=SC2329 # called by configuration_page
    host_is_laptop() { return 0; }
    # shellcheck disable=SC2329 # called by configuration_page
    pick_icon() {
        local n; n=$(cat "$stub/ml-cfg-picks-laptop" 2>/dev/null || echo 0); n=$((n + 1))
        echo "$n" >"$stub/ml-cfg-picks-laptop"
        if ((n == 1)); then printf '%s\n' "Monitor layout"; return 0; fi
        return 1
    }
    # shellcheck disable=SC2329 # called by configuration_page
    notify() { :; }
    # shellcheck disable=SC2034 # read by configuration_page
    ROOT="$ml_route_repo"
    # shellcheck disable=SC2329 # called by configuration_page
    run_terminal() { printf '%s\n' "$*" >"$stub/ml-route-terminal-laptop"; }
    configuration_page
) >/dev/null
if grep -q '|Monitor layout' "$stub/ml-cfg-rows" 2>/dev/null &&
    grep -q '|Monitor layout' "$stub/ml-cfg-rows-laptop" 2>/dev/null &&
    ! grep -q '|Monitor layout' "$stub/ml-cfg-rows-norepo" 2>/dev/null &&
    grep -qx layout "$stub/ml-helper-log" 2>/dev/null &&
    [[ ! -e $stub/ml-route-terminal ]] &&
    [[ ! -e $stub/ml-route-terminal-laptop ]]; then
    pass "Configuration lists the Monitor layout entry on both host types and routes it to the helper without a terminal"
else
    fail "Monitor layout entry: desktop=$(cat "$stub/ml-cfg-rows" 2>/dev/null) laptop=$(cat "$stub/ml-cfg-rows-laptop" 2>/dev/null) norepo=$(cat "$stub/ml-cfg-rows-norepo" 2>/dev/null) helper=$(cat "$stub/ml-helper-log" 2>/dev/null) terminal=$(cat "$stub/ml-route-terminal" 2>/dev/null)"
fi

# Watchdog fixture: the host preset holds the NEW two-monitor layout, the
# saved copy the OLD single-monitor one. The stubs log every call: dunstify
# (notifications), hyprctl (the reload) and setsid (the detached launch).
ml_wd_repo="$stub/ml-wd-repo"
ml_wd_home="$stub/ml-wd-home"
mkdir -p "$ml_wd_repo/hosts/test" \
    "$ml_wd_repo/modules/control-center/.local/bin" \
    "$ml_wd_home" "$stub/ml-state2"
cp -R "$ml_src/lib" "$ml_wd_repo/lib"
cp "$ml_repo/install.sh" "$ml_wd_repo/install.sh"
cp "$ml_helper" "$ml_wd_repo/modules/control-center/.local/bin/"
ml_wd_helper="$ml_wd_repo/modules/control-center/.local/bin/dotfiles-monitor-layout.sh"
ml_preset="$ml_wd_repo/hosts/test/monitors.conf.sh"
cat >"$ml_preset" <<'EOF'
MON_COUNT=2
MON_NAME=("HDMI-A-1" "DP-1")
MON_MODE=("1920x1080@60" "2560x1440@144")
MON_POSITION=("0x0" "1920x0")
MON_SCALE=("1" "1")
MON_WS_FIRST=(1 7)
MON_WS_COUNT=(6 6)
APP_WS_VESKTOP=8
APP_WS_OBSIDIAN=9
EOF
cp "$ml_preset" "$stub/ml-preset-new"
cat >"$stub/ml-saved" <<'EOF'
MON_COUNT=1
MON_NAME=("eDP-1")
MON_MODE=("2880x1800@120")
MON_POSITION=("0x0")
MON_SCALE=("2")
MON_WS_FIRST=(1)
MON_WS_COUNT=(12)
APP_WS_VESKTOP=6
APP_WS_OBSIDIAN=7
EOF
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s"\n' "$stub/ml-notify" >"$stub/dunstify"
# shellcheck disable=SC2016 # the stub expands $* and ${HYPRCTL_LOG} at run time
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"${HYPRCTL_LOG:-/dev/null}"\n' >"$stub/hyprctl"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s"\n' "$stub/ml-setsid" >"$stub/setsid"
chmod +x "$stub/dunstify" "$stub/hyprctl" "$stub/setsid"

# No answer within the window: the watchdog restores the saved preset,
# re-renders the live configs from it, reloads Hyprland and notifies.
rm -f "$stub/ml-notify" "$stub/ml-wd-reload" "$stub/ml-run/keep"
mkdir -p "$stub/ml-run"
: >"$stub/ml-notify"
(
    export HOME="$ml_wd_home"
    export XDG_STATE_HOME="$stub/ml-state2"
    export HOST_NAME=test
    export HYPRCTL_LOG="$stub/ml-wd-reload"
    # shellcheck disable=SC2034 # read by the hyprctl stub
    bash "$ml_wd_helper" watchdog "$stub/ml-saved" "$stub/ml-run/keep" 1 </dev/null
) >"$stub/ml-wd-out" 2>&1
if cmp -s "$ml_preset" "$stub/ml-saved" &&
    grep -q 'name = "eDP-1"' "$ml_wd_home/.config/hypr/monitors.lua" &&
    grep -qx reload "$stub/ml-wd-reload" 2>/dev/null &&
    grep -q 'Monitor layout restored' "$stub/ml-notify" &&
    [[ ! -e $stub/ml-run ]]; then
    pass "the watchdog restores the saved layout when no answer arrives"
else
    fail "watchdog restore: preset=$(head -1 "$ml_preset") lua=$(grep -c 'M\[#M' "$ml_wd_home/.config/hypr/monitors.lua" 2>/dev/null) reload=$(cat "$stub/ml-wd-reload" 2>/dev/null) notify=$(cat "$stub/ml-notify" 2>/dev/null)"
fi

# A keep answer during the window cancels the restore: the new layout stays,
# nothing re-renders and the run directory is removed.
cp "$stub/ml-preset-new" "$ml_preset"
rm -f "$stub/ml-notify" "$stub/ml-wd-reload" "$stub/ml-setsid"
rm -rf "$stub/ml-run2"
mkdir -p "$stub/ml-run2"
: >"$stub/ml-notify"
(
    export HOME="$ml_wd_home"
    export XDG_STATE_HOME="$stub/ml-state2"
    export HOST_NAME=test
    export HYPRCTL_LOG="$stub/ml-wd-reload"
    (sleep 0.5; touch "$stub/ml-run2/keep") &
    # shellcheck disable=SC2034 # read by the hyprctl stub
    bash "$ml_wd_helper" watchdog "$stub/ml-saved" "$stub/ml-run2/keep" 3 </dev/null
) >"$stub/ml-wd-out2" 2>&1
if cmp -s "$ml_preset" "$stub/ml-preset-new" &&
    [[ ! -e $stub/ml-wd-reload ]] &&
    ! grep -q 'restored' "$stub/ml-notify" 2>/dev/null &&
    [[ ! -e $stub/ml-run2 ]]; then
    pass "a keep answer during the window cancels the restore"
else
    fail "watchdog keep: preset=$(head -1 "$ml_preset") reload=$(cat "$stub/ml-wd-reload" 2>/dev/null) notify=$(cat "$stub/ml-notify" 2>/dev/null)"
fi

# Layout mode fixture: the host preset carries a hand-written note. The
# picker answers rofi — the menu, the per-monitor prompts and the keep ask
# all go through it — so a queue stub feeds one answer per rofi call and
# logs every call. The hyprctl and jq stubs answer the detection and the
# reload; the setsid stub logs the detached launch.
ml_l_repo="$stub/ml-l-repo"
ml_l_home="$stub/ml-l-home"
mkdir -p "$ml_l_repo/hosts/test" \
    "$ml_l_repo/modules/control-center/.local/bin" \
    "$ml_l_home" "$stub/ml-state3"
cp -R "$ml_src/lib" "$ml_l_repo/lib"
cp "$ml_repo/install.sh" "$ml_l_repo/install.sh"
cp "$ml_helper" "$ml_l_repo/modules/control-center/.local/bin/"
ml_l_helper="$ml_l_repo/modules/control-center/.local/bin/dotfiles-monitor-layout.sh"
ml_l_preset="$ml_l_repo/hosts/test/monitors.conf.sh"
cat >"$ml_l_preset" <<'EOF'
# Hand-written note that must survive in the backup.
MON_COUNT=0
EOF
cp "$ml_l_preset" "$stub/ml-l-preset-initial"
# One detected monitor: the picker's "Single monitor" answer then needs
# no primary pick (the only candidate is the primary).
# shellcheck disable=SC2016 # the stub expands $* and ${HYPRCTL_LOG} at run time
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"${HYPRCTL_LOG:-/dev/null}"\nprintf "[]\\n"\n' >"$stub/hyprctl"
printf '#!/bin/sh\nprintf "HDMI-A-1\\t1920x1080@60\\t0x0\\t1\\t1920\\n"\n' >"$stub/jq"
chmod +x "$stub/hyprctl" "$stub/jq"

# The rofi stub: one queued answer per call, logged for assertions. The
# queue lives in $ML_ROFI_QUEUE (one answer per line); "__ESC__" exits 1
# like a dismissed window, "delay=S;answer" sleeps S seconds before
# answering (the late-keep scenario needs the setsid stub's cleanup to
# land first). The stub ignores the piped rows: the queue drives it.
cat >"$stub/rofi" <<'EOF'
#!/bin/sh
n=$(cat "$ML_ROFI_N" 2>/dev/null || echo 0)
n=$((n + 1))
echo "$n" >"$ML_ROFI_N"
printf '%s\n' "$*" >>"$ML_ROFI_LOG"
ans=$(sed -n "${n}p" "$ML_ROFI_QUEUE")
case "$ans" in
    delay=*';'*)
        d="${ans%%;*}"
        sleep "${d#delay=}"
        ans="${ans#*;}"
        ;;
esac
[ "$ans" = "__ESC__" ] && exit 1
[ -n "$ans" ] && printf '%s\n' "$ans"
exit 0
EOF
chmod +x "$stub/rofi"

ml_run_layout() {   # $1: the rofi answer queue (one answer per call)
    printf '%s\n' "$1" >"$stub/ml-rofi-queue"
    rm -f "$stub/ml-rofi-n" "$stub/ml-rofi-log" "$stub/ml-notify" \
        "$stub/ml-l-reload" "$stub/ml-setsid"
    : >"$stub/ml-notify"
    (
        export HOME="$ml_l_home"
        export XDG_STATE_HOME="$stub/ml-state3"
        export HOST_NAME=test
        export WAYLAND_DISPLAY=wayland-1
        export HYPRCTL_LOG="$stub/ml-l-reload"
        export ML_ROFI_N="$stub/ml-rofi-n"
        export ML_ROFI_QUEUE="$stub/ml-rofi-queue"
        export ML_ROFI_LOG="$stub/ml-rofi-log"
        # shellcheck disable=SC2034 # read by the helper
        bash "$ml_l_helper" layout </dev/null
    ) >"$stub/ml-l-out" 2>&1
}

# The layout flow keeps the previous preset (hand-written note included) in
# the backup, notifies that the file is replaced, applies the new layout and
# launches the detached watchdog. A keep answer cancels it. The queue
# answers the picker's menu ("Single monitor"), then build_layout's rofi
# prompts (workspaces per monitor, mode, scale) and the keep ask.
ml_run_layout "Single monitor
6
1920x1080@60
1
Keep this layout"
ml_keep_file="$(awk '{print $4}' "$stub/ml-setsid" 2>/dev/null)"
if grep -q 'hand-written notes' "$stub/ml-notify" &&
    grep -q '^MON_COUNT=1$' "$ml_l_preset" &&
    grep -q 'M\[#M + 1\] = { name = "HDMI-A-1"' "$ml_l_home/.config/hypr/monitors.lua" &&
    grep -qx reload "$stub/ml-l-reload" 2>/dev/null &&
    grep -q 'Monitor layout applied' "$stub/ml-notify" &&
    grep -q 'Monitor layout kept' "$stub/ml-notify" &&
    grep -q 'Monitor layout (1 detected)' "$stub/ml-rofi-log" &&
    grep -q 'Workspaces per monitor' "$stub/ml-rofi-log" &&
    grep -q 'Mode for HDMI-A-1' "$stub/ml-rofi-log" &&
    [[ -n $ml_keep_file && -e $ml_keep_file ]]; then
    pass "the layout flow keeps the preset, applies, and the keep answer cancels the watchdog"
else
    fail "layout keep: notify=$(cat "$stub/ml-notify") out=$(cat "$stub/ml-l-out") preset=$(head -2 "$ml_l_preset")"
fi
ml_backup="$(find "$ml_l_home/.dotfiles-backup" -name monitors.conf.sh -print -quit 2>/dev/null)"
if [[ -n $ml_backup ]] && grep -q 'Hand-written note' "$ml_backup"; then
    pass "the previous preset with its hand-written note is backed up before the rewrite"
else
    fail "backup: found=$(cat "$stub/ml-l-out" | grep -c backup) note-file=${ml_backup:-none}"
fi

# A restore answer puts the saved preset back right away. Each scenario starts
# from the shipped no-preset state: the previous run's layout would make the
# rewrite a no-op ("monitor layout unchanged").
cp "$stub/ml-l-preset-initial" "$ml_l_preset"
ml_run_layout "Single monitor
6
1920x1080@60
1
Restore the previous layout"
ml_keep_file="$(awk '{print $4}' "$stub/ml-setsid" 2>/dev/null)"
if grep -q '^MON_COUNT=0$' "$ml_l_preset" &&
    grep -q 'Hand-written note' "$ml_l_preset" &&
    [[ -n $ml_keep_file && -e $ml_keep_file ]] &&
    grep -q 'Previous monitor layout restored' "$stub/ml-notify"; then
    pass "the restore answer puts the saved preset back and cancels the watchdog"
else
    fail "layout restore: preset=$(head -2 "$ml_l_preset") keep=$(cat "$stub/ml-setsid" 2>/dev/null) notify=$(cat "$stub/ml-notify" 2>/dev/null)"
fi

# No answer (the rofi window is dismissed): the keep file never appears, so
# the running watchdog restores on its timer; nothing is restored inline.
cp "$stub/ml-l-preset-initial" "$ml_l_preset"
ml_run_layout "Single monitor
6
1920x1080@60
1
__ESC__"
ml_keep_file="$(awk '{print $4}' "$stub/ml-setsid" 2>/dev/null)"
if grep -q '^MON_COUNT=1$' "$ml_l_preset" &&
    [[ -n $ml_keep_file && ! -e $ml_keep_file ]] &&
    ! grep -q 'restored' "$stub/ml-notify" 2>/dev/null; then
    pass "with no answer the keep file stays absent for the watchdog timer"
else
    fail "layout no-answer: preset=$(head -1 "$ml_l_preset") keep=${ml_keep_file:-none} notify=$(cat "$stub/ml-notify" 2>/dev/null)"
fi

# A keep answer that arrives after the watchdog already exited (its run
# directory is gone): the flow reports the closed window instead of "kept".
# The setsid stub simulates the finished watchdog by removing the run dir;
# the queue delay gives its backgrounded rm time to finish before the
# helper asks, so the branch check is deterministic.
cp "$stub/ml-l-preset-initial" "$ml_l_preset"
# shellcheck disable=SC2016 # the stub expands $4 at run time
printf '#!/bin/sh\nrm -rf -- "$(dirname "$4")"\n' >"$stub/setsid"
chmod +x "$stub/setsid"
ml_run_layout "Single monitor
6
1920x1080@60
1
delay=0.3;Keep this layout"
if grep -q 'after the auto-restore window' "$stub/ml-notify" &&
    ! grep -q 'Monitor layout kept' "$stub/ml-notify"; then
    pass "a keep answer after the watchdog exited reports the closed window"
else
    fail "late keep: notify=$(cat "$stub/ml-notify" 2>/dev/null) out=$(cat "$stub/ml-l-out")"
fi

# The cancel and branch scenarios below need the logging setsid stub back
# (the late-keep stub only removes the run dir): a cancelled picker must not
# even launch it, and the applied branches cancel it with a keep answer.
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s"\n' "$stub/ml-setsid" >"$stub/setsid"
chmod +x "$stub/setsid"

# Cancelling the layout picker (the menu window is dismissed) writes nothing
# and starts no watchdog.
cp "$ml_l_preset" "$stub/ml-cancel-before"
ml_run_layout "__ESC__"
if cmp -s "$ml_l_preset" "$stub/ml-cancel-before" &&
    [[ ! -e $stub/ml-setsid ]] &&
    ! grep -q 'Monitor layout applied' "$stub/ml-notify" 2>/dev/null; then
    pass "cancelling the layout picker writes nothing and starts no watchdog"
else
    fail "layout cancel: setsid=$(cat "$stub/ml-setsid" 2>/dev/null) notify=$(cat "$stub/ml-notify" 2>/dev/null)"
fi

# The remaining picker branches. Each answers its queue and keeps the layout;
# the keep file proves the watchdog launched and was cancelled.

# Auto skips the per-monitor prompts: the rofi log shows the menu and the
# workspace prompt but no Mode/Scale prompt, and the preset carries the
# preferred mode and automatic positions.
cp "$stub/ml-l-preset-initial" "$ml_l_preset"
ml_run_layout "Auto (preferred mode, automatic positions)
6
Keep this layout"
if grep -q '^MON_MODE=("preferred")$' "$ml_l_preset" &&
    grep -q '^MON_POSITION=("auto")$' "$ml_l_preset" &&
    ! grep -q 'Mode for' "$stub/ml-rofi-log" &&
    ! grep -q 'Scale for' "$stub/ml-rofi-log" &&
    grep -q 'Monitor layout kept' "$stub/ml-notify"; then
    pass "the Auto branch writes preferred mode and automatic positions without per-monitor prompts"
else
    fail "layout auto: preset=$(head -3 "$ml_l_preset") log=$(cat "$stub/ml-rofi-log" 2>/dev/null) notify=$(cat "$stub/ml-notify" 2>/dev/null)"
fi

# Two or more picks the order through repeated rofi lists: the queue answers
# DP-1 first, then HDMI-A-1; the preset keeps that order with the positions
# stacked from the detected widths (DP-1 is 2560 wide -> HDMI-A-1 at 2560x0).
cp "$stub/ml-l-preset-initial" "$ml_l_preset"
printf '#!/bin/sh\nprintf "HDMI-A-1\\t1920x1080@60\\t0x0\\t1\\t1920\\n"\nprintf "DP-1\\t2560x1440@144\\t0x0\\t1\\t2560\\n"\n' >"$stub/jq"
chmod +x "$stub/jq"
ml_run_layout "Two or more (choose order and positions)
DP-1
HDMI-A-1
6
2560x1440@144
1
1920x1080@60
1
Keep this layout"
if grep -q '^MON_NAME=("DP-1" "HDMI-A-1")$' "$ml_l_preset" &&
    grep -q '^MON_POSITION=("0x0" "2560x0")$' "$ml_l_preset" &&
    grep -q 'Monitor layout kept' "$stub/ml-notify"; then
    pass "the Two or more branch writes the picked monitor order"
else
    fail "layout order: preset=$(head -4 "$ml_l_preset") notify=$(cat "$stub/ml-notify" 2>/dev/null)"
fi
# Back to the one-monitor detection for the scenarios below.
printf '#!/bin/sh\nprintf "HDMI-A-1\\t1920x1080@60\\t0x0\\t1\\t1920\\n"\n' >"$stub/jq"
chmod +x "$stub/jq"

# Preset: the desktop host preset holds a real two-monitor layout; the branch
# copies its arrays into the test preset and renders them (no prompts).
mkdir -p "$ml_l_repo/hosts/desktop"
cat >"$ml_l_repo/hosts/desktop/monitors.conf.sh" <<'EOF'
MON_COUNT=2
MON_NAME=("DP-2" "eDP-1")
MON_MODE=("2560x1440@144" "2880x1800@120")
MON_POSITION=("0x0" "2560x0")
MON_SCALE=("1" "2")
MON_WS_FIRST=(1 7)
MON_WS_COUNT=(6 6)
APP_WS_VESKTOP=8
APP_WS_OBSIDIAN=9
EOF
cp "$stub/ml-l-preset-initial" "$ml_l_preset"
ml_run_layout "Preset dill-desktop (example two-monitor preset)
Keep this layout"
if grep -q '^MON_NAME=("DP-2" "eDP-1")$' "$ml_l_preset" &&
    grep -q 'name = "eDP-1"' "$ml_l_home/.config/hypr/monitors.lua" &&
    grep -q 'Monitor layout kept' "$stub/ml-notify"; then
    pass "the Preset branch copies the desktop preset's arrays"
else
    fail "layout preset: preset=$(head -3 "$ml_l_preset") lua=$(head -4 "$ml_l_home/.config/hypr/monitors.lua" 2>/dev/null) notify=$(cat "$stub/ml-notify" 2>/dev/null)"
fi

# No monitors detected: the flow notifies, writes the empty preset and
# renders without a menu; the keep ask still runs (the preset changed).
cp "$stub/ml-l-preset-initial" "$ml_l_preset"
printf '#!/bin/sh\nexit 0\n' >"$stub/jq"
chmod +x "$stub/jq"
ml_run_layout "Keep this layout"
if grep -q 'No connected monitors detected' "$stub/ml-notify" &&
    grep -q '^MON_COUNT=0$' "$ml_l_preset" &&
    ! grep -q 'Hand-written note' "$ml_l_preset" &&
    grep -q 'Monitor layout kept' "$stub/ml-notify"; then
    pass "with no detected monitors the flow writes the empty preset"
else
    fail "layout no-monitors: notify=$(cat "$stub/ml-notify" 2>/dev/null) preset=$(head -2 "$ml_l_preset")"
fi
printf '#!/bin/sh\nprintf "HDMI-A-1\\t1920x1080@60\\t0x0\\t1\\t1920\\n"\n' >"$stub/jq"
chmod +x "$stub/jq"

# The tui_input override never fails: a dismissed mode/scale prompt keeps the
# detected default, so an empty mode/scale can never be written.
cp "$stub/ml-l-preset-initial" "$ml_l_preset"
ml_run_layout "Single monitor
6
__ESC__
__ESC__
Keep this layout"
if grep -q '^MON_MODE=("1920x1080@60")$' "$ml_l_preset" &&
    grep -q '^MON_SCALE=("1")$' "$ml_l_preset" &&
    grep -q 'Monitor layout kept' "$stub/ml-notify"; then
    pass "a dismissed mode/scale prompt keeps the detected default"
else
    fail "layout dismissed prompts: preset=$(head -4 "$ml_l_preset") notify=$(cat "$stub/ml-notify" 2>/dev/null)"
fi
# The setsid stub shadows the real setsid for every later test in this file;
# drop it once the last monitor-layout test ran.
rm -f "$stub/setsid"

# --- Display page value cache (task 136) --------------------------------------

# The four percentage rows are i2c reads. The page must not wait for them:
# with a ddc-display.sh stub whose get blocks forever, the menu still appears
# (cold cache: four "?" rows) and the background probe starts on its own.
# shellcheck disable=SC2016 # the stub expands $* and ${DDC_BLOCK_LOG} at run time
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"${DDC_BLOCK_LOG}"\nexec sleep 300\n' \
    >"$stub/ddc-display.sh"
chmod +x "$stub/ddc-display.sh"

rm -rf "$stub/disp-cold-state" "$stub/disp-block-rows" "$stub/disp-block-pgid"
rm -f "$stub/disp-block-calls"
export DDC_BLOCK_LOG="$stub/disp-block-calls"
setsid bash -c '
    source "$1"
    stub_dir=$2
    printf "%s\n" "$$" >"$stub_dir/disp-block-pgid"
    STATE_DIR="$stub_dir/disp-cold-state"
    pick_icon() { printf "%s\n" "$@" >"$stub_dir/disp-block-rows"; return 1; }
    notify() { :; }
    display_page
' _ "$CC" "$stub" &
page_pid=""
for _ in {1..200}; do
    [[ -z $page_pid && -e $stub/disp-block-pgid ]] && page_pid=$(<"$stub/disp-block-pgid")
    [[ -n $page_pid ]] && [[ -e $stub/disp-block-rows ]] && break
    sleep 0.1
done
# The menu is up; give the background probe a moment to log its first read.
for _ in {1..20}; do
    [[ -s $stub/disp-block-calls ]] && break
    sleep 0.1
done
if [[ -e $stub/disp-block-rows ]] &&
    grep -q 'Brightness: ? %' "$stub/disp-block-rows" &&
    grep -q 'Contrast: ? %' "$stub/disp-block-rows" &&
    grep -q 'Sharpness: ? %' "$stub/disp-block-rows" &&
    grep -q 'Audio volume: ? %' "$stub/disp-block-rows" &&
    [[ -s $stub/disp-block-calls ]]; then
    pass "the Display page opens with ? rows while the VCP reads hang"
else
    fail "display cold open: rows=$(cat "$stub/disp-block-rows" 2>/dev/null) calls=$(cat "$stub/disp-block-calls" 2>/dev/null)"
fi
[[ -n $page_pid ]] && kill -- "-$page_pid" 2>/dev/null
[[ -n $page_pid ]] && wait "$page_pid" 2>/dev/null
rm -f "$stub/disp-block-pgid" "$stub/disp-block-calls"

# A warm cache answers the rows instantly, again without touching ddcutil.
rm -rf "$stub/disp-warm-state" "$stub/disp-warm-rows" "$stub/disp-warm-pgid"
mkdir -p "$stub/disp-warm-state/ddc-values"
printf '10 75\n12 40\n87 50\n62 30\n' >"$stub/disp-warm-state/ddc-values/all"
setsid bash -c '
    source "$1"
    stub_dir=$2
    printf "%s\n" "$$" >"$stub_dir/disp-warm-pgid"
    STATE_DIR="$stub_dir/disp-warm-state"
    pick_icon() { printf "%s\n" "$@" >"$stub_dir/disp-warm-rows"; return 1; }
    notify() { :; }
    display_page
' _ "$CC" "$stub" &
page_pid=""
for _ in {1..200}; do
    [[ -z $page_pid && -e $stub/disp-warm-pgid ]] && page_pid=$(<"$stub/disp-warm-pgid")
    [[ -n $page_pid ]] && [[ -e $stub/disp-warm-rows ]] && break
    sleep 0.1
done
if [[ -e $stub/disp-warm-rows ]] &&
    grep -q 'Brightness: 75 %' "$stub/disp-warm-rows" &&
    grep -q 'Contrast: 40 %' "$stub/disp-warm-rows" &&
    grep -q 'Sharpness: 50 %' "$stub/disp-warm-rows" &&
    grep -q 'Audio volume: 30 %' "$stub/disp-warm-rows" &&
    ! grep -q '? %' "$stub/disp-warm-rows"; then
    pass "the Display page serves the warm value cache without ddcutil"
else
    fail "display warm open: rows=$(cat "$stub/disp-warm-rows" 2>/dev/null)"
fi
[[ -n $page_pid ]] && kill -- "-$page_pid" 2>/dev/null
[[ -n $page_pid ]] && wait "$page_pid" 2>/dev/null

# A cold menu shows "?" while the background probe fills the cache from the
# monitor reads.
# shellcheck disable=SC2016 # the stub expands $2 and ${DDC_QUICK_LOG} at run time
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"${DDC_QUICK_LOG}"\ncase "$2" in\n  10) echo 60 ;;\n  12) echo 40 ;;\n  87) echo 50 ;;\n  62) echo 30 ;;\nesac\n' \
    >"$stub/ddc-display.sh"
chmod +x "$stub/ddc-display.sh"
rm -rf "$stub/disp-fill-state" "$stub/disp-fill-rows"
rm -f "$stub/disp-fill-calls"
export DDC_QUICK_LOG="$stub/disp-fill-calls"
(
    STATE_DIR="$stub/disp-fill-state"
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/disp-fill-rows"; return 1; }
    # shellcheck disable=SC2329
    notify() { :; }
    display_page
)
fill_cache="$stub/disp-fill-state/ddc-values/all"
for _ in {1..50}; do
    [[ $(cat "$fill_cache" 2>/dev/null) == $'10 60\n12 40\n87 50\n62 30' ]] && break
    sleep 0.1
done
if grep -q 'Brightness: ? %' "$stub/disp-fill-rows" &&
    [[ $(cat "$fill_cache" 2>/dev/null) == $'10 60\n12 40\n87 50\n62 30' ]]; then
    pass "the background probe fills the value cache behind the ? menu"
else
    fail "display fill: rows=$(cat "$stub/disp-fill-rows" 2>/dev/null) cache=$(cat "$fill_cache" 2>/dev/null)"
fi

# A successful set rewrites its cache entry right away, and a probe still
# reading older values must not clobber it: the probe re-checks the file and
# skips when a set changed it mid-flight. The in-flight guard keeps the page
# at one probe: exactly four get reads for the two renders.
# shellcheck disable=SC2016 # the stub expands $1/$2 and ${DDC_SET_LOG} at run time
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"${DDC_SET_LOG}"\nif [ "$1" = get ]; then\n  sleep 0.4\n  case "$2" in\n    10) echo 60 ;;\n    12) echo 40 ;;\n    87) echo 50 ;;\n    62) echo 30 ;;\n  esac\nfi\nexit 0\n' \
    >"$stub/ddc-display.sh"
chmod +x "$stub/ddc-display.sh"
rm -rf "$stub/disp-set-state" "$stub/disp-set-picks"
mkdir -p "$stub/disp-set-state/ddc-values"
printf '10 75\n12 40\n87 50\n62 30\n' >"$stub/disp-set-state/ddc-values/all"
rm -f "$stub/disp-set-calls" "$stub/disp-set-notes" "$stub/disp-set-rows"
export DDC_SET_LOG="$stub/disp-set-calls"
(
    STATE_DIR="$stub/disp-set-state"
    # shellcheck disable=SC2329
    pick_icon() {
        local n; n=$(cat "$stub/disp-set-picks" 2>/dev/null || echo 0); n=$((n + 1))
        echo "$n" >"$stub/disp-set-picks"
        printf '%s\n' "$@" >"$stub/disp-set-rows"
        if ((n == 1)); then printf '%s\n' "Brightness: 75 %"; return 0; fi
        return 1
    }
    # shellcheck disable=SC2329
    ask_text() { printf '%s\n' "42"; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/disp-set-notes"; }
    display_page
)
# Wait past the slow probe (4 x 0.4 s) so a clobbering probe would have written.
sleep 2.2
set_cache="$stub/disp-set-state/ddc-values/all"
get_count="$(grep -c '^get ' "$stub/disp-set-calls" 2>/dev/null || true)"
if grep -qxF 'set 10 42' "$stub/disp-set-calls" &&
    grep -qx '10 42' "$set_cache" &&
    grep -qx '12 40' "$set_cache" &&
    grep -qx '87 50' "$set_cache" &&
    grep -qx '62 30' "$set_cache" &&
    grep -q 'Brightness: 42%' "$stub/disp-set-notes" &&
    grep -q 'Brightness: 42 %' "$stub/disp-set-rows" &&
    [[ $get_count == 4 ]]; then
    pass "a successful set stores its value and the mid-probe set wins"
else
    fail "display set: calls=$(cat "$stub/disp-set-calls" 2>/dev/null) cache=$(cat "$set_cache" 2>/dev/null) notes=$(cat "$stub/disp-set-notes" 2>/dev/null) rows=$(cat "$stub/disp-set-rows" 2>/dev/null) gets=$get_count"
fi

# A probe that cannot read a code keeps that code's cached line: a transient
# i2c failure must not erase a known value.
# shellcheck disable=SC2016 # the stub expands $2 and ${DDC_QUICK_LOG} at run time
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"${DDC_QUICK_LOG}"\ncase "$2" in\n  10) exit 1 ;;\n  12) echo 60 ;;\n  87) echo 50 ;;\n  62) echo 30 ;;\nesac\n' \
    >"$stub/ddc-display.sh"
chmod +x "$stub/ddc-display.sh"
rm -rf "$stub/disp-keep-state" "$stub/disp-keep-rows"
mkdir -p "$stub/disp-keep-state/ddc-values"
printf '10 75\n12 40\n87 50\n62 30\n' >"$stub/disp-keep-state/ddc-values/all"
rm -f "$stub/disp-keep-calls"
export DDC_QUICK_LOG="$stub/disp-keep-calls"
(
    STATE_DIR="$stub/disp-keep-state"
    # shellcheck disable=SC2329
    pick_icon() { printf '%s\n' "$@" >"$stub/disp-keep-rows"; return 1; }
    # shellcheck disable=SC2329
    notify() { :; }
    display_page
)
keep_cache="$stub/disp-keep-state/ddc-values/all"
for _ in {1..50}; do
    grep -qx '12 60' "$keep_cache" 2>/dev/null && break
    sleep 0.1
done
if grep -qx '10 75' "$keep_cache" &&
    grep -qx '12 60' "$keep_cache" &&
    grep -qx '87 50' "$keep_cache" &&
    grep -qx '62 30' "$keep_cache"; then
    pass "a probe that cannot read a code keeps its cached line"
else
    fail "display keep: cache=$(cat "$keep_cache" 2>/dev/null)"
fi

# The cache is per monitor target: picking a monitor re-reads that target's
# file, and the probe for a single display passes --display to get.
rm -rf "$stub/disp-target-state" "$stub/disp-target-rows" "$stub/disp-target-picks"
mkdir -p "$stub/disp-target-state/ddc-values"
printf '10 11\n12 22\n87 33\n62 44\n' >"$stub/disp-target-state/ddc-values/all"
printf '10 66\n12 55\n87 44\n62 33\n' >"$stub/disp-target-state/ddc-values/2"
# shellcheck disable=SC2016 # the stub expands $1/$2 and ${DDC_QUICK_LOG} at run time
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"${DDC_QUICK_LOG}"\ncase "$1" in\n  list) printf "2\\tDEL:DELL P2411H\\n" ;;\nesac\ncase "$2" in\n  10) echo 60 ;;\n  12) echo 40 ;;\n  87) echo 50 ;;\n  62) echo 30 ;;\nesac\n' \
    >"$stub/ddc-display.sh"
chmod +x "$stub/ddc-display.sh"
rm -f "$stub/disp-target-calls"
export DDC_QUICK_LOG="$stub/disp-target-calls"
(
    STATE_DIR="$stub/disp-target-state"
    # shellcheck disable=SC2329
    pick_icon() {
        local n; n=$(cat "$stub/disp-target-picks" 2>/dev/null || echo 0); n=$((n + 1))
        echo "$n" >"$stub/disp-target-picks"
        printf '%s\n' "$@" >"$stub/disp-target-rows"
        case "$n" in
            1) printf '%s\n' "Monitor: All monitors" ;;
            2) printf '%s\n' "DEL:DELL P2411H" ;;
            *) return 1 ;;
        esac
    }
    # shellcheck disable=SC2329
    notify() { :; }
    display_page
)
if grep -q 'Monitor: DEL:DELL P2411H' "$stub/disp-target-rows" &&
    grep -q 'Brightness: 66 %' "$stub/disp-target-rows" &&
    grep -q 'Contrast: 55 %' "$stub/disp-target-rows" &&
    ! grep -q 'Brightness: 11 %' "$stub/disp-target-rows"; then
    pass "the Display page reads the per-target value cache"
else
    fail "display target: rows=$(cat "$stub/disp-target-rows" 2>/dev/null)"
fi

# The probe of a single display writes that target's file and passes
# --display through to every get.
rm -rf "$stub/disp-unit-state"
rm -f "$stub/disp-unit-calls"
export DDC_QUICK_LOG="$stub/disp-unit-calls"
(
    STATE_DIR="$stub/disp-unit-state"
    # shellcheck disable=SC2034 # read by display_refresh_bg in the sourced script
    DDC_VALUES_BG=""
    display_refresh_bg 2 10 12 87 62
    for _ in {1..50}; do
        [[ -s "$STATE_DIR/ddc-values/2" ]] && break
        sleep 0.1
    done
)
if grep -qxF 'get 10 --display 2' "$stub/disp-unit-calls" &&
    grep -qxF 'get 62 --display 2' "$stub/disp-unit-calls" &&
    [[ $(cat "$stub/disp-unit-state/ddc-values/2" 2>/dev/null) == $'10 60\n12 40\n87 50\n62 30' ]]; then
    pass "display_refresh_bg probes one display and writes its own cache file"
else
    fail "display refresh unit: calls=$(cat "$stub/disp-unit-calls" 2>/dev/null) cache=$(cat "$stub/disp-unit-state/ddc-values/2" 2>/dev/null)"
fi

# The cache helpers round-trip values, replace a code's line in place and
# reject garbage without corrupting the file.
rm -rf "$stub/disp-cache-unit"
(
    STATE_DIR="$stub/disp-cache-unit"
    file="$(display_cache_file all)"
    [[ $file == "$STATE_DIR/ddc-values/all" ]] || exit 11
    [[ $(display_cache_file 2) == "$STATE_DIR/ddc-values/2" ]] || exit 12
    display_cache_store "$file" 10 42 || exit 13
    display_cache_store "$file" 12 55 || exit 14
    display_cache_store "$file" 10 77 || exit 15
    [[ $(display_cache_get "$file" 10) == 77 ]] || exit 16
    [[ $(display_cache_get "$file" 12) == 55 ]] || exit 17
    [[ -z $(display_cache_get "$file" 87) ]] || exit 18
    display_cache_store "$file" 87 abc || exit 19
    [[ -z $(display_cache_get "$file" 87) ]] || exit 20
    [[ $(cat "$file") == $'10 77\n12 55' ]] || exit 21
)
rc=$?
if ((rc == 0)); then
    pass "display cache helpers round-trip and reject garbage"
else
    fail "display cache helpers failed at step $rc"
fi

# --- Recording page save (task 157) -----------------------------------------
# record_save owns MODE/AUDIO/FPS/OUTPUT and rewrites them, but must not drop
# lines it does not manage: a hand-set NO_DMABUF and comments survive a save.

# A first save with no file writes exactly the four managed keys (no stray
# blank line from the empty kept-buffer).
rm -f "$XDG_CONFIG_HOME/dotfiles/record.conf"
(
    record_config_values
    record_save
)
if [[ $(cat "$XDG_CONFIG_HOME/dotfiles/record.conf") == $'MODE=region\nAUDIO=system\nFPS=60\nOUTPUT=' ]]; then
    pass "record_save with no existing file writes the four managed keys"
else
    fail "fresh record_save: $(cat "$XDG_CONFIG_HOME/dotfiles/record.conf" 2>/dev/null)"
fi

# Drive the page: change the audio source, then cancel. The hand-set lines
# must survive the rewrite, and the rewritten managed key must be new.
rec_conf="$XDG_CONFIG_HOME/dotfiles/record.conf"
printf 'MODE=region\n# hand note\nNO_DMABUF=1\nAUDIO=system\nFPS=60\nOUTPUT=\n' \
    >"$rec_conf"
(
    # pick_icon runs in a command substitution, so the call counter lives on
    # disk: the first call is the page (pick the Audio row), the second the
    # audio source menu (pick Microphone), the third cancels the loop.
    # shellcheck disable=SC2329 # subshell override, called by record_page
    pick_icon() {
        local n=0
        [[ -r $stub/record-n ]] && n="$(<"$stub/record-n")"
        printf '%s\n' "$((n + 1))" >"$stub/record-n"
        case "$n" in
            0) printf '%s\n' "Audio: system" ;;
            1) printf '%s\n' "Microphone" ;;
            *) return 1 ;;
        esac
    }
    # shellcheck disable=SC2329 # subshell override, called by record_page
    notify() { printf '%s\n' "$*" >>"$stub/record-notify"; }
    record_page
)
if grep -qxF 'AUDIO=mic' "$rec_conf" &&
    grep -qxF 'MODE=region' "$rec_conf" &&
    grep -qxF 'FPS=60' "$rec_conf" &&
    grep -qxF 'OUTPUT=' "$rec_conf" &&
    grep -qxF 'NO_DMABUF=1' "$rec_conf" &&
    grep -qxF '# hand note' "$rec_conf" &&
    [[ $(grep -c '^NO_DMABUF=' "$rec_conf") == 1 ]]; then
    pass "record_save rewrites the managed keys and keeps a hand-set NO_DMABUF"
else
    fail "record_save dropped or duplicated a key: $(cat "$rec_conf")"
fi
if grep -qxF 'Recording audio: mic' "$stub/record-notify" 2>/dev/null; then
    pass "the driven record_page saves and notifies"
else
    fail "record_page did not notify after saving: $(cat "$stub/record-notify" 2>/dev/null)"
fi
rm -f "$stub/record-n" "$stub/record-notify"

# --- Configs tab and per-app sections (tasks 173, 182) --------------------------
# Task 182 moved the app rows out of the Configuration tab into their own
# top-level Configs tab; Configuration keeps the system rows. Each section
# still lists that app's config files for editing and, where the tool has a
# verified reload path, a Reload/Restart row (task 173). The Fish section
# additionally carries the moved Tide row.

# The Configs tab lists every app section and no flat "Config files".
rm -f "$stub/app-cfg-rows"
(
    # shellcheck disable=SC2329 # called by configs_page
    pick_icon() { printf '%s\n' "$@" >"$stub/app-cfg-rows"; return 1; }
    # shellcheck disable=SC2329
    notify() { :; }
    configs_page
) >/dev/null
missing=0
for app in Hyprland Waybar Rofi Kitty Dunst Fish Matugen; do
    grep -qE "\|$app\$" "$stub/app-cfg-rows" || missing=1
done
if ((missing == 0)) && ! grep -qF 'Config files' "$stub/app-cfg-rows" &&
    ! grep -qE '\|Tide$' "$stub/app-cfg-rows"; then
    pass "the Configs tab lists one row per app section"
else
    fail "Configs app rows: $(cat "$stub/app-cfg-rows" 2>/dev/null)"
fi

# Configuration keeps the system rows only: none of the app rows, no Tide.
rm -f "$stub/config-app-rows"
(
    # shellcheck disable=SC2329 # called by configuration_page
    pick_icon() { printf '%s\n' "$@" >"$stub/config-app-rows"; return 1; }
    # shellcheck disable=SC2329
    notify() { :; }
    configuration_page
) >/dev/null
leaked=0
for app in Hyprland Waybar Rofi Kitty Dunst Fish Matugen Tide; do
    grep -qE "\|$app\$" "$stub/config-app-rows" && leaked=1
done
if ((leaked == 0)) && grep -qE '\|Sound$' "$stub/config-app-rows"; then
    pass "Configuration keeps the system rows only"
else
    fail "Configuration rows: $(cat "$stub/config-app-rows" 2>/dev/null)"
fi

# The Waybar row's glyph must exist in the installed JetBrainsMono Nerd Font:
# U+F889 rendered as tofu because no installed font carries it (task 182).
waybar_cp="$(sed -n "s/.*\\\\u\([0-9a-fA-F]\{4\}\)|Waybar.*/\1/p" "$CC" | head -n1)"
if [[ -z $waybar_cp ]]; then
    fail "no escaped glyph found for the Waybar row in $CC"
elif ! command -v python3 >/dev/null 2>&1 || ! python3 -c 'import fontTools' >/dev/null 2>&1; then
    pass "the Waybar row glyph is U+$waybar_cp (font scan skipped: no python3/fontTools)"
else
    waybar_font="$(python3 - "$waybar_cp" <<'PY'
import glob
import sys

from fontTools.ttLib import TTFont

cp = int(sys.argv[1], 16)
paths = (glob.glob('/usr/share/fonts/**/JetBrainsMonoNerdFont*.ttf', recursive=True) +
         glob.glob('/usr/local/share/fonts/**/JetBrainsMonoNerdFont*.ttf', recursive=True))
if not paths:
    print('no-font')  # guard-skip marker: environment lacks the font
    sys.exit(0)
for path in paths:
    if cp in TTFont(path, lazy=True).getBestCmap():
        print(path)
        break
PY
)"
    if [[ $waybar_font == no-font ]]; then
        pass "the Waybar row glyph is U+$waybar_cp (scan skipped: no JetBrainsMono Nerd Font installed)"
    elif [[ -n $waybar_font ]]; then
        pass "the Waybar row glyph U+$waybar_cp is in the font cmap"
    else
        fail "the Waybar row glyph U+$waybar_cp is in no installed JetBrainsMono Nerd Font (tofu, task 182)"
    fi
fi

# Each section lists its files (edit rows) and its reload row, where the tool
# has one. Cancel returns from the section without action.
capture_app_rows() {
    local app="$1" out="$2"
    rm -f "$out"
    (
        # shellcheck disable=SC2329 # called by app_config_page
        pick_icon() { printf '%s\n' "$@" >"$out"; return 1; }
        # shellcheck disable=SC2329
        notify() { :; }
        app_config_page "$app"
    ) >/dev/null
}

check_app_section() {
    local app="$1" out="$2"
    shift 2
    local want missing=0
    capture_app_rows "$app" "$out"
    for want in "$@"; do
        grep -qF -- "$want" "$out" || missing=1
    done
    if ((missing == 0)); then
        pass "the $app section lists its files and reload row"
    else
        fail "the $app section misses rows: $(cat "$out" 2>/dev/null)"
    fi
}

check_app_section Hyprland "$stub/app-hyprland" \
    hyprland.lua control-center.lua hyprlock.conf hypridle.conf "Reload Hyprland"
check_app_section Waybar "$stub/app-waybar" \
    config.jsonc style.css "Restart Waybar"
check_app_section Kitty "$stub/app-kitty" kitty.conf "Reload Kitty"
check_app_section Dunst "$stub/app-dunst" dunstrc "Reload Dunst"

# Rofi, Fish and Matugen have no reload path: their config is read per
# launch / per shell start / per matugen run, so no Reload/Restart row. The
# Fish section additionally carries the Tide configure action row (task 182).
for app in Rofi Fish Matugen; do
    capture_app_rows "$app" "$stub/app-$app"
done
if grep -qF 'launcher.rasi' "$stub/app-Rofi" &&
    grep -qF 'config.fish' "$stub/app-Fish" &&
    grep -qF 'config.toml' "$stub/app-Matugen" &&
    ! grep -qE 'Reload|Restart' "$stub/app-Rofi" "$stub/app-Fish" "$stub/app-Matugen"; then
    pass "the Rofi, Fish and Matugen sections show files without a reload row"
else
    fail "files-only sections: rofi=$(cat "$stub/app-Rofi" 2>/dev/null) fish=$(cat "$stub/app-Fish" 2>/dev/null) matugen=$(cat "$stub/app-Matugen" 2>/dev/null)"
fi

# The Fish section carries the Tide row the Configuration tab lost (task 182).
if grep -qF 'Tide configure' "$stub/app-Fish"; then
    pass "the Fish section lists the Tide configure row"
else
    fail "Fish rows: $(cat "$stub/app-Fish" 2>/dev/null)"
fi

# Tide configure runs like the old Configuration row: the fish gate
# (ensure_config_dep) then tide_configure launches 'fish -c tide configure'.
rm -f "$stub/tide-terminal-calls" "$stub/app-notes"
printf '#!/bin/sh\nexit 0\n' >"$stub/fish"
chmod +x "$stub/fish"
(
    # shellcheck disable=SC2329 # called by tide_configure
    run_terminal() { printf '%s\n' "$*" >>"$stub/tide-terminal-calls"; }
    # shellcheck disable=SC2329 # called by app_config_page
    pick_icon() { printf '%s\n' "Tide configure"; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/app-notes"; }
    app_config_page Fish
) >/dev/null
if grep -qxF "fish -c 'tide configure'" "$stub/tide-terminal-calls" 2>/dev/null; then
    pass "the Fish section runs tide configure in a terminal"
else
    fail "tide configure: calls=$(cat "$stub/tide-terminal-calls" 2>/dev/null) notes=$(cat "$stub/app-notes" 2>/dev/null)"
fi

# Missing fish: the row reports like the old Configuration row did and no
# terminal opens.
rm -f "$stub/tide-terminal-calls" "$stub/app-notes"
(
    # shellcheck disable=SC2329 # called by ensure_config_dep
    have() { return 1; }
    # shellcheck disable=SC2329 # called by tide_configure
    run_terminal() { printf '%s\n' "$*" >>"$stub/tide-terminal-calls"; }
    # shellcheck disable=SC2329 # called by app_config_page
    pick_icon() { printf '%s\n' "Tide configure"; }
    # shellcheck disable=SC2329
    notify() { printf '%s\n' "$*" >>"$stub/app-notes"; }
    app_config_page Fish
) >/dev/null
if grep -qxF 'fish is not installed; install it from the Install page' "$stub/app-notes" 2>/dev/null &&
    [[ ! -e $stub/tide-terminal-calls ]]; then
    pass "the Fish section reports when fish is missing"
else
    fail "tide without fish: notes=$(cat "$stub/app-notes" 2>/dev/null) calls=$(cat "$stub/tide-terminal-calls" 2>/dev/null)"
fi

# A file row opens through open_config with the app's config path.
rm -f "$stub/app-edit-call"
(
    # shellcheck disable=SC2329 # called by app_config_page
    pick_icon() { printf '%s\n' "hyprland.lua"; }
    # shellcheck disable=SC2329 # called by app_config_page
    open_config() { printf '%s\n' "$*" >>"$stub/app-edit-call"; }
    app_config_page Hyprland
) >/dev/null
if grep -qxF "$XDG_CONFIG_HOME/hypr/hyprland.lua" "$stub/app-edit-call" 2>/dev/null; then
    pass "the Hyprland section opens hyprland.lua through open_config"
else
    fail "hyprland.lua edit: $(cat "$stub/app-edit-call" 2>/dev/null)"
fi

# The reload rows run each tool's verified command and keep their notify text.
# hyprctl
rm -f "$stub/hyprctl-app-calls" "$stub/app-notes"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/hyprctl-app-calls"\n' "$stub" \
    >"$stub/hyprctl"
chmod +x "$stub/hyprctl"
(
    # shellcheck disable=SC2329 # called by app_config_page
    pick_icon() { printf '%s\n' "Reload Hyprland"; }
    # shellcheck disable=SC2329 # called by app_config_page
    notify() { printf '%s\n' "$*" >>"$stub/app-notes"; }
    app_config_page Hyprland
) >/dev/null
if grep -qxF 'reload' "$stub/hyprctl-app-calls" 2>/dev/null &&
    grep -qxF 'Hyprland reloaded' "$stub/app-notes" 2>/dev/null; then
    pass "the Hyprland section reloads with hyprctl reload and notifies"
else
    fail "hyprland reload: calls=$(cat "$stub/hyprctl-app-calls" 2>/dev/null) notes=$(cat "$stub/app-notes" 2>/dev/null)"
fi

# waybar: the restart row runs waybar_restart (pkill + managed start) and
# notifies. The pgrep override reports waybar gone so the wait loop breaks.
rm -f "$stub/pkill-app-calls" "$stub/uwsm-app-calls" "$stub/app-notes"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/pkill-app-calls"\nexit 0\n' "$stub" \
    >"$stub/pkill"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/uwsm-app-calls"\n' "$stub" \
    >"$stub/uwsm"
chmod +x "$stub/pkill" "$stub/uwsm"
(
    # shellcheck disable=SC2329 # called by waybar_restart
    pgrep() { return 1; }
    # shellcheck disable=SC2329 # called by app_config_page
    pick_icon() { printf '%s\n' "Restart Waybar"; }
    # shellcheck disable=SC2329 # called by app_config_page
    notify() { printf '%s\n' "$*" >>"$stub/app-notes"; }
    app_config_page Waybar
) >/dev/null
# waybar_start backgrounds the launch: wait for its log line.
for _ in {1..50}; do
    [[ -s "$stub/uwsm-app-calls" ]] && break
    sleep 0.1
done
if grep -qxF -- '-x waybar' "$stub/pkill-app-calls" 2>/dev/null &&
    grep -q 'app -- waybar -c' "$stub/uwsm-app-calls" 2>/dev/null &&
    grep -qxF 'Waybar restarted' "$stub/app-notes" 2>/dev/null; then
    pass "the Waybar section restarts waybar and notifies"
else
    fail "waybar restart: pkill=$(cat "$stub/pkill-app-calls" 2>/dev/null) uwsm=$(cat "$stub/uwsm-app-calls" 2>/dev/null) notes=$(cat "$stub/app-notes" 2>/dev/null)"
fi

# kitty: SIGUSR1 through pkill, the signal the matugen post_hook sends.
rm -f "$stub/pkill-app-calls" "$stub/app-notes"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/pkill-app-calls"\nexit 0\n' "$stub" \
    >"$stub/pkill"
chmod +x "$stub/pkill"
(
    # shellcheck disable=SC2329 # called by app_config_page
    pick_icon() { printf '%s\n' "Reload Kitty"; }
    # shellcheck disable=SC2329 # called by app_config_page
    notify() { printf '%s\n' "$*" >>"$stub/app-notes"; }
    app_config_page Kitty
) >/dev/null
if grep -qxF -- '-SIGUSR1 kitty' "$stub/pkill-app-calls" 2>/dev/null &&
    grep -qxF 'Kitty reloaded' "$stub/app-notes" 2>/dev/null; then
    pass "the Kitty section reloads with pkill -SIGUSR1 and notifies"
else
    fail "kitty reload: calls=$(cat "$stub/pkill-app-calls" 2>/dev/null) notes=$(cat "$stub/app-notes" 2>/dev/null)"
fi

# A failing pkill (kitty not running) reports instead of claiming a reload.
rm -f "$stub/pkill-app-calls" "$stub/app-notes"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/pkill-app-calls"\nexit 1\n' "$stub" \
    >"$stub/pkill"
chmod +x "$stub/pkill"
(
    # shellcheck disable=SC2329 # called by app_config_page
    pick_icon() { printf '%s\n' "Reload Kitty"; }
    # shellcheck disable=SC2329 # called by app_config_page
    notify() { printf '%s\n' "$*" >>"$stub/app-notes"; }
    app_config_page Kitty
) >/dev/null
if grep -qxF 'Kitty is not running' "$stub/app-notes" 2>/dev/null &&
    ! grep -qxF 'Kitty reloaded' "$stub/app-notes" 2>/dev/null; then
    pass "the Kitty section reports when kitty is not running"
else
    fail "kitty not running: notes=$(cat "$stub/app-notes" 2>/dev/null)"
fi

# dunst: dunstctl reload, the command the matugen post_hook runs.
rm -f "$stub/dunstctl-app-calls" "$stub/app-notes"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/dunstctl-app-calls"\nexit 0\n' "$stub" \
    >"$stub/dunstctl"
chmod +x "$stub/dunstctl"
(
    # shellcheck disable=SC2329 # called by app_config_page
    pick_icon() { printf '%s\n' "Reload Dunst"; }
    # shellcheck disable=SC2329 # called by app_config_page
    notify() { printf '%s\n' "$*" >>"$stub/app-notes"; }
    app_config_page Dunst
) >/dev/null
if grep -qxF 'reload' "$stub/dunstctl-app-calls" 2>/dev/null &&
    grep -qxF 'Dunst reloaded' "$stub/app-notes" 2>/dev/null; then
    pass "the Dunst section reloads with dunstctl reload and notifies"
else
    fail "dunst reload: calls=$(cat "$stub/dunstctl-app-calls" 2>/dev/null) notes=$(cat "$stub/app-notes" 2>/dev/null)"
fi

# The Menu keeps its actions but no longer carries the two reload rows.
rm -f "$stub/menu-app-rows"
(
    # shellcheck disable=SC2034 # read by the row labels
    REAL_HOME="$stub/feat-home"
    # shellcheck disable=SC2034
    STATE_DIR="$stub/feat-state"
    # shellcheck disable=SC2329 # called by menu_page
    pick_icon() { printf '%s\n' "$@" >"$stub/menu-app-rows"; return 1; }
    # shellcheck disable=SC2329
    notify() { :; }
    menu_page
) >/dev/null
if ! grep -qE 'Reload Hyprland|Restart Waybar' "$stub/menu-app-rows" &&
    grep -q 'Lock' "$stub/menu-app-rows"; then
    pass "the Menu no longer carries the reload rows"
else
    fail "menu rows: $(cat "$stub/menu-app-rows" 2>/dev/null)"
fi

# The flat pick is replaced, not kept beside the sections.
if declare -F config_files_page >/dev/null; then
    fail "config_files_page is still defined"
else
    pass "the flat config_files_page is gone"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
