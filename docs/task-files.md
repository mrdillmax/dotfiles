# Task files

State lives in `personal/` (git-ignored, never commit it):

- `progress.md`: active tasks with subtasks. The first task is the current
  one.
- `unverified.md`: the task is committed, but not yet checked on the live
  machine.
- `done.md`: verified live by the user.

These three files are the only task state; no parallel summaries or handoff
files. A commit records work, not verification.

Flow: `progress.md` -> `unverified.md` -> `done.md`. Moving a task means
cutting its block from one file and pasting it into the next in that file's
format.

- Move a task to `unverified.md` when you commit it.
- Move a task to `done.md` only when the user confirms it works live.
- Break large tasks into subtasks (one file or one behavior each).

## Formats

Markers: `[ ]` planned, `[~]` in progress, `[!]` blocked (say what it waits
for). Under a `## <YYYY-MM-DD>` heading, create it if missing and append at
the bottom. Use these formats for every block you write or move. Leave
older blocks in other formats as they are.

`progress.md`:

```
## [~] <Task title>
<One-sentence description.>
- [ ] <subtask>
- [ ] <subtask>
Notes: <interview answers, decisions, gotchas, failed approaches>
       (may span several lines; indent the continuation lines)
```

`unverified.md`:

```
## <YYYY-MM-DD>
- [ ] <task title>
      | commit: `<short hash>`
      | files: `<paths>`
      | Check: <what the user verifies live>
      | Notes: <only if the next agent must know something>
```

`done.md`:

```
## <YYYY-MM-DD>
- [x] <task title> | commit: `<short hash>` | files: `<paths>` | done: <one sentence>
```

## What to leave for the next agent

The next agent will not remember your mistakes or decisions.

- About the code (why, a gotcha, a non-obvious reason): a comment next to the
  code.
- About the task or process (decision, failed approach, open question): the
  `Notes:` line of the task.
