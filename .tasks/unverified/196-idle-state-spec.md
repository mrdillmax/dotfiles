# Idle on/off: spec

Design doc from the grill-with-docs interview (2026-12-23); implementation
splits into tasks 197-199. Facts verified against the host
`/usr/lib/systemd/user/hypridle.service`, `man 5 systemd.unit` (262.2-1,
stamped in `docs/agents/tool-docs/systemd.md`; condition wording re-checked
against host 262.3-1), and repo recon of
`idle-tune.sh`, `dotfiles-control-center`, `lib/services.sh`, `lib/install.sh`.

## Problem Statement

After a reboot the control center can report idle as disabled ("Enable idle")
while hypridle is in fact running. The hypridle package unit is started by
systemd at every graphical login regardless of the saved enabled state, because
nothing at boot consults that state — only the autostart helper does. Flipping
the toggle twice makes it look like it "fixes" itself, because the toggle
rewrites the state and restarts the process.

## Solution

Make the saved enabled state the single source of truth that systemd itself
honours at boot. The repo ships its own hypridle user unit that shadows the
package one and is gated by a state-file marker: when the marker is present
(idle disabled) systemd skips the unit; when it is absent the daemon
runs. The Enable/Disable idle toggle moves to the Menu page beside the other
frequent toggles; the timer settings stay in Configuration -> Idle. Because the
unit's gate and the menu's label both read the same marker, the reported state
and the real state can no longer diverge. Disabling is transactional — write the
marker, stop and disable the unit, verify — and rolls back with a reported error
if any step fails.

## User Stories

1. As a user, I want the control center to report idle's real state after a
   reboot, so I never see "disabled" while hypridle is running.
2. As a user, I want disabling idle to actually keep it off at the next login,
   so my choice survives a reboot.
3. As a user, I want enabling idle to actually start it, so re-enabling takes
   effect immediately.
4. As a user, I want the Enable/Disable idle toggle on the Menu page beside the
   other frequent toggles, so I reach it where I reach the other quick switches.
5. As a user, I want the idle timer settings to stay in Configuration -> Idle,
   so adjusting timings is separate from the on/off switch.
6. As a user, I want a failed disable to tell me instead of silently claiming
   success, so I am never left believing idle is off while it runs.
7. As a user, I want the autostart menu to stop offering a redundant hypridle
   entry, so there is one path that controls whether idle runs.
8. As a user, I want a manual guard (`idle-tune.sh run`) to still apply the
   profile and ensure the unit is alive, so I can repair from a terminal.
9. As a maintainer, I want one source of truth for the enabled state, so the
   unit gate and the UI label can never disagree.
10. As a maintainer, I want the migration to be a documented one-time manual
    step, so no migration script carries latent risk.

## Implementation Decisions

- The repo ships a hypridle user unit; stow links it into
  `~/.config/systemd/user/`, which shadows `/usr/lib/systemd/user/` (first match
  wins). It mirrors the package unit (Type=simple, absolute
  ExecStart=/usr/bin/hypridle, Restart=on-failure,
  PartOf/After/WantedBy graphical-session.target,
  ConditionEnvironment=WAYLAND_DISPLAY) and adds `ConditionPathExists=!<marker>`
  so the unit is skipped when idle is disabled. A failed condition skips the
  unit without moving it into the "failed" state (man systemd.unit(5)); the
  skip is mostly silent — when queried, the condition failure may or may not
  show up in the unit's state.
- The enabled state lives in a marker file under the dotfiles state directory
  `${XDG_STATE_HOME:-~/.local/state}/dotfiles` — the directory idle-tune.sh and
  autostart.sh already use (absent = enabled, present = disabled). It is the
  only source of truth; the idle config keeps the timer values.
- `enable` removes the marker and ensures the unit is enabled and started.
  `disable` creates the marker, runs `disable --now`, and verifies the unit is
  inactive and the process is gone; on any failure it restores the marker and
  reports an error. The unit gate and the label both read the marker, so the
  divergence is structurally impossible and a failure is surfaced.
- The control center moves the idle on/off row from Features to Menu; the label
  reads the marker. Features keeps only unit/symlink-driven rows. The Idle timer
  page is unchanged.
- `autostart.sh` drops the hypridle entry from its defaults and from existing
  state files; `run` remains as a manual guard — keeping today's enabled gate,
  a no-op while the marker is present — that applies the profile and ensures
  the unit is alive, but it is no longer auto-started. The gated unit becomes
  the only path that starts idle at login, and no path starts a second copy
  next to it.
- Migration is a documented one-time manual step (re-point the `.wants` symlink
  from the package unit to the repo unit), not a script:
  `systemctl --user disable hypridle.service`, `daemon-reload`,
  `enable hypridle.service`, `start` if it was enabled.

## Testing Decisions

