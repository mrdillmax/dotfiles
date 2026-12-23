# Cheatsheet: resolve section-file vars in --file mode

`binds-cheatsheet.sh --file` narrows the parse to one file, and command
variables only resolve from the file being parsed. Since task 152 the
cheatsheet scans section files (binds.lua), whose command values arrive
from hyprland.lua's context table, so `--file binds.lua` renders
unresolved names (`exec: calc` instead of `exec: qalculate-gtk`) and
`--file binds.lua --broken` reports false positives (`calc not found`).
Default mode is unaffected: vars resolve from the main config.

- [x] Decide the resolution rule: in --file mode also parse VARS from
      the default main config (HYPRLAND_CONFIG or
      ~/.config/hypr/hyprland.lua), with the parsed file's own values
      winning (chosen; recorded in notes)
- [x] Implement the decision and extend tests/binds.sh to pin it (the
      current test only asserts the absence of <dynamic>)
- [x] Mutation check for the new test; make lint and ./tests/run.sh green

Notes: found by the task 152 code review (Standards axis); task 153 hits
       the same path with workspaces.lua. The VARS parsing itself is
       pre-existing (module files are self-contained); only the
       section-file-as---file-target path is new.

---
date: 2026-12-18
commit: `63469dd`
files: `modules/binds-cheatsheet/.local/bin/binds-cheatsheet.sh tests/binds.sh`
check: After ./install.sh: binds-cheatsheet.sh --file ~/.config/hypr/binds.lua renders resolved commands (SUPER + C shows 'exec: qalculate-gtk', not 'exec: calc'); --file ~/.config/hypr/binds.lua --broken does not report 'calc not found'; default mode unchanged.
notes: from task 152 review 2026-12-18.
  Decision: --file mode parses VARS from the default main config (HYPRLAND_CONFIG or $HOME/.config/hypr/hyprland.lua) first, then the --file target, so the target's own definitions win; skipped when the target is that very file or the main config is unreadable. Implemented as parse_vars() in binds-cheatsheet.sh; usage text updated. Tests added to tests/binds.sh: --file binds.lua --json resolves SUPER + C to exec: qalculate-gtk; --file binds.lua --broken does not report 'calc not found'; a target file defining its own 'local calc' beats the main config's value. Mutation checks: (1) removed the main-config parse_vars call -> 2 FAIL (exec: calc unresolved, calc not found); (2) swapped parse order so the main config overwrites -> 1 FAIL (own var value did not win); restored from backup copy, 43 passed 0 failed both times. make lint green. ./tests/run.sh pending.
  Full suite result: ./tests/run.sh green, 77 files, 1202 passed 0 failed.
  Standards review: clean; fixed its one substantive nit (default main-config path duplicated -> captured once as main_config). Spec review: no findings. Full suite re-run green after the nit fix: 77 files, 1202 passed 0 failed.
