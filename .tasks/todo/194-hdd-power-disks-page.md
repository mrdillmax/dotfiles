# HDD power: Disks page in rofi

**What to build:** the control center grows a Disks page: every rotational
disk with its model, device name and current power state, plus rows to spin
the disks down now and to refresh the state; results and errors arrive as
desktop notifications, never in a terminal. Spec: task 192.

**Blocked by:** 193 (HDD power: root helper, sudoers drop-in, udev rule).

**Status:** ready-for-agent

- [ ] The page lists rotational disks built from sysfs and symlink
      resolution only, so no probe wakes a spinned-down disk; the page hides
      when no rotational disk or no hdparm is present.
- [ ] "Standby now" and "Power state" rows call the helper via `sudo -n`
      with no terminal; the outcome, including non-zero exit codes and error
      text, shows as a desktop notification.
- [ ] The page renders through the existing control-center page seam and is
      covered by a test with stubbed sudo and notification tools.
- [ ] `make lint` and the matching tests pass; one mutation check recorded
      in notes.
