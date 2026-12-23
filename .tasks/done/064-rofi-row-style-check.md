# Style check: rofi picker rows keep the Nerd Font span wrapper

Rofi picker rows must wrap key icons in
`<span font='JetBrainsMono Nerd Font 13'>...</span>` and the rofi call
must pass `-markup-rows`. The pattern is mechanical and has drifted
before — rofi-edit rows once carried an empty span, fixed in 8c1865e —
so it gets a deterministic check instead of a reviewer rule.

- [ ] Add a check to `tests/style.sh`: every `rofi_icon_for_key` result
      that goes into a picker row is inside the span wrapper, and rofi
      invocations fed markup rows pass `-markup-rows` (static grep over
      the sources — the sandbox has no rofi to run)
- [ ] Mutation check: drop the span wrapper from a row in
      `modules/binds-cheatsheet/home/.local/bin/binds-cheatsheet.sh`,
      confirm the new test fails, restore
- [ ] make lint + ./tests/run.sh; code-review; commit; move to unverified

---
date: 2026-12-12
commit: `b0f4e7d`
files: `tests/style.sh`
check: no live config changed; verify on the host: ./tests/run.sh is green and bash tests/style.sh reports the two new rofi row checks (span wrapper, -markup-rows) as passing
done: tests/style.sh statically checks that rofi picker rows keep the Nerd Font span wrapper and that direct rofi calls fed markup rows pass -markup-rows; mutation-checked; verified live by the user.
notes: Retro finding 2026-12-06. The rule already holds in all three
       pickers (print_rofi / print_rofi_edit / print_rofi_delete in
       binds-cheatsheet.sh); tests/style.sh is the existing home for
       repository style checks (generated docs, key order, kebab-case).
       Keep the check static (grep/awk), matching tests/style.sh's
       existing approach.
  Correction 2026-12-12 (user-directed): the body originally claimed the new --rofi-delete picker shipped without the span wrapper; git contradicts it: print_rofi_delete entered the tree already wrapped, with -markup-rows, in 0fd45dd (2026-12-06), and the only icon defect in history is rofi-edit's empty span, fixed in 8c1865e (2026-11-27). Body corrected. Note: the implementation/review notes appended before the unverified move were dropped by task-move.sh (a blank line ended the notes value); the technical record is in b0f4e7d's commit message.
