# Issue tracker: Local Markdown

Issues and specs for this repo live as task blocks in `personal/progress.md`.

## Conventions

- **One task per block** under a `## [~] <Task title>` heading (or `[ ]` / `[!]` markers).
- **Read a ticket**: grep for its title in `personal/progress.md`. The first matching block is the current task.
- **Publish a ticket**: append a new block to `personal/progress.md` using the format in `docs/task-files.md`.
- **Move a ticket**: cut the block from one file and paste it into the next (`progress.md` → `unverified.md` → `done.md`).
- **Never use `gh` or any network call**. No labels, no PRs as a request surface.

## When a skill says "publish to the issue tracker"

Add a new task block to `personal/progress.md` in the format defined by `docs/task-files.md`.

## When a skill says "fetch the relevant ticket"

Read the matching block from `personal/progress.md` (grep by title).
