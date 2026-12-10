# Issue tracker: Local Markdown

Issues and specs live in `personal/<status>/NNN-slug.md`. Follow
`docs/agents/task-files.md` for file format and `scripts/task-move.sh` moves.

- **Publish to the issue tracker**: create `personal/todo/NNN-slug.md`
  with an `NNN` id one higher than the largest existing id across
  `personal/*/*.md`.
- **Fetch the relevant ticket**: grep for the title across
  `personal/*/*.md` and read the matching file.
- **Stay local**: no `gh`, no labels, no PRs.
