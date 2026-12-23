# control-center: Configuration page does not open (top priority)

Opening Configuration in the control center hangs forever: the rofi menu
never appears, no error message shows, nothing is written to stderr, and
the script never exits (user interview, 2026-12-07; the earlier "error on
screen" wording was wrong — it is a silent hang). User's machine: Arch
desktop, bluez installed, no Bluetooth adapter attached.

## Diagnosis (confirmed on the live machine)

`configuration_page` (modules/control-center/home/.local/bin/
dotfiles-control-center, ~line 1784) builds its row list before it
launches rofi. The Wi-Fi/Bluetooth rows are gated by hardware probes that
can block forever:

- `bluetooth_hardware_present()` (~line 1308): the sysfs glob
  `/sys/class/bluetooth/*` is empty (no adapter), so the function falls
  through to `bluetoothctl list` with no timeout. Live confirmation from
  the user: `timeout 5 bluetoothctl list; echo $?` exits 124 — the
  command hangs forever (bluetoothd not serving D-Bus). stderr is
  discarded (`2>/dev/null`) and stdout is captured in `$( )`, so nothing
  is printed and the page never opens. This matches every symptom.
- `wifi_hardware_present()` (~line 1301) has the same pattern:
  `nmcli -t -f TYPE device` with no timeout. It runs before the Bluetooth
  probe; whether it hangs on the user's machine was not tested. Guard
  both — one mechanism, two call sites (both only in configuration_page).

Ruled out: the rofi theme (shared with the main menu, which opens fine);
`0fd45dd` (only reroutes the Keybinds row after a selection);
`ddc-display.sh available` (ddcutil works on the user's machine, result
cached, 1-2 s first call). Timeline: the Bluetooth probe arrived with
`10ae46f` (2026-11-21); the user's estimate of when it broke matches.

The sandbox reproduces the hang mechanism (bluetoothctl exists in the
sandbox image and its D-Bus commands block: `--version` fast,
`show`/`list` hang), so the bug class is testable without the live
machine.

## Subtasks

- [x] `timeout`-guard both hardware probes in `dotfiles-control-center`:
      `wifi_hardware_present` (nmcli) and `bluetooth_hardware_present`
      (bluetoothctl). Repo style exists already: `timeout 5 magick ...`
      in the same file (lines 934, 1023). A hanging probe must degrade to
      "row hidden", never to "page never opens". Add a short comment
      saying why the timeout is there.
- [x] TDD (tdd skill): behavior tests in `tests/control-center.sh` —
      stub `bluetoothctl`/`nmcli` that block (`sleep 300`), assert the
      probes return bounded (wrap the call in `timeout`, expect a non-124
      exit) and that `configuration_page` reaches `pick_icon` despite the
      hanging probes. Mutation check: remove the guard → test red,
      restore → green.
- [x] Sweep the same file for other unguarded blocking calls on the
      page-open path (e.g. `ddc-display.sh available` → `ddcutil detect`):
      fix only real hang risks, otherwise record them as residual risk in
      `notes:`.
- [x] `make lint` + `./tests/run.sh`; `code-review` on the diff; commit;
      move to `unverified/` with the live check: Control Center →
      Configuration opens immediately; on this desktop (bluez, no
      adapter) the Bluetooth row is absent.

---
date: 2026-12-10
commit: `cddfcd2, 4535f9b, 0e291de`
files: `modules/control-center/home/.local/bin/dotfiles-control-center tests/control-center.sh`
check: Control Center -> Configuration opens immediately (Bluetooth probe is sysfs-only, no multi-second wait); on this desktop (bluez, no adapter) the Bluetooth row is absent, on a laptop with an adapter it appears. Also finish task 025 afterwards (it was blocked by this).
done: User verified live 2026-12-10: Configuration opens fine, no hang.
notes: interview 2026-12-07 (answers): Q1 no message or error anywhere,
  terminal silent, script never exits, infinite loading; Q2 hangs
  forever; Q3 bluez installed, no adapter, live `timeout 5 bluetoothctl
  list` → exit 124 (root cause confirmed); Q4 breakage window uncertain,
  roughly 10ae46f..f604001, consistent with the diagnosis. Earlier
  sandbox static repro (2026-12-06, old progress.md): sourcing the script
  and calling `configuration_page` hangs exactly at
  `bluetooth_hardware_present` → `bluetoothctl list`. User instruction
  2026-12-07: do not implement in the interview session; a fresh agent
  executes the plan above (task sits in doing/, ready for autonomous
  mode).
  Blocks live verification of task 025 (unverified/): user could not open Configuration during the 025 check on 2026-12-07; finish 025 after this fix.
  Implementation 2026-12-07: `timeout 5` added to nmcli in
  `wifi_hardware_present` and bluetoothctl in
  `bluetooth_hardware_present` (repo style: `timeout 5 magick`). TDD:
  red phase reproduced the hang (both probes rc=124 under an 8 s outer
  timeout; Configuration page never reached pick_icon) — this doubles as
  the mutation check; after the guard both new tests in
  tests/control-center.sh pass. Tests stub nmcli/bluetoothctl with
  `exec sleep 300`; the page test runs in a setsid group so a red run
  kills the blocking stubs instead of leaking them. Sweep of the
  page-open path: `host_is_laptop` is sysfs-only (safe);
  `ddc-display.sh available` → `ddcutil detect` is unguarded but the
  user confirmed 1-2 s first call, then cached — residual risk, not
  fixed; `have record.sh`/`have ddc-display.sh` are plain `command -v`.
  Baseline: full suite green, 593 passed / 0 failed (591 before this
  change); `make lint` ok.
  Follow-up 2026-12-07 (live feedback): the page opens but there is a
  noticeable delay before it shows. Cause: `timeout 5 bluetoothctl
  list` waits the full 5 s backstop because bluetoothd never answers.
  Fix: bluetoothctl now gets its own native `--timeout 2` (verified on
  the live box: returns rc=1 after ~2 s instead of hanging), keeping
  `timeout 5` as the last-resort backstop; nmcli has no native timeout
  for `device`, so it keeps the outer guard. New red-then-green test: a
  stub that honours `--timeout N` and hangs without it, asserting the
  probe passes the flag (fails rc=124 before the fix). nmcli is expected
  to be fast on a live NetworkManager; if the delay persists, the next
  suspect is `ddc-display.sh available` (see residual risk above).
  Follow-up 2026-12-08 (live feedback): 2 s is still too slow; the user
  asks to detect the Bluetooth adapter another way, not via
  `bluetoothctl --timeout 2`. Research: the kernel registers hci devices
  under `/sys/class/bluetooth` as soon as an adapter is detected, with no
  bluetoothd involved (ArchWiki: bluetooth.service itself relies on
  `/sys/class/bluetooth` existing), so sysfs is authoritative for
  hardware presence and `bluetoothctl` adds nothing but the D-Bus wait.
  Decision: `bluetooth_hardware_present` is now sysfs-only
  (`compgen -G "$root/hci*"`), no fallback — instant, daemon-free.
  Dead end: briefly added a `phy80211` sysfs check for Wi-Fi (claim
  that modern kernels dropped the netdev `wireless` symlink); on review
  the claim proved wrong (`wireless` still present, removal patch
  unmerged) and it was scope creep — reverted, Wi-Fi keeps
  `wireless` fast path + nmcli fallback with the `timeout 5` backstop.
  Tests: pinned `WIFI_SYSFS`/`BLUETOOTH_SYSFS` to
  empty stub roots (deterministic on hosts with radios); new red test —
  blocking nmcli/bluetoothctl stubs that mark invocation, Bluetooth probe
  must answer under `timeout 3` with no marker (old code: rc=124, red);
  removed the obsolete `--timeout`-wiring test; mutation check done
  (old fallback restored → test red, restored → green). Baseline: full
  suite green, 594 passed / 0 failed; `make lint` ok.