- Test external behaviour through the existing seams: `tests/idle.sh` (stubs
  systemctl/hypridle/pgrep) and `tests/control-center.sh` (stubs
  pick_icon/notify). No new seams.
- `tests/idle.sh`: disable creates the marker and disables the unit; enable
  removes the marker; a failed unit stop leaves the marker rolled back and
  reports an error; the rendered unit carries the `ConditionPathExists=!` gate.
- `tests/control-center.sh`: the Menu page lists the idle on/off row, Features
  does not, and the label follows the marker.
- Prior art: the existing enable/disable/run assertions in `tests/idle.sh` and
  the page-spec assertions in `tests/control-center.sh`.

## Out of Scope

- Changing the timer defaults or the battery/AC profile logic.
- The lock-screen resume guard, hyprlock, and the dim/restore panel behaviour.
- Packaging the unit for non-Hyprland sessions or other init systems.
- GLOSSARY.md entries for the new vocabulary (state-file marker, gated unit);
  the terms land with task 197 alongside the implementation.

## Further Notes

- Root cause: the package unit's `WantedBy=graphical-session.target` starts it at
  every login; nothing at boot consults the saved state.
- The marker gate makes the unit skip on a failed condition, so no "failed"
  state and no retry storm; `Restart=on-failure` reacts only to the exit of a
  started service process (non-zero exit, a signal other than
  SIGHUP/SIGINT/SIGTERM/SIGPIPE, operation or watchdog timeout — man
  systemd.service(5), stamped in `docs/agents/tool-docs/systemd.md`), so a
  skipped unit never retries.

---
date: 2026-12-24
commit: `ff19f2e`
files: `.tasks/doing/196-idle-state-spec.md`
check: Read .tasks/unverified/196-idle-state-spec.md: verification-pass edits only (condition wording per man, marker path named, run keeps its enabled gate, single-path clause, absolute ExecStart, Q5/Q11 dropped, glossary deferral). Documentation-only: nothing installs into $HOME; tickets 197-199 stay in todo/; ADR 0002 and GLOSSARY.md unchanged.
notes: 2026-12-24 autonomous verification pass started (spec written at the 2026-12-23 grill-with-docs interview; implementation split into tickets 197-199, still in todo/). Claims to verify: host /usr/lib/systemd/user/hypridle.service contents; ConditionPathExists/ConditionEnvironment/shadowing semantics against docs/agents/tool-docs/systemd.md; repo recon of idle-tune.sh, dotfiles-control-center, lib/services.sh, lib/install.sh, autostart.sh; tickets 197-199 alignment. Precedent: task 192 notes/REVIEW — explicit user instruction to work this spec overrides the 'spec moves with the last ticket' convention; verification closes with a commit and the unverified move, tickets stay in todo/.
  Verification results: all spec claims confirmed (Find subagent + main spot-checks). Host unit matches the mirror list, ExecStart is absolute /usr/bin/hypridle; shadowing first-match-wins at docs/agents/tool-docs/systemd.md:48-60; condition-skip at systemd.md:92-97 plus host man systemd.unit(5) 262.3-1 Conditions and Asserts ('may or may not show up in the state of the unit'); Restart= semantics at systemd.md:172-179. ADR 0002 consistent with the spec — no conflict. Precision edits: header notes the 262.3-1 re-check; condition wording aligned with man (dropped the status/journal visibility claim); marker path named ${XDG_STATE_HOME:-~/.local/state}/dotfiles (idle-tune.sh:23, autostart.sh:15); run keeps today's enabled gate (idle-tune.sh:447-450 no-ops while disabled — decided inline from 'remains' + story 8 'still' + current code); single-path/second-copy clause added (ticket 199:18, existing comment idle-tune.sh:459); ExecStart absolute; dropped dangling (Q5/Q11) citation (interview record not tracked); 'silently' removed from Solution/Further Notes; Out of Scope gains a glossary-deferral line (terms land with 197; precedent task 192→193; GLOSSARY already carries Idle profile/Idle stage from cdfbc3c; state-file marker/gated unit absent — domain-modeling gap). For implementers: spec Testing bullet 'rendered unit carries the ConditionPathExists=! gate' is not explicit in ticket 197; control-center 'Features does not' absence check must match after the pipe, never ^ anchor (tests/AGENTS.md Gotchas, task 181).
  REVIEW (2026-12-24): code-review both axes. Standards: 0 hard violations (citations resolve in a fresh clone; meta compliant; doing/ vs todo/ deviation covered by the 192 precedent). Spec: all edits verified against sources; two findings acted on — (1) on-failure parenthetical sharpened to match man systemd.service(5) (signal excluding SIGHUP/SIGINT/SIGTERM/SIGPIPE; operation + watchdog timeouts); (2) tickets 197 and ADR 0002 still say 'skips the unit silently' — known residual divergence, tickets out of scope for this task, the spec is the precise record.
