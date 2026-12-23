# task-move.sh: never drop task-file meta content

scripts/task-move.sh rewrites a task file's meta block through an awk
merge: a blank line inside a meta value ends its continuation parse and
every line after it is silently discarded. Appended notes to task 064
were lost this way during the unverified move (2026-12-12); the content
survives only in the run log and the commit message.

Priority: high (user-directed 2026-12-12).

Plan (design confirmed by the user 2026-12-12: option A, preserve
verbatim; see the decision in notes):

- [x] Red test first (tdd) in tests/task-move.sh: a fixture mirroring
      115's structure (a notes value with blank-line paragraph breaks
      and a long indented block) plus the minimal reproduction from
      notes; a move with --notes append must re-emit every value line
      verbatim. Run red before the fix
- [x] Fix the merge parser in scripts/task-move.sh: a blank line
      belongs to the value of the key line above it and is re-emitted
      as-is; make the meta-block-end rule (trailing "---" to EOF)
      explicit in the header comment
- [x] Reader consistency: add a tests/check-task-files.sh case proving
      blank lines inside a meta value pass validation; align the
      comments in check-task-files.sh with the rule
- [x] Docs: state the rule in docs/agents/task-files.md meta rules
      (blank lines inside a value are kept as-is; the block runs to EOF)
- [x] Verify personal/todo/115-qt5-matugen-palette.md on a copy with
      the fixed script (--root sandbox); 115 itself stays untouched,
      no rewrap under option A
- [x] make lint + ./tests/run.sh task-move check-task-files; mutation
      check; code-review; commit; move to unverified

---
date: 2026-12-12
commit: `c47417f`
files: `scripts/task-move.sh, scripts/check-task-files.sh, tests/task-move.sh, tests/check-task-files.sh`
check: bash tests/task-move.sh and bash tests/check-task-files.sh green; a move of a task file whose notes contain blank lines keeps every value line (115 verified on a copy)
done: task-move.sh re-emits blank lines inside meta values as-is, so hand-written paragraph breaks in notes survive every move; tests cover the 115-shaped loss and the validator/mover agreement.
notes: This file's own notes value carries no blank line: a blank line
       inside any meta value is exactly what task-move.sh drops
       (verified 2026-12-12 while writing this task).
       Mechanism (verified in scripts/task-move.sh's awk merge): a line
       matching ^(keys): starts a value; continuation lines must match
       ^[[:space:]]; a blank line matches neither, so it resets the
       current key and every following indented line is dropped without
       error. Affects every meta key, not only notes, and every
       invocation, including in-place updates of a file already in the
       target folder. docs/agents/task-files.md documents indented
       continuations but says nothing about blank lines inside a value;
       the script should accept them losslessly or reject them loudly.
       Minimal reproduction (task-move.sh takes --root, and it refuses
       without all five status dirs, so the scaffold creates them):
       mkdir -p /tmp/repro/personal/{todo,doing,unverified,blocked,done}
       printf '# repro\n\nBody.\n\n---\ndate: 2026-12-12\nnotes: first\n  para\n\n  second paragraph\n' > /tmp/repro/personal/doing/999-repro.md
       scripts/task-move.sh unverified --root /tmp/repro --title repro --commit x --files y --check z --notes n
       grep -c 'second paragraph' /tmp/repro/personal/unverified/999-repro.md
       Verified today: grep count 0 (content lost) and the --notes
       append lands right after the truncated value ("  para" then
       "  n"). The red test demands the content back or a non-zero exit
       with the file unchanged.
       Loss survey (2026-12-12, run logs cross-checked against the
       current task files; task files are git-ignored, so logs are the
       only history): 064 confirmed lost (its implementation and review
       notes were appended before the unverified move and dropped; the
       text survives in personal/logs/064-rofi-row-style-check.log and
       the b0f4e7d commit message; a correction note is already in
       064). No other loss found: the 061 log hits were legitimate
       in-session rewrites (the corrected lines are in the file), and
       remaining hits are git-diff header lines. 115 is the only file
       at risk (see subtask).
  Reproduced 2026-12-12 in sandbox via the repro below: silent loss confirmed (grep count 0, exit 0, appended note lands after the truncated value). 115 blank lines 40/42 verified truly empty (cat -A shows bare $), so a move would drop lines 41-65 (~25 lines). Mechanism confirmed: inside a detected meta block every non-blank line is a known key or an indented continuation, so a blank line inside a value is the only loss path (the parser resets the current key there). Interview question: keep-verbatim vs refuse-loud; agent recommendation: refuse with an exact check (a blank line followed by a continuation line before the next key line), keeping the meta format canonical and consistent with the script's existing refuse-without-changes contract. docs/agents/task-files.md needs one rule line either way.
  Design decision (user, 2026-12-12): option A, preserve verbatim, because agents edit task files by hand and blank lines do appear. Rule: a blank line inside the meta block belongs to the value of the key line above it and is re-emitted as-is; the meta block runs from its --- to EOF. Reader audit: only the task-move.sh merge parser drops content; check-task-files.sh meta_violation already skips blank lines, so it accepts such files (add a regression test proving it); run-tasks.sh and audit.sh never parse meta themselves (all moves go through task-move.sh); sync.sh, cursor.sh, secrets.sh only touch personal/ paths. Fixture decision: the regression test mirrors 115's structure (blank-line paragraph breaks plus a long indented block) instead of embedding 115's text verbatim, because personal/ is git-ignored and tests must run on a fresh clone. Edge considered: a blank line before the first key line belongs to no value and is not re-emitted (no real file has one; self-healing, no content loss). 115 needs no rewrap under A; verify with the fixed script on a copy.
  Implementation done 2026-12-12: merge parser fix in scripts/task-move.sh (a blank line attaches to the value of the key line above and is re-emitted as-is); tests added in tests/task-move.sh (minimal repro, 115 mirror, non-notes key) and tests/check-task-files.sh (blank line inside a value validates); comments aligned in both scripts; docs/agents/task-files.md states the value and block-end rules. Red confirmed before the fix (6 FAIL), green after (46 passed); mutation checks red-then-green for both test files with files restored (diff-verified). 115 verified on a copy: todo->doing move via --root sandbox, diff shows only the date line and the appended note, both paragraph breaks kept, the original in todo/ untouched. Observation: the original 115 has no trailing newline and the task-move rewrite adds one (pre-existing normalization, not a loss). make lint ok; make check all targets passed (audit/doctor WARNs are sandbox noise).
  Code review: Spec axis clean (no missing or partial requirements, no scope creep); Standards axis: no hard violations, one comment-accuracy fix applied (the check-task-files.sh comment now notes the validator tolerates blank lines anywhere in the block while task-move.sh re-emits only the ones that follow a key line); the grep-line-number idiom repeated in tests is the suite's own idiom (repo style overrides); mutation checks ran red-then-green for both test files before the review. Committed c47417f. docs/agents/task-files.md rule is local-only: docs/agents/ is git-ignored.
