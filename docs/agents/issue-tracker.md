# Issue tracker: Local Markdown

Issues and specs for this repo live as task files under `personal/<status>/`.
The file format and the move command are defined in `docs/task-files.md`.

## Conventions

- **One task per file**: `personal/<status>/NNN-slug.md` with a `# <title>`
  heading on line 1.
- **Read a ticket**: grep for its title across `personal/*/*.md`, then read
  the matching file.
- **Publish a ticket**: create `personal/todo/NNN-slug.md` in the format of
  `docs/task-files.md`; pick an `NNN` id one higher than the largest existing
  id.
- **Move a ticket**: run `scripts/task-move.sh <status> ...` (see
  `docs/task-files.md`); it keeps the file name and updates the meta block.
- **Tickets stay local**: no `gh`, no labels, no PRs as a request surface.

## When a skill says "publish to the issue tracker"

Create a new task file in `personal/todo/` in the format defined by
`docs/task-files.md`.

## When a skill says "fetch the relevant ticket"

Grep for the title across `personal/*/*.md` and read the matching file.
