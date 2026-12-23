# Test workflow polish: mutation how-to and shared rofi stub

Two small items from the 2026-12-06 retro.

- [x] `AGENTS.md`, Testing section: say how to confirm a mutation check —
      run the specific test file (`./tests/<file>.sh`) and grep its
      FAIL line, instead of scanning full-suite output. Editing AGENTS.md
      requires the `writing-for-agents` skill
- [x] Dedup the fake-rofi stub contract shared by `tests/binds.sh` and
      `tests/control-center.sh` (invocation counter in `$ROFI_STATE`,
      one response line per call in `$ROFI_RESPONSES`, each call's stdin
      captured to `$ROFI_STATE.in.$n`) into a `tests/` helper — but
      FIRST check the state of 053-055: if the test audit already
      reworked these files, fold the dedup there or drop this subtask
      (dropped: the contract never left `tests/binds.sh`, see notes)
- [x] make lint + ./tests/run.sh (both green); no commit — the only change
      is the untracked `AGENTS.md` edit; closed `done` on user verification
      instead of `unverified` (see Questions)

## Questions

Resolved 2026-12-12: option 1 — the user verified the local `AGENTS.md`
edit and closed the task `done` with `commit: none`.

`AGENTS.md` is untracked since 022d37c (2026-12-10, `.gitignore` lines
54-59), so the mutation-check how-to — already applied to the local
`AGENTS.md` Testing section — produces no git diff: nothing to commit, no
diff for code-review, and no `--commit` hash for an `unverified` move.
How should this task be recorded?

1. The local `AGENTS.md` edit is the deliverable — then which status and
   commit should the task end in (task-move.sh requires `--commit` for
   `unverified`/`done`)?
2. Put the rule in a tracked doc instead — which one? (No tracked doc
   currently covers the test workflow; `git grep` for `make lint` in
   `*.md` finds nothing.)
3. Re-track `AGENTS.md` (would reverse the 022d37c policy).

---
date: 2026-12-12
commit: `none`
files: `AGENTS.md`
done: Mutation-check how-to shipped as one line in the local AGENTS.md Testing section (untracked since 022d37c, so commit none; lint and suite green); rofi stub dedup dropped — the contract only ever lived in tests/binds.sh; user verified the edit live on 2026-12-12.
notes: Retro findings 2026-12-06. Why the how-to line: a mutation run
       grepped the wrong string and the result was briefly misread as
       "mutation did not fire" — one wasted debug cycle. The stub
       contract lives around tests/binds.sh:250; control-center.sh has
       its own copy. Order: the dedup subtask after 053-055 (they
       rewrite the same test files); the AGENTS.md line is independent.
  Dedup subtask dropped 2026-12-12: the $ROFI_STATE/$ROFI_RESPONSES/.in.$n contract exists only in tests/binds.sh (git log -S --all: introduced there in 0fd45dd 2026-12-06, never in tests/control-center.sh; control-center.sh stubs rofi via per-test rofi_pick overrides + a --rofi-delete binary stub instead). 054/055 did not touch either file; 055 added tests/control-center-rofi.sh with a different record-only rofi-binary stub contract (rofi.log/rofi.log.<n>, no canned responses). No shared contract remains to dedup, and unifying binds.sh's canned-response stub with control-center-rofi.sh's record-only stub would be a new design beyond this task. AGENTS.md line: task names root AGENTS.md Testing section; harness.md 'placement is not magic' + one-bullet phrasing per the task text.
  Blocked 2026-12-12 on the Questions above: AGENTS.md is untracked since 022d37c, so the (already-applied) Testing-section bullet yields no git diff, no commit, no reviewable change. State when blocked: bullet added to local AGENTS.md Testing section (on disk, git-ignored — survives locally, not in any clone); dedup subtask dropped (see earlier note); make lint green; ./tests/run.sh green (52 files, 737 passed, 0 failed); code-review not run — git diff HEAD is empty. Uncommitted work: none tracked (the AGENTS.md edit is ignored by design).
