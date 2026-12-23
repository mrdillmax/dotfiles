# mouse-tune.sh preserves hand-written input.lua content

`mouse-tune.sh` `save_state` regenerates the whole `hosts/<host>/input.lua`
from `render_state` and installs it over the target after a diff + confirm.
Laptop `input.lua` carries hand-written gesture blocks and the `local
terminal` command (task 066), so running the tuner on a laptop wipes all of
it; the diff shows the loss but a confirm-first flow still discards content
the user may not register. Goal: after `mouse-tune.sh` runs, hand-written
content in the target `input.lua` either survives or the user explicitly
chose to drop it.

Mechanism (decided with the user 2026-12-12): the tuner's output lives in a
managed block between `-- BEGIN/END mouse-tune.sh managed block` markers;
everything outside is preserved verbatim. The first save on a file without
markers asks explicitly: keep the hand-written content and append the tuner
block (default) or replace the whole file. Gesture keys are written only when
the gesture menu was used in the session. The same rule covers every other
key: untouched input keys keep their live-session values, so a save rewrites
the effective value and never silently overrides a hand-written one.

- [x] One-time migration of hosts/desktop/input.lua and hosts/laptop/input.lua:
      tuner-managed settings (the input block: follow_mouse/sensitivity/
      touchpad) move inside the markers; hand-written content (header
      comments, local terminal, gesture config, hl.gesture blocks) stays
      outside; nothing defined twice
- [x] mouse-tune.sh: managed-block save — render the block with markers and
      replace between them on later saves; explicit keep/replace choice on
      unmanaged files; refuse malformed markers; GESTURES_DIRTY gates the
      gesture block; source guard so tests can source it; usage text updated
- [x] tests/mouse-sensitivity.sh: source-guard pattern (stubbed hyprctl, temp
      repo + HOME, overridden confirm/choose) covering keep/replace on an
      unmanaged file, merge keeping the hand-written part byte-identical,
      GESTURES_DIRTY gating, malformed markers refused, luac -p validity —
      including the mandated run against a copy of the real laptop input.lua;
      existing --show checks stay green; control-center tests untouched and
      green
- [x] Mutation check per tests/AGENTS.md (hand-written block survives a tuner
      run), make lint + ./tests/run.sh, code-review, commit, move to unverified

---
date: 2026-12-13
commit: `08ad27a`
files: `hosts/desktop/input.lua hosts/laptop/input.lua modules/mouse-sensitivity/home/.local/bin/mouse-tune.sh tests/mouse-sensitivity.sh`
check: 1. On the laptop after ./install.sh: run mouse-tune.sh, adjust sensitivity, Save -> choose keep. Hand-written gestures survive (4-finger up opens kitty, 3-finger horizontal switches workspaces, pinch zoom works).
    2. hosts/laptop/input.lua: hand-written gesture blocks sit above the BEGIN/END managed block; the block holds the new sensitivity; no gesture value resets.
    3. On the desktop: the same flow keeps the header comments and updates the managed block.
