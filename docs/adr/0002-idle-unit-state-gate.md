# Idle on/off is gated by a state-file marker on a repo-shipped unit, not the package unit

The hypridle package unit starts at every graphical login regardless of the
saved enabled state, so the control-center label (read from the state file) and
the running daemon diverge after a reboot. The repo ships its own
`hypridle.service` that shadows the package one and is gated by
`ConditionPathExists=!<marker>`, so systemd skips the unit when idle is disabled
and the menu label reads the same marker — the two cannot disagree.

## Considered Options

- Keep the package unit and have the autostart helper stop it at login:
  rejected — races the unit's own start, and the label still reads a different
  source than the thing that runs.
- A wrapper script that checks the state file before `ExecStart`: rejected — an
  extra process, and the unit still starts before the check can skip it cleanly.
- Repo-shipped unit plus `ConditionPathExists=!<marker>`: chosen — systemd skips
  the unit silently on a failed condition, no extra process, one source of truth.
