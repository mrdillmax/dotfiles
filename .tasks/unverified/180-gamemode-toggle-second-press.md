# Fix gamemode toggle needing a second keypress to enable

User report (2026-12-19): one press of the gamemode keybind does not
enable gamemode; a second press is required. The user suspects the
toggle state is desynced from the real Hyprland state after a reload
or restart ("first press turns off what is already off").

Goal: a single press of SUPER+SHIFT+G (and the control-center
"Enable game mode" row, dotfiles-control-center:1112) reflects the
real Hyprland state and enables gamemode on the first press when it
is off.

Facts to verify, not to trust:

- Bind: modules/hypr/.config/hypr/binds.lua:33 ->
  `hl.dsp.exec_cmd("gamemode.sh toggle")`.
- `toggle` branches only on the state file's existence
  (modules/gamemode/.local/bin/gamemode.sh:282-288), never on the
  actual option values.
- Enable applies options through `hyprctl eval hl.config(...)`
  (gamemode.sh:153) — runtime-only, not persisted. A `hyprctl reload`
  or a new session resets the options to config values while
  ~/.local/state/dotfiles/gamemode.conf survives, so the first
  toggle takes the disable path (restores values that are already
  default — no visible change) and only the second press enables.
- Same class of edge already documented for hypr-float in
  personal/done/005-hyprland-windows-like-float-mode.md notes (f).

- [ ] Reproduce the mechanism before editing (triage rule): with a
      stubbed hyprctl in the tests/gamemode.sh pattern — state file
      present, options at defaults -> first toggle disables with no
      visible effect, second enables. If the real cause differs,
      record it in notes and fix that instead.
- [ ] Decide the fix and record it in notes: e.g. reconcile toggle
      against the live option state (read animations:enabled) instead
      of trusting state-file presence, or resync/clear the state on
      session start. Keep the capture-once semantics (off always
      restores the real pre-gamemode values).
- [ ] Smallest fix in modules/gamemode/.local/bin/gamemode.sh; the
      control-center row and the keybind inherit it.
- [ ] Regression test in tests/gamemode.sh: from the desynced state
      (file present, options at defaults) one `toggle` enables
      gamemode; mutation-check the new assertions.
- [ ] make lint + ./tests/run.sh gamemode; live check afterwards:
      after `hyprctl reload`, one press of SUPER+SHIFT+G enables
      gamemode (animations off).

