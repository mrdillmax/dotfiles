# Task files

One file per task under `personal/` (git-ignored, never commit it):

- `personal/<status>/NNN-slug.md` — the task; the status folder is its state.
- `personal/logs/` — per-task run logs written by `run-tasks.sh`.

Status folders:

- `todo/`: waiting to start. The first file in alphabetical order is the
  current task.
- `doing/`: being worked on; at most one file at a time.
- `unverified/`: committed, waiting for the user's live check.
- `blocked/`: waiting for an answer or decision; the task's `notes:` say
  what it waits for.
- `done/`: verified live by the user.

The `NNN` id is unique across all folders and the file name never changes
after creation, so logs and references keep pointing at the same task.

Task files are the only task state; a commit records work, not verification.
Before creating a task file for a found problem, search the existing tasks
in every `personal/` status folder for coverage; when one already covers
it, extend that task via `task-move.sh --notes` instead of creating a
duplicate.

Search `personal/` with `ls`, `find`, or grep: the glob tool skips
git-ignored paths and returns nothing.

## File format

Line 1 is a `# <title>` heading. Under it the body: description and subtasks
(one file or one behavior each). After the body, a meta block records the
task's history:

```
# <Task title>
<One-sentence description.>

- [ ] <subtask>
- [ ] <subtask>

---
date: <YYYY-MM-DD>
commit: `<short hash>`
files: `<paths>`
check: <what the user verifies live>
done: <one sentence>
notes: <what the next agent must know>
```

Meta rules:

- The block starts with a `---` separator; each key is `key: value`.
- A value that spans lines continues on the next lines, indented by two
  spaces. `check:` may instead be a numbered list of indented items.
- Every `check:` item must be applicable on the host where the task will
  be verified live (no battery or lid checks on a lid-less desktop, etc.).
- Key order: `date`, `commit`, `files`, `check`, `done`, `notes`.
- `date` is the date of the last move or meta update; `task-move.sh`
  updates it on every run.
- The meta block is the file's last block; text after it breaks
  `scripts/check-task-files.sh`. Append to a task through `task-move.sh`,
  never by hand.
- `unverified` files carry `date`, `commit`, `files`, `check`; `done` files
  add `done`. Files in `todo/`, `doing/`, `blocked/` may have no meta block.

## Moving a task

Move task files with `scripts/task-move.sh`; it finds the file by its exact
`# <title>` heading, moves it into the status folder, and updates the meta
block. A task already in the target folder is not moved, only its meta block
is updated. Keys the command does not touch are kept. It refuses, without
changing anything, when the title matches no file or more than one:

```
scripts/task-move.sh <status> --title <t> [--commit <hash>] [--files <paths>]
                     [--check <text>] [--summary <text>] [--notes <text>]
```

Move a task when:

- you commit its work: `unverified`, with `--commit`, `--files` and `--check`;
- the user confirms it works live: `done`, with `--commit`, `--files` and
  `--summary`;
- it waits for an answer or decision: `blocked`, with `--notes` saying what
  it waits for.

`--notes` is valid for every move except `done` and appends to an existing
`notes:` value as indented continuation lines; `--check` only for
`unverified`; `--summary` only for `done`.

## Autonomous runs

`run-tasks.sh` (repo root, git-ignored) runs the tasks unattended, one per
agent session: it moves the first `todo/` file to `doing/`, runs one session
inside the `ai-box` sandbox, and routes the result — `blocked/` when the
agent leaves questions in the task file, `unverified/` when the work is
committed, back to `blocked/` when the session fails. `ai-box` is the
sandbox launcher, a host script outside the repo; the AGENTS.md Sandbox
section describes what the sandbox enforces.

## What to leave for the next agent

The next agent will not remember your mistakes or decisions.

- About the code (why, a gotcha, a non-obvious reason): a comment next to the
  code.
- About the task or process (decision, failed approach, open question): the
  task's `notes:`. Append one short line each time you learn something a
  later step needs; files survive compaction, memory does not.
