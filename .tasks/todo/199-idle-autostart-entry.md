# Idle: drop the redundant autostart entry

**What to build:** the autostart helper no longer offers hypridle as a start
entry — the gated unit is the single path that starts idle at login — while
`idle-tune.sh run` stays available as a manual guard that applies the profile
and ensures the unit is alive. This removes the duplicate startup path that
let autostart and the unit both try to run the daemon. Spec: task 196.

**Blocked by:** 197 (Idle: gated unit and transactional enable/disable) — the
unit must already be the gated startup path before the autostart entry goes.

**Status:** ready-for-agent

- [ ] The hypridle entry is removed from the autostart defaults and from any
      existing autostart state file, so the autostart menu no longer lists it.
- [ ] `idle-tune.sh run` still applies the profile and ensures the unit is
      enabled/started, usable as a manual guard, but is no longer auto-started.
- [ ] No path starts a second hypridle copy next to the unit.
- [ ] Covered by the autostart and idle tests; `make lint` and the matching
      tests pass; one mutation check recorded in notes.
