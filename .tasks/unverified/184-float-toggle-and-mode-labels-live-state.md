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

- [x] Verify the float live-state source against the 0.57 Lua API before
      choosing a sentinel: tool-docs hyprland.md documents HL.WindowRule
      `:is_enabled()`, the stamped getoption first-line format (bool-ish
      options answer `int:`), and 005 note (g) suggests `hyprctl eval` can
      read HYPR_FLOAT_RULE; decide between the rule state and an option
      sentinel (gaps/border) and record the decision in notes.
- [x] Apply the 180 pattern to hypr-float.sh: live check in the toggle,
      regression tests in tests/hypr-float.sh (desync + truly-on
      scenarios, stubs answering in the real format), mutation check,
      `make lint` + `./tests/run.sh hypr-float`.
- [x] Make gamemode.sh `status` reflect the live state (same sentinel as
      the toggle) or document the file-only semantics; decide in notes.
- [x] Make the control-center `gamemode_label` / `float_label` reflect
      the live state, or document the file-only semantics if a live
      query per menu render is too costly; decide the mechanism (helper
      query vs direct hyprctl) in notes.
- [ ] Live check after ./install.sh: `hyprctl reload`, then one press of
      the float toggle enables float mode; both mode rows show the right
      label right after the reload.

---
date: 2026-12-24
commit: `729645a`
files: `modules/hypr-float/.local/bin/hypr-float.sh modules/gamemode/.local/bin/gamemode.sh modules/control-center/.local/bin/dotfiles-control-center modules/hypr-float/.config/hypr/hypr-float.lua tests/hypr-float.sh tests/gamemode.sh tests/control-center.sh`
check: 1) ./install.sh, увімкнути float mode, потім 'hyprctl reload' — один натиск float-перемикача (Menu-рядок) ЗНОВУ вмикає режим: gaps/border 0, вікна плавають, без другого натиску. 2) Одразу після reload Control Center → Menu: обидва рядки режимів показують 'Enable ...' (режими справді вимкнені); після вмикання float-ряд стає 'Disable float mode'. 3) 'hypr-float.sh status' після reload (до перемикача, коли state-file лишився): 'disabled' + примітка 'stale', не 'enabled'.
notes: Picked up in autonomous mode. Reading hypr-float.sh toggle case, task 180 fix pattern, and control-center labels next.
  Sentinel decision (subtask 1): float live state = rule state via 'hyprctl repl' reading HYPR_FLOAT_RULE:is_enabled(), NOT an option sentinel. Reasons: (a) the named rule is the mode's dedicated runtime state that the script toggles; (b) an option sentinel (gaps/border=0) false-positives when the user config itself sets gaps 0 — config values survive reload, so the live check would claim the mode is on; (c) after 'hyprctl reload' the config re-registers the rule enabled=false (hypr-float.lua), which is exactly the desync truth; (d) nil handle degrades to false (graceful, 005 note g). Correction to 005 note (g): 'hyprctl eval' DISCARDS return values (tool-docs hyprland.md:318), so reading the rule needs 'repl', which prints the result via tostring() (hyprland.md:319); parse strips surrounding quotes like the existing CONVERT_LUA repl caller. Mechanism for control-center labels (subtask 4): helper query — new 'is-on' subcommand (exit 0 = state file present AND live check passes, same condition as the toggle) in both gamemode.sh and hypr-float.sh; labels call the helper, keeping sentinel parsing in one place (nightlight.sh 'get' precedent). Direct hyprctl in control-center would duplicate the int:/bool: and repl-quote parsing in a third place. Status commands (subtask 3 + goal 'no label or status claims'): both statuses report the live truth — enabled only when state file AND live check pass; state file present but live off prints disabled + a stale-state note. No external callers parse status output (grep clean).
  Implementation done (subtasks 1-4): hypr-float.sh gained live_float_on (hyprctl repl reads HYPR_FLOAT_RULE:is_enabled(), quotes stripped, nil handle -> false) gating the toggle and status, plus an is-on subcommand (exit 0 = state file + live rule); enable_float warn reworded to the 180 pattern ('originals are already captured'). gamemode.sh: status reflects live_gamemode_on (stale wording instead of a false 'enabled'), is-on added. control-center gamemode_label/float_label now call '<helper> is-on' (mechanism: helper query — one source of truth for the sentinel parsing, nightlight.sh get precedent; direct hyprctl would duplicate parsing in a third place). hypr-float.lua header resync wording updated (toggle now resyncs in one action). Tests: hypr-float stub tracks set_enabled in a rule file (reload simulation) + desync/truly-on/is-on scenarios; gamemode stale-status + is-on scenarios; control-center stubs answer is-on and assert the labels query the helper (is-on in the call log — pins the mechanism against a read-the-file regression). Baseline: make lint ok; ./tests/run.sh 84 files 1349 passed 0 failed; make check all targets passed.
  Mutation check (Check subagent, 4 mutations, all caught): M1 toggle without live_float_on -> RED on the desync/truly-on toggle checks (36p/2f) -> restored 38/0; M2 live_float_on inverted ([[ $raw != true ]]) -> RED 7 checks incl. both is-on pairs -> restored 38/0; M3 float_label reading the state file directly instead of the helper -> RED 'float mode row (off state)' (helper never queried, 132p/1f) -> restored 133/0; M4 gamemode is-on always true -> RED both 'exits 1' pairs (30p/2f) -> restored 32/0. All mutations bash -n clean; all four files verified byte-identical to pre-mutation baseline (sha256sum -c) with trailing newline intact.
  Code review (Standards + Spec subagents, parallel): Standards found (1) gamemode.sh usage() still lacked is-on — fixed (usage now lists is-on, matching hypr-float.sh); (2) subtasks unticked — already ticked before the report landed; (3) judgement: notes cite tool-docs line numbers — correction: the cited facts live in tool-docs hyprland.md under the 'hyprctl' command table (eval/repl rows) and the 'Window rules (hl.window_rule)' section (:is_enabled()), grep anchors not line numbers. Spec found (1) the no-session status test passed only because the hyprctl stub ignored a missing instance signature while the real hyprctl refuses — fixed: the stub now exits non-zero without HYPRLAND_INSTANCE_SIGNATURE and the test asserts the honest degradation (disabled + stale); (2) gamemode usage missing is-on (same as Standards 1); (3) hypr-float stale-status branch untested — fixed: added 'status reports disabled while the state file is stale'. Post-fix baseline: make lint ok; ./tests/run.sh 84 files 1350 passed 0 failed; make check all targets passed.
