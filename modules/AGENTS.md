# Modules

Adds to the root `AGENTS.md`; the root rules still apply.

`module.conf` keys: `DESCRIPTION`, `PACKAGES=()`, `SERVICES=()`,
`REQUIRES=()`. Files under `home/` are installed with `link_path` (symlink)
or `copy_file` (copy with mode). Executables end up in `~/.local/bin`,
configs in `~/.config`.

New module or package:

1. `modules/<name>/module.conf` + `home/...` files.
2. Menu entry in `lib/menu.sh` / `dotfiles-control-center` if needed.
3. Packages in `packages/catalog.tsv` (TSV, keep the column order).
4. `tests/<name>.sh`.

Start from a similar existing module and follow it.

Vendoring third-party code: clone upstream first and copy the files
unchanged. Record the source URL, the upstream commit and the license in
`THIRD_PARTY.md` and the module README. Never replace a vendored license
with your own text.