---
date: 2026-12-20
commit: `fbd7d7d`
files: `modules/gamemode/.local/bin/gamemode.sh tests/gamemode.sh`
check: After ./install.sh: press SUPER+SHIFT+G once - gamemode enables on the first press (animations off), press again - disables. Then run 'hyprctl reload' and press SUPER+SHIFT+G once more: it must enable again on the first press (no no-op, no second press). Same for the control-center Features/Menu game-mode row. Out of scope, tracked in personal/todo/184: float-mode toggle two-press + gamemode.sh status and the mode-row labels stay state-file-based after a reload.
notes: Plan 2026-12-20 (triage, source-verified before editing): toggle (gamemode.sh:282-288) branches only on state-file existence; enable applies options via runtime-only hyprctl eval (:153), so hyprctl reload / new session resets options to config values while gamemode.conf survives -> first toggle takes the disable path (restores values already in effect, no visible change), second enables. Same class as hypr-float 005 note (f) (documented there as accepted 're-toggle resyncs', toggle left file-only). Chosen fix: live sentinel — new live_gamemode_on() reads animations:enabled through read_option and is true only at int:0/bool:false (0.57 first line is int per tests/gamemode.sh stub + tool-docs 'type-specific first line'; bool arm kept because read_option's type prefix follows the first line and raw_to_lua already tolerates bool); toggle disables only when the state file exists AND the sentinel says on, else enables. animations:enabled has no other runtime writer in the repo (grep 2026-12-20: modules/, lib/, tests/). Capture-once kept: enable_gamemode still preserves an existing state file (stale capture is the true pre-gamemode capture; task says keep capture-once, no resync). enable_gamemode warning reworded: 'already enabled' is false on the desync path (the very desync this task fixes); new wording true in both cases; tests/gamemode.sh second-on grep updated (no other consumer parses the message: control-center run_and_notify only shows rc/last line on failure). Control-center row/keybind inherit via gamemode.sh toggle. Out of scope, recorded for a todo task: gamemode_label (dotfiles-control-center:820) and float_label key on the state file, so a row can misread until the first click after reload (click action correct post-fix); hypr-float.sh toggle has the same file-only two-press branch (005 note (f)). Test plan: stub gains HYPRCTL_ANIM (0 -> animations int:0 = live gamemode state); new tests: (1) desync (state file present incl. 0.7 opacity marker, options at defaults) one toggle enables, state preserved at 0.7 (capture-once), eval log has animations=false — red before fix; (2) truly-on (state file + HYPRCTL_ANIM=0) toggle disables and removes state — guard that the live check does not break the off path.
  Red-first reproduced 2026-12-20 (tests/gamemode.sh, stubbed hyprctl, script unmodified): desync scenario (state file with 0.7 opacity marker present, options at defaults) -> 'toggle' printed 'ok gamemode disabled (2 options restored)' and removed the state file — the first press restores values already in effect (no visible change) and the second is required. The guard test (state file + HYPRCTL_ANIM=0 -> disable) passed pre-fix as expected. Now applying the fix: live_gamemode_on() sentinel + toggle condition + warning reword + second-on grep update.
  Fix applied 2026-12-20: live_gamemode_on() added (sentinel animations:enabled, accepts int:0 and bool:false since read_option passes the first line's type prefix through); toggle now disables only when the state file exists AND live_gamemode_on; enable_gamemode warning reworded to 'gamemode originals are already captured; they are preserved' (true on both the re-enable and the desync path); header comment gained the reload/restart rule line; capture-once untouched. tests/gamemode.sh: stub gained HYPRCTL_ANIM=0 (animations int:0 = live gamemode state); new tests: desync (state file with 0.7 opacity marker, options at defaults) -> one toggle enables, state preserved at 0.7, eval log has animations=false; truly-on (state file + HYPRCTL_ANIM=0) -> one toggle disables, state removed; second-on grep updated to 'already captured'. Green 2026-12-20: bash tests/gamemode.sh 27 passed 0 failed (was 26/1 with the desync FAIL pre-fix); make lint ok; ./tests/run.sh gamemode 27 passed 0 failed. Mutation check delegated to a Check subagent; results to be appended here.
  Mutation check 2026-12-20 (Check subagent, tests/gamemode.sh, target gamemode.sh): M1 toggle condition reverted to file-only -> RED 'FAIL desync toggle: out=ok gamemode disabled (2 options restored)...' (26/1); M2 live_gamemode_on body -> false -> RED 'FAIL truly-on toggle: out=warning: gamemode originals are already captured... ok gamemode enabled (6 options changed)...' plus cascade 'FAIL --dry-run leaked changes' (25/2, the stale state file survived the mutated toggle into the next test); both mutants bash -n clean; restored byte-identical from backup (cmp clean, trailing newline), final suite 27/0. Both new assertions catch their mutation.
  Code review 2026-12-20 (Standards + Spec subagents, diff vs HEAD 7a28567): Standards — no hard violations; judgment calls: (1) header comment duplicated live_gamemode_on's desync rationale -> header trimmed to a two-line pointer, applied; (2) stub int:0/set:false hybrid mirrors the existing stub and the two-line format documented in tests/AGENTS.md -> kept. Spec — verdict: spec satisfied, no scope creep; partials are the recorded out-of-scope items (show_status and the control-center gamemode_label/float_label stay file-only; hypr-float.sh toggle has the same two-press class, 005 note (f)); questionable-but-accepted: live_gamemode_on read failure falls through to the enable path where capture_originals dies with a visible 'cannot read Hyprland option' (no silent wrong state), the bool:false arm is defensive (0.57 reports int per repo log 141), single-option sentinel is the spec's own example. Out-of-scope findings recorded as personal/todo/184. Post-trim: bash tests/gamemode.sh 27/0, make lint ok.
