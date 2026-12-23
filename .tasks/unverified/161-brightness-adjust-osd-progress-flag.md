# Fix: brightness-adjust.sh --osd passes nonexistent --progress to swayosd-client

The OSD branch of `modules/hypr/.local/bin/brightness-adjust.sh`
(line 45-48) calls `swayosd-client --custom-message "Brightness ${next}%"
--custom-icon display-brightness-symbolic --progress "$next"`. `--progress`
is not a swayosd-client flag (0.3.2): clap rejects the call with exit 2
("unexpected argument '--progress' found", verified 2026-12-17 against the
installed swayosd 0.3.2-2), and the `>/dev/null 2>&1 || true` swallows the
failure, so the brightness OSD never shows. The correct flag is
`--custom-progress <0.0-1.0>` (float fraction, not percent).

- [ ] Fix the call: `--custom-progress` with the percent converted to a
      0.0-1.0 fraction (e.g. `awk` or bash arithmetic on `$next`); keep
      `--custom-message`/`--custom-icon` as they are valid.
- [ ] Extend `tests/brightness.sh` (it currently has no swayosd/OSD
      coverage at all — grep 2026-12-17): stub `swayosd-client`, assert
      the OSD invocation uses `--custom-progress` with a fractional value
      and that a non-OSD run does not call it.
- [ ] `make lint` + `./tests/run.sh brightness`; mutation check per
      tests/AGENTS.md.

---
date: 2026-12-18
commit: `98f9bbc`
files: `modules/hypr/.local/bin/brightness-adjust.sh tests/brightness.sh`
check: Після ./install.sh натиснути клавіші яскравості (XF86MonBrightnessUp/Down) або колесо Waybar: має з'явитись OSD swayosd із повідомленням 'Brightness N%' і смугою прогресу (до фікса OSD не показувався взагалі).
notes: Found during task 146 (tool docs) while verifying swayosd flags;
  recorded per the workflow rule (fix discovered but not asked for).
  swayosd-client flag list from `swayosd-client --help` 0.3.2-2: no
  `--progress`; `--custom-progress` takes 0.0-1.0 (f64). Client exit codes:
  2 = clap parse error, 1 = no server/session bus.
  Fixed 2026-12-18: OSD branch now converts $next to a 0.0-1.0 fraction via awk (printf %.2f, mouse-tune.sh style) and passes --custom-progress; --custom-message/--custom-icon kept. Flag/format confirmed against docs/agents/tool-docs/swayosd.md (0.3.2-2: --custom-progress f64 0.0-1.0). tests/brightness.sh: added swayosd-client stub logging args; asserts --osd run sends '--custom-progress 0.40' (up 35->40) and a plain run never calls swayosd-client; run() now forwards extra args. Baseline: make lint ok; ./tests/run.sh brightness 2 files, 20 passed, 0 failed. Mutation check: reverted flag to --progress (backup in /tmp/opencode/brightness-adjust.sh.bak, restored from it, diff+trailing-newline re-verified) -> ./tests/brightness.sh FAIL 'OSD call without a fraction' (1 failed); restored -> 7 passed, 0 failed.
  Committed 98f9bbc. Code-review (Standards + Spec subagents): both clean, no findings. docs/agents/tool-docs/swayosd.md updated locally (git-ignored, not committed): bug entry marked fixed, binds description and line refs corrected.
