# Issue tracker: Local Markdown

Tasks and tickets live in `.tasks/<status>/NNN-slug.md`. Follow
`docs/agents/task-files.md` for file format and `scripts/task-move.sh` moves.

Design artifacts live elsewhere: resolved terms in `GLOSSARY.md` and
approved decisions as ADRs under `docs/adr/` (see `docs/agents/domain.md`),
not in `.tasks/`.

- **Publish to the issue tracker**: create `.tasks/todo/NNN-slug.md`
  with an `NNN` id one higher than the largest existing id across
  `.tasks/*/*.md`.
- **Fetch the relevant ticket**: grep for the title across
  `.tasks/*/*.md` and read the matching file.
- **Stay local**: no `gh`, no labels, no PRs.
