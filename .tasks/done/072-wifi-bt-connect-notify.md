# control-center: Wi-Fi/Bluetooth connect opens a terminal instead of notifying

Connecting to Wi-Fi or a Bluetooth device from the control center opens a
terminal window (kitty via `run_terminal --hold`) that runs `nmcli device wifi
connect` / `bluetoothctl connect` and shows the result with "Press any key to
close". The user wants no terminal: the connection should run silently and
finish with a desktop notification (connected / failed).

Relevant code in `modules/control-center/home/.local/bin/dotfiles-control-center`:

- `wifi_connect()` — `run_terminal --hold "nmcli device wifi connect <ssid> --ask"`.
- `bluetooth_connect()` — `run_terminal --hold "bluetoothctl connect <mac>"`.
- Existing `run_and_notify()` helper (run + notify success/failure) is a
  natural fit; check whether it covers the failure output usefully.

## Goal

Pick a network/device in the control center, then no terminal window appears;
a `notify-send` notification reports the connection result instead.

## Subtasks

- [ ] Interview at pickup: Wi-Fi password entry — `--ask` needs a prompt;
      acceptable to ask the password via rofi/dmenu prompt, or keep `--ask`
      only when the network is open, or something else.
- [ ] Replace `run_terminal --hold` in `wifi_connect` with background run +
      notification (reuse `run_and_notify` or equivalent).
- [ ] Same for `bluetooth_connect`.
- [ ] Extend `tests/control-center.sh` coverage if feasible.
- [ ] `make lint` + matching tests; `code-review`; commit.

---
date: 2026-12-13
commit: `6949eec`
files: `modules/control-center/home/.local/bin/dotfiles-control-center tests/control-center.sh`
check: 1. Wi-Fi → Connect: a network connected before connects without a password prompt; a new secured network asks for the password (masked input) and then notifies the result; an open network connects without a prompt.
    2. Wi-Fi and Bluetooth pages each show one stateful row — 'Disable Wi-Fi' / 'Enable Wi-Fi' and 'Disable Bluetooth' / 'Enable Bluetooth' (no colon) — following the radio/power state; toggling flips the state and the row label updates after reopening the page.
    3. Wi-Fi → Status: device rows render in rofi, no terminal window.
    4. Bluetooth → Status: controller fields (Name, Alias, Powered, Discoverable, Pairable) render in rofi, no terminal window.
    5. Connect rows on both pages still notify instead of opening a terminal (072 original).
done: Live-verified (commits 21a5604, fd28646, 6949eec): Wi-Fi/Bluetooth connect notifies instead of opening a terminal, saved profiles skip the password prompt, the middle rows toggle the radio/power with Enable/Disable labels, and both Status rows render in rofi.
notes: Autonomous run: interview subtask resolved from the task body (rofi/dmenu password prompt pre-approved as acceptable).
  Verified against the sandbox tools: nmcli man — 'wifi connect SSID [password password]'; --ask prompts on a TTY; without --ask nmcli falls back to a secret agent (none runs on this Hyprland system). 'device wifi list' exposes a SECURITY field, empty for open networks (nmcli-examples). rofi 2.1.2 dmenu mode has -password (masks input with '*'), verified via rofi -help.
  Design: keep the SSID-only picker; after the pick, read SECURITY from the cached scan ('-t -f SSID,SECURITY device wifi list', no rescan). Open network -> 'nmcli device wifi connect <ssid>'; secured -> masked rofi prompt (ask_text --password) then 'connect <ssid> password <pw>'. Both go through the existing synchronous run_and_notify; the Wi-Fi page exits right after, so the user only waits for the notification. Bluetooth: 'run_and_notify "Bluetooth connected" bluetoothctl connect <mac>'.
  run_and_notify failure path is useful as-is: nmcli/bluetoothctl print a single 'Error: ...' / 'Failed to connect: ...' line on stderr, captured with 2>&1, tail -n1 lands in the notification.
  Known trade-off: the password is briefly visible in the process list (nmcli has no stdin-secret option); accepted for a single-user machine.
  Status rows (nmcli device status / bluetoothctl show) keep run_terminal --hold — the task only covers Connect.
  Code review (Standards+Spec subagents) findings and dispositions:
  - Both flagged the SECURITY lookup 'awk -F:': nmcli -t escapes : and \ (man nmcli -e, default yes), so SSID 'Home:Net' prints as 'Home\:Net:WPA2' and the split never matches; such a secured network reads as open. Kept as-is: such SSIDs already fail end-to-end before and after this change (the picker lists the escaped form and connect receives it literally — the old --ask flow failed identically), so fixing only the lookup has no user-visible effect. Filed as todo/135 for the end-to-end unescape fix.
  - Password rides in nmcli argv (/proc/<pid>/cmdline while it runs) — a mild regression vs --ask's non-echoing TTY prompt; nmcli has no stdin-secret option (man), accepted for a single-user machine (already noted above).
  - Test stub nit: one new stub used [[ ]] under #!/bin/sh; switched to [ ] for portability (the file's heredoc stubs already use [[ ]] under sh, so this is consistency, not a bug).
  - Duplicated subshell helpers across the four new tests: kept — the subshell-override pattern is the established style of tests/control-center.sh.
  - Mutation checks for the new tests: three mutations (run_terminal restored in the secured branch, in bluetooth_connect, and --password dropped from the ask_text call) each turned exactly the matching test(s) red; restored, full file green (56 passed), make lint ok.
  Live-feedback follow-ups folded into this task: fd28646 adds the radio toggle, rofi Status rows and the saved-profile no-re-prompt on top of 21a5604 (connect notifies). The saved-profile check uses 'nmcli -t -f NAME connection show' — same escaping limitation as todo/135.
