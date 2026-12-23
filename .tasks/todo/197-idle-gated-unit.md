# Idle: gated unit and transactional enable/disable

**What to build:** the repo ships its own hypridle user unit that shadows the
package one and is gated by a state-file marker, so systemd itself skips idle
when it is disabled; `idle-tune.sh enable/disable` drive the marker
transactionally (write marker, stop and disable the unit, verify, and on any
failure roll the marker back and report an error). After this, disabling idle
keeps it off across a reboot and enabling brings it back. Spec: task 196.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] The repo ships a hypridle user unit that stow links into
      `~/.config/systemd/user/`, shadowing `/usr/lib/systemd/user/`; it mirrors
      the package unit (ExecStart, Restart=on-failure, PartOf/After/WantedBy
      graphical-session.target, ConditionEnvironment=WAYLAND_DISPLAY) and adds
      `ConditionPathExists=!<marker>` so a failed condition skips the unit
      silently rather than marking it failed.
- [ ] The enabled state lives only in the marker under the dotfiles state
      directory (absent = enabled, present = disabled); the idle config keeps
      the timer values and no longer carries the enabled flag.
- [ ] `enable` removes the marker and ensures the unit is enabled and started;
      `disable` creates the marker, runs `disable --now`, and verifies the unit
      is inactive and the process is gone.
- [ ] A failed disable restores the marker and reports an error — never a
      silent "disabled" while the daemon runs.
- [ ] The one-time manual migration (re-point the `.wants` symlink from the
      package unit to the repo unit) is documented, not scripted.
- [ ] `make lint` and the matching tests pass; one mutation check recorded
      in notes.
