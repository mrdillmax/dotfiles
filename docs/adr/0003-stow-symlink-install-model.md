# Module files reach $HOME as relative Stow symlinks, never copies or adopted files

Each `modules/<name>/` directory is one GNU Stow package linked into `$HOME`
as relative symlinks, one `stow --no-folding` run per module. A conflict
prepass backs up and clears everything stow would abort on, because stow
aborts all operations on any conflict. `--no-folding` is mandatory: default
stow folds a subtree into one directory symlink, and a rendered template would
then write into the repo through it. `--adopt` is never used: it would move
existing target files into the repo.

## Considered Options

- `--adopt` to absorb pre-existing files: rejected — it moves user files into
  the repo tree.
- Default stow folding: rejected — a folded directory symlink lets rendered
  output leak into the repo.
- Per-file absolute symlinks (the pre-Stow model): replaced — stow does not
  own absolute links and aborts on them.

## Evidence

- `lib/install.sh`, `stow_module_files` comment: the prepass exists because
  stow aborts all operations on any conflict ("verified"); `--no-folding` is
  mandatory for the render-write reason; "Never --adopt".
- `modules/AGENTS.md`, "Linking into `$HOME`": one `stow --no-folding` run
  per module, as relative symlinks.
- git: `ca477b5` "feat(installer): link dotfiles with GNU Stow (075)".