done: Live-verified by the user 2026-12-13: managed block keeps hand-written gestures and header comments after a tuner save.
notes: Source: task 066 (done/066) live check; recorded in its notes and in
  the 066 retro. Same regenerate-whole-file pattern as lib/monitors.sh
  `write_repo_monitors`; task 121 subtask 2 fixes the monitors.conf.sh side
  of that pattern — if 121 lands a preserve/merge mechanism first, reuse or
  align with it instead of inventing a second one. User flagged this task
  high priority on 2026-12-12 (todo picks the alphabetically first file, so
  start it by name or re-prioritise manually).
  2026-12-12 findings at pickup: (1) save_state regenerates the whole file (mouse-tune.sh:349-419); (2) repo precedent for preservation: control-center input_lua_set_follow_mouse (dotfiles-control-center:1823) edits one field in place, keeps the rest; (3) repo testability pattern: source guard 'Keep the script sourceable for behavior tests' (dotfiles-control-center:2344-2347), tests/control-center.sh sources and calls functions; tests/mouse-sensitivity.sh today only covers --show; (4) installer copies hosts/<host>/input.lua to ~/.config/hypr/input.lua (lib/install.sh:372), so the tuner's 'also install' target should receive merged content too; (5) render_state never writes hl.gesture action blocks, only hl.config({gestures}) + hl.device — the 4-finger/pinch/close/fullscreen/up gestures are text-safe; (6) value-overlap risk: the managed region always renders workspace_swipe_* keys from hardcoded defaults (mouse-tune.sh:654-658), which would override hand-tuned gesture values in effect even though the hand-written text survives — interview question; (7) task 121 (todo, not landed) owns the monitors.conf.sh side and says align with 123 — keep the mechanism local to mouse-tune.sh for now.
  2026-12-12 decisions (user interview): mechanism = managed region between '-- BEGIN/END mouse-tune.sh managed block' markers; everything outside preserved verbatim; first save on an unmanaged file asks explicitly: keep hand-written content and append the tuner block (default) or replace the whole file. Gesture keys workspace_swipe_* rendered only when the gesture menu was touched in the session (GESTURES_DIRTY flag), so hand-written gesture values stay in effect otherwise. Test approach: source guard (repo pattern: 'Keep the script sourceable for behavior tests', dotfiles-control-center:2344-2347) lets tests/mouse-sensitivity.sh source the tuner and call save_state with stubbed hyprctl, temp repo (--repo path via DOTFILES_DIR) and temp HOME; control-center script untouched, its tests must stay green.
  2026-12-12 user decisions (interview round 2): Q1=A WITH a one-time migration of hosts/*/input.lua — tuner-generated settings move inside the markers, hand-written content stays outside, nothing defined twice. Q2=A generalised to every key: a save must not silently override a hand-written value the user did not change in the tuner; test it on a copy of the real hosts/laptop/input.lua. Feasibility: all tuner-managed input keys initialise from the live session via hyprctl getoption (sensitivity/follow_mouse/accel_profile/force_no_accel/scroll_factor/touchpad:*), so an untouched-key snapshot rewrites the effective value = no override; only the gesture keys use hardcoded defaults (mouse-tune.sh:654-658), hence the GESTURES_DIRTY gate. Do NOT initialise gestures from the live session: getoption support for workspace_swipe_* keys is unverified (no repo usage). Migration split: laptop keeps local terminal, gesture config hl.config({gestures}) and all hl.gesture blocks OUTSIDE (gesture config overlaps tuner gesture keys; tuner writes them only when dirty); the input block (sensitivity+touchpad) goes INSIDE. Desktop: the input block (follow_mouse+sensitivity) goes INSIDE, header comments OUTSIDE. Facts: control center launches the tuner via run_terminal (kitty, fully interactive) — untouched; dotfiles-control-center runs set -uo pipefail (no -e) but mouse-tune.sh sets -euo pipefail, so a test that sources it must set +e after; no module README, docs/modules.md is generated — usage text inside the script is the only doc surface. Out-of-scope finding for a separate task: hl.device blocks render only from the current session's DEV_* arrays, so per-device overrides saved in an earlier session are dropped on an unrelated save (pre-existing render_state behaviour).
  2026-12-12 implemented: markers + merge in mouse-tune.sh save_state (replace between markers, keep/replace choice on unmanaged files, malformed markers refused), GESTURES_DIRTY gate in render_state/apply_gestures, source guard before main, usage text; hosts/{desktop,laptop}/input.lua migrated (input block inside markers, hand-written outside). tests/mouse-sensitivity.sh: 10 checks via source-guard pattern incl. copy of the real laptop input.lua; state block uses one export line (tests/services.sh pattern) for shellcheck SC2034. Mutation checks red->green: merge->full-replace (2 FAIL), gesture gate always-on (1 FAIL), keep->replace (2 FAIL); restored byte-identical, 10/10 green. make lint ok; make check all targets ok (doctor WARN = sandbox).
  2026-12-12 code-review results: standards — luac now guarded in the test via a lua_ok helper (command -v; tests/configs.sh pattern; tests/AGENTS.md optional-interpreter rule); three smell observations left as-is (minor cleanup duplication; awk helpers kept as an independent oracle; save_state length optional). spec — two gaps fixed: (1) the keep option text now carries '(default)' (choose() has no default mechanism; text marking is the minimal fix, no contract change); (2) malformed-marker validation hardened to exact full-line matches (grep -cxF/-nxF, awk $0 == marker) plus BEGIN-before-END ordering — indented markers and END-before-BEGIN are now refused instead of silently swallowing content or no-op'ing as 'already up to date'; tests added for END-before-BEGIN and indented BEGIN. Mutations red->green: substring counting reddens the indent case, dropped order check reddens the order case. make check all targets ok.
