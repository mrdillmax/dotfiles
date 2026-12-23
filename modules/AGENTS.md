# Modules

Search module trees with `find` or `ls -a`: the `$HOME` files sit directly
under `modules/<name>/` behind dot-directories (`.local`, `.config`) that the
glob tool skips.

## module.conf

Keys: `DESCRIPTION`, `PACKAGES=()`, `SERVICES=()`, `REQUIRES=()`,
`OPTIONAL`. `OPTIONAL=1` marks a feature the control center can switch off;
it never excludes the module from installation — every module the host
supports installs.

## Linking into `$HOME`

The module directory itself is the GNU Stow package: its plain files are
linked into `$HOME` with one `stow --no-folding` run per module
(`-d modules -t $HOME <name>`), as relative symlinks. Executables end up in
`~/.local/bin`, configs in `~/.config`.

Kept off stow (generated content and links outside the repo):

- `module.conf`, the uwsm `*.common` env fragments, and `plugin/` never link.
- `.in` files are rendered templates.
- `@FIREFOX_PROFILE_DIR@` / `@OBSIDIAN_VAULT@` path segments resolve on the
  host.
- `SYMLINKS=()` entries (`link:target`, absolute `target`) link files the
  repo does not own.

## Layout-bound relative paths

Scripts that resolve the repo root or a sibling module through a fixed `../`
chain encode the layout depth in their path math, so a `grep` for a layout
string misses them: `dotfiles-control-center` and `dotfiles-monitor-layout.sh`
(4 levels up from `modules/<name>/.local/bin`), `idle-dim.sh` (3 levels to
`modules/`), `waybar-update.sh` (4 levels up, through the stow symlink; the
test asserts the resolved root). After a layout change, re-check each resolved
root with its test: `tests/control-center.sh`, `tests/idle.sh`,
`tests/waybar-update.sh`.

## New module or package

1. `modules/<name>/module.conf` + config files.
2. Menu entry in `lib/menu.sh` / `dotfiles-control-center` if needed.
3. Packages in `packages/catalog.tsv` (TSV, keep the column order).
4. `tests/<name>.sh`.

## Vendoring third-party code

Clone upstream first and copy the files unchanged. Record the source URL,
the upstream commit, and the license in `THIRD_PARTY.md` and the module
README. Keep the upstream license text as shipped.

- Vendored text files end with a final newline: the pre-commit hook blocks
  a commit without one, so append a newline when upstream lacks it. A
  vendored file with trailing whitespace that you keep as-is goes into the
  `WS_EXCLUDE` list in `tests/style.sh`.
- MIT material needs no bundled file: the shared MIT text in
  `THIRD_PARTY.md` covers it.
- Any other license: copy the upstream license file next to the vendored
  files; when the directory is an install target, exclude the license files
  from the install map; record every directory that holds a license file in
  `THIRD_PARTY.md` (`tests/third-party.sh` checks them by directory).
