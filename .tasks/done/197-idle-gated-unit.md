# Idle: gated unit and transactional enable/disable

**What to build:** the repo ships its own hypridle user unit that shadows the
package one and is gated by a state-file marker, so systemd itself skips idle
when it is disabled; `idle-tune.sh enable/disable` drive the marker
transactionally (write marker, stop and disable the unit, verify, and on any
failure roll the marker back and report an error). After this, disabling idle
keeps it off across a reboot and enabling brings it back. Spec: task 196.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [x] The repo ships a hypridle user unit that lands in
      `~/.config/systemd/user/`, shadowing `/usr/lib/systemd/user/`; it mirrors
      the package unit (ExecStart, Restart=on-failure, PartOf/After/WantedBy
      graphical-session.target, ConditionEnvironment=WAYLAND_DISPLAY) and adds
      `ConditionPathExists=!<marker>` so a failed condition skips the unit
      silently rather than marking it failed. Shipped as a `.in` template
      rendered with `@STATE_DIR@` (a static unit cannot carry the marker path;
      see notes).
- [x] The enabled state lives only in the marker under the dotfiles state
      directory (absent = enabled, present = disabled); the idle config keeps
      the timer values and no longer carries the enabled flag.
- [x] `enable` removes the marker and ensures the unit is enabled and started;
      `disable` creates the marker, runs `disable --now`, and verifies the unit
      is inactive and the process is gone.
- [x] A failed disable restores the marker and reports an error — never a
      silent "disabled" while the daemon runs.
- [x] The one-time manual migration (re-point the `.wants` symlink from the
      package unit to the repo unit) is documented, not scripted.
- [x] `make lint` and the matching tests pass; one mutation check recorded
      in notes.

---
date: 2026-12-24
commit: `1b12d88`
files: `GLOSSARY.md lib/install.sh modules/idle/.config/systemd/user/hypridle.service.in modules/idle/.local/bin/idle-tune.sh tests/idle.sh tests/style.sh`
check: 1. After ./install.sh, ~/.config/systemd/user/hypridle.service exists and 'systemctl --user cat hypridle.service' shows the repo unit: ConditionPathExists=! pointing at the real marker path (${XDG_STATE_HOME:-~/.local/state}/dotfiles/idle-disabled), mirroring the package unit otherwise. 2. One-time migration from the unit header comment: disable hypridle.service, daemon-reload, enable hypridle.service, start if idle was enabled before. 3. 'idle-tune.sh disable' creates the marker, stops the unit (is-active inactive), status shows enabled: 0; after a reboot/login hypridle stays off. 4. 'idle-tune.sh enable' removes the marker and starts the unit; status shows enabled: 1; it is running again after the next login. 5. idle.conf no longer carries an ENABLED line after any idle-tune set/configure.
done: hypridle ships as a rendered unit template gated by a marker file; idle-tune.sh enable/disable toggle it transactionally with rollback.
notes: Design decisions (autonomous, from spec 196 evidence): (1) unit ships as rendered template modules/idle/.config/systemd/user/hypridle.service.in — a static unit cannot express the marker path (ConditionPathExists is a pure path check, no XDG_STATE_HOME specifier; %h would diverge whenever XDG_STATE_HOME is set, resurrecting the reboot bug); spec wording is 'rendered unit carries the ConditionPathExists=! gate' (196 notes for implementers). New placeholder @STATE_DIR@ in render_template (lib/install.sh) resolving ${XDG_STATE_HOME:-$REAL_HOME/.local/state}/dotfiles — same expression as install.sh:141 STATE_DIR and idle-tune.sh:23. (2) man 5 systemd.unit (host 262.x) verified: '!' prefix negates ConditionPathExists — unit starts only when the path does not exist. (3) audit.sh find matches only *.service/*.timer, so the .service.in template escapes systemd-analyze verify; gate line covered by tests/idle.sh instead — noted gap. (4) control center idle_label/idle_toggle notify keep reading idle.conf ENABLED until task 198 (spec ordering): interim false 'Idle enabled' notify after disable is a known gap; 197 does not touch or test control-center. (5) legacy ENABLED= line in existing idle.conf state files: silently accepted-and-dropped on read (write_state always wrote it, so an unknown-key warning would fire on every load for every existing user); an ENABLED=0 user becomes enabled after upgrade — the documented manual migration covers the transition.
  Implemented: modules/idle/.config/systemd/user/hypridle.service.in (rendered template; migration steps in its header comment — documented, not scripted); lib/install.sh render_template gained @STATE_DIR@; idle-tune.sh: MARKER_FILE=$STATE_DIR/idle-disabled, is_disabled helper, ENABLED dropped from state read/write (legacy line silently dropped), set_enabled rewritten transactionally (disable: marker first, disable_unit verifies is-active + pgrep gone, rollback + die on failure; enable: marker removed then enable --now, warn on failure), run/toggle/status key off the marker. GLOSSARY: state-file marker + gated unit terms (spec 196 deferred them to 197). tests/idle.sh: marker lifecycle, two rollback tests (disable --now fails; unit still active), run no-op, toggle, status, unit template mirror check, rendered-unit @STATE_DIR@ resolution via real render_template; style.sh CONFIGS gained the unit template. make check: lint/test/audit/doctor all ok (487 passed in the 14 relevant files, full suite green).
  Mutation check (Check subagent): deleted the rollback line '((existed)) || rm -f -- "$MARKER_FILE"' from set_enabled — bash -n valid, diff exactly one line removed; tests/idle.sh RED with 'FAIL failed disable leaked state: rc=1 marker=present ...' and 'FAIL still-active disable leaked state: rc=1 marker=present ...' (32 passed, 2 failed); restored byte-identical from backup, green again (34 passed, 0 failed).
