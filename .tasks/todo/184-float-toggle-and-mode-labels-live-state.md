# Float-mode toggle and mode labels follow the live Hyprland state

Task 180 fixed the gamemode two-press toggle: after `hyprctl reload` or a
restart the options reset to their config values while the state file
survives, so a file-only toggle took the disable path first (no visible
change) and needed a second press. The same class remains elsewhere
(found during 180, 2026-12-20):

- `hypr-float.sh` toggle (modules/hypr-float/.local/bin/hypr-float.sh,
  `toggle)` case) has the same file-only branch: after a reload the
  hypr-float-all rule resets to disabled while hypr-float.conf survives,
  so the first press disables with no visible change. Documented as
  accepted in 005 note (f) ("re-toggle resyncs"), but the user report
  pattern that produced 180 matches it.
- `show_status` in gamemode.sh and `gamemode_label` / `float_label` in
  dotfiles-control-center key on state-file presence only, so after a
  reload they claim the mode is on while the live options are not.

Goal: after a reload or restart, the float-mode toggle and the control
center mode rows reflect the real Hyprland state on the first interaction
— one press enables when the mode is actually off, and no label or status
claims a mode the live options do not carry.

- [ ] Verify the float live-state source against the 0.57 Lua API before
      choosing a sentinel: tool-docs hyprland.md documents HL.WindowRule
      `:is_enabled()`, the stamped getoption first-line format (bool-ish
      options answer `int:`), and 005 note (g) suggests `hyprctl eval` can
      read HYPR_FLOAT_RULE; decide between the rule state and an option
      sentinel (gaps/border) and record the decision in notes.
- [ ] Apply the 180 pattern to hypr-float.sh: live check in the toggle,
      regression tests in tests/hypr-float.sh (desync + truly-on
      scenarios, stubs answering in the real format), mutation check,
      `make lint` + `./tests/run.sh hypr-float`.
- [ ] Make gamemode.sh `status` reflect the live state (same sentinel as
      the toggle) or document the file-only semantics; decide in notes.
- [ ] Make the control-center `gamemode_label` / `float_label` reflect
      the live state, or document the file-only semantics if a live
      query per menu render is too costly; decide the mechanism (helper
      query vs direct hyprctl) in notes.
- [ ] Live check after ./install.sh: `hyprctl reload`, then one press of
      the float toggle enables float mode; both mode rows show the right
      label right after the reload.

---
date: 2026-12-20
