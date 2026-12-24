# Task files

One file per task under `.tasks/` (tracked — the history is part of the
repository):

- `.tasks/<status>/NNN-slug.md` — the task; the status folder is its state.
- A feature spec covering several tasks lives as
  `.tasks/todo/NNN-<slug>-spec.md`; move it with the last ticket, or it
  stays orphaned in `todo/`.
- `.tasks/logs/` — per-task run logs written by `run-tasks.sh`; git-ignored,
  they quote live-machine output.

Status folders:

- `todo/`: waiting to start. The first file in alphabetical order is the
  current task.
- `doing/`: being worked on; at most one file at a time.
- `unverified/`: committed, waiting for the user's live check.
- `blocked/`: waiting for an answer or decision; the task's `notes:` say
  what it waits for.
- `done/`: verified live by the user.

A task whose changes live only in git-ignored files still moves to
`unverified/` like any other: nothing is committed, so its meta carries
`commit: none` and `files: none`, and `check:` says what to verify on
disk; after the user verifies it, it closes as `done` with `commit: none`.

The `NNN` id is unique across all folders and the file name never changes
after creation, so logs and references keep pointing at the same task.

Task files are the only task state; a commit records work, not verification.
Before creating a task file for a found problem, search the existing tasks
in every `.tasks/` status folder for coverage; when one already covers
it, extend that task via `task-move.sh --notes` instead of creating a
duplicate.

Search `.tasks/` with `ls`, `find`, or grep. The status folders are tracked,
so the glob tool finds them; only `.tasks/logs/` is ignored and needs an
explicit grep. A subagent brief that searches the task tree says which of
the two it means.

## File format

Line 1 is a `# <title>` heading. Under it the body: description and subtasks
(one file or one behavior each). Tick each subtask (`- [x]`) as it lands: a
later session reads an unticked item as work still open. A claim about repo
state or history in the body cites the file or commit it was checked against,
or is phrased as a step to verify. After the body, a meta block records the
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
  A blank line belongs to the value above it: a value runs from its
  `key:` line to the next key line, paragraph breaks included, and
  `task-move.sh` re-emits them as-is on every move.
- Every `check:` item must be applicable on the host where the task will
  be verified live (no battery or lid checks on a lid-less desktop, etc.)
  and proven to apply the change; an alternative enters a check only after
  it has been seen working.
- Key order: `date`, `commit`, `files`, `check`, `done`, `notes`.
- `date` is the date of the last move or meta update; `task-move.sh`
  updates it on every run.
- The meta block is the file's last block, running from its `---` to the
  end of the file; text after it breaks `scripts/check-task-files.sh`.
  Append to a task through `task-move.sh`, never by hand.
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

Commit a move with both sides staged (`git add -A .tasks/`): the old
folder's deletion is unstaged by default, and a rename split across two
commits loses the rename in each commit's diff.

Move a task when:

- you commit its work: `unverified`, with `--commit`, `--files` and `--check`;
- the user confirms it works live: `done`, with `--commit`, `--files` and
  `--summary`;
- it waits for an answer or decision: `blocked`, with `--notes` saying what
  it waits for.

`--notes` is valid for every move except `done` and appends to an existing
`notes:` value as indented continuation lines; `--check` only for
`unverified`; `--summary` only for `done`. To append findings to a task
without moving it, pass the status folder it already sits in (for example
`todo`) as `<status>`. The status's required arguments apply to the
in-place update too: an `unverified` task still needs `--commit`, `--files`
and `--check`, and `--check` replaces the stored value.

## Autonomous runs

`run-tasks.sh` (repo root, git-ignored) runs the tasks unattended, one per
agent session inside the `ai-box` sandbox. The script points at the task
instead of moving it: a `.md` already in `doing/` means an earlier session
left it unfinished, so the script tells the agent to continue after that
session; otherwise it points at the first `todo/` file and the agent moves
it to `doing/` with `scripts/task-move.sh`. After the session the script
only reports the
outcome — `unverified/` (plus a retro session), `blocked/`, misplaced in
`done/`, or failed. A task left in `doing/` is picked up again on the next
pass; after three runs without finishing, the script moves it to
`blocked/` and continues with the next task, so an unattended run never
stalls on one stuck task. `ai-box` is a host script outside the repo; the
AGENTS.md Sandbox section describes what the sandbox enforces.

## What to leave for the next agent

The next agent will not remember your mistakes or decisions.

- About the code (why, a gotcha, a non-obvious reason): a comment next to the
  code.
- About a code location (which function, call site, or pattern): a function
  name or a grep anchor, not a line number — numbers drift as files change
  between tasks and point the next agent at the wrong line.
- About the task or process (decision, failed approach, open question): the
  task's `notes:`. Append one short line each time you learn something a
  later step needs; files survive compaction, memory does not.
