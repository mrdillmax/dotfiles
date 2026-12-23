# Idle: the on/off toggle moves to Menu

**What to build:** the control center grows an Enable/Disable idle row on the
Menu page beside the other frequent toggles, and the Features page no longer
lists it; the row's label reads the same state marker the unit gate uses, so it
can never disagree with what actually runs. The idle timer settings stay in
Configuration -> Idle, unchanged. Spec: task 196.

**Blocked by:** 197 (Idle: gated unit and transactional enable/disable) — the
marker it reads is introduced there.

**Status:** ready-for-agent

- [ ] The Menu page lists an Enable/Disable idle row whose label is derived
      from the state marker (absent = "Disable idle", present = "Enable idle").
- [ ] The Features page no longer lists idle; it keeps only unit/symlink-driven
      rows.
- [ ] Toggling the row flips the marker through `idle-tune.sh` (transactional,
      as in 197) and the loop keeps running so the label refreshes in place.
- [ ] The Configuration -> Idle timer page is unchanged.
- [ ] Covered by a test with stubbed pick_icon/notify asserting the Menu lists
      the row, Features does not, and the label follows the marker.
- [ ] `make lint` and the matching tests pass; one mutation check recorded
      in notes.
