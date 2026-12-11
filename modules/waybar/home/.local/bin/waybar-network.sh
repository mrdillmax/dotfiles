#!/usr/bin/env bash
# Network status driven by `nmcli monitor` events + periodic connectivity
# check.  A connected link is not the same as a working internet connection:
# captive portals and dead uplinks still report "connected".  We detect both
# the link state (nmcli monitor) and the internet reachability (nmcli
# connectivity check) so that an ISP outage is noticed even when the link
# stays up and nmcli emits no event.
set -uo pipefail

NMCLI="${NMCLI_BIN:-nmcli}"
IP="${IP_BIN:-ip}"
CHECK_INTERVAL=60

# ---------------------------------------------------------------------------
# Connectivity check — uses NM's built-in probe, no extra ping.
# Returns 0 when the connection is "full" (internet reachable).
# ---------------------------------------------------------------------------
online_check() {
    local result
    result="$("$NMCLI" -t networking connectivity check 2>/dev/null)"
    [[ $result == full ]]
}

# ---------------------------------------------------------------------------
# Print a JSON status line for the current network state.
# Three classes: online | no-internet | offline
# ---------------------------------------------------------------------------
print_status() {
    local type state _connection device icon label ip
    icon=""
    label=""
    device=""
    while IFS=: read -r type state _connection device; do
        [[ $state == connected ]] || continue
        case "$type" in
            wifi)
                icon="\uf1eb"
                label="Wi-Fi"
                state="wifi"
                break
                ;;
            ethernet)
                icon="\uf0e8"
                label="Ethernet"
                state="ethernet"
                break
                ;;
        esac
    done < <("$NMCLI" -t -f TYPE,STATE,CONNECTION,DEVICE device status 2>/dev/null)

    # No active link → offline
    if [[ -z $label ]]; then
        printf '{"text":"\uf05e","alt":"offline","tooltip":"Network: offline (click to connect)","class":"offline"}\n'
        return 0
    fi

    # Get IP for the tooltip
    if [[ -n $device ]]; then
        ip="$("$IP" -4 -o addr show dev "$device" 2>/dev/null | awk '{print $4; exit}')"
    fi

    # Check internet reachability
    if ! online_check; then
        printf '{"text":"\\uf071","alt":"%s","tooltip":"%s%s: connected, no internet","class":"no-internet"}\n' \
            "$state" "$label" "${ip:+ ($ip)}"
        return 0
    fi

    # Fully connected
    printf '{"text":"%s","alt":"%s","tooltip":"%s%s"}\n' \
        "$icon" "$state" "$label" "${ip:+ ($ip)}"
}

# ---------------------------------------------------------------------------
# One-shot mode (used by tests and the Waybar config).
# ---------------------------------------------------------------------------
if [[ ${1:-} == --once ]]; then
    print_status
    exit 0
fi

# ---------------------------------------------------------------------------
# Streaming mode: react to nmcli monitor events and also run a periodic
# connectivity check.  The periodic check catches ISP outages that happen
# while the link stays up (nmcli would not emit an event in that case).
#
# We use a FIFO so the background periodic checker can wake the main loop
# without blocking or busy-waiting.
# ---------------------------------------------------------------------------
# A private directory (not a predictable name) keeps mkfifo race-free.
_fifo_dir="$(mktemp -d)"
_fifo="$_fifo_dir/fifo"
mkfifo "$_fifo"
trap 'rm -rf "$_fifo_dir"; kill "$_nmcli_pid" "$_periodic_pid" 2>/dev/null; wait 2>/dev/null' EXIT

# Open FIFO for read+write so it never gets EOF when writers exit.
exec 3<>"$_fifo"

# nmcli monitor events → FIFO
$NMCLI monitor 2>/dev/null >&3 &
_nmcli_pid=$!

# Periodic checker → FIFO
(
    while true; do
        sleep "$CHECK_INTERVAL"
        printf x >&3
    done
) &
_periodic_pid=$!

# Initial status
print_status

# Main loop: read from FIFO (gets both nmcli events and periodic signals)
while IFS= read -r _; do
    print_status
done <&3
