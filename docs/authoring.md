# Authoring and mechanics

This page is for extending the repository: adding a module, writing its
tests, shipping a migration, and knowing what the pre-commit hook checks. It
does not cover installing the desktop
([arch-install.md](arch-install.md)) or how the installer works inside
([architecture.md](architecture.md)); terms used here are defined in
[GLOSSARY.md](../GLOSSARY.md). The `AGENTS.md` files at the repo root and in
`docs/`, `modules/`, `tests/`, and `migrations/` carry the agent-facing
instructions with more detail; this page is the human-facing counterpart and
links to them where they go deeper.

## Add a module

A module is one directory under `modules/` whose plain files link into `$HOME`
as a single Stow package: every plain file becomes a relative symlink, so an
edit in the repo is live immediately. To add a module:

1. Create `modules/NAME/` and place each file where it should live under
   `$HOME`, for example `modules/NAME/.config/APP/config`.
2. Write `modules/NAME/module.conf`. The installer parses it by sourcing it
   (`load_module_conf` in `install.sh`); the keys it reads:

   | Key | Meaning |
   |-----|---------|
   | `DESCRIPTION` | One-line purpose; `scripts/modules-doc.sh` prints it into the generated module reference |
   | `PACKAGES` | Packages to install from the catalog |
   | `SERVICES` | systemd user services to enable |
   | `REQUIRES` | Modules that must install together |
   | `SYMLINKS` | `LINK:TARGET` entries for files the repo does not own |

   `OPTIONAL=1` flags a feature the control center can toggle off; the module
   still installs whenever its host supports it.
3. Add catalog entries in `packages/catalog.tsv` and keep the column order:
   `package`, `category`, `role`, `default`, `host`, `gpu`, `description`,
   `aur`.
4. When the module appears in a menu, add the entry in `lib/menu.sh` and the
   control center (`dotfiles-control-center`).
5. Write `tests/NAME.sh` (see "Write tests").

Some files never link, decided by path tail (`STOW_REPO_ONLY_TAILS` and
`STOW_GENERATED_TAILS` in `lib/install.sh`): `module.conf`, the uwsm
`*.common` environment fragments, and the `plugin/` tree stay in the repo;
`.in` templates are rendered into `$HOME`, and paths carrying
`@FIREFOX_PROFILE_DIR@` or `@OBSIDIAN_VAULT@` segments resolve on the host.

### Vendor third-party code

Copy files unchanged from a fresh upstream clone, then log the source URL, the
upstream commit, and the license in `THIRD_PARTY.md` and the module README;
license text ships exactly as upstream wrote it. Vendored text ends with a
final newline (the pre-commit hook blocks a commit without one), kept
trailing whitespace goes into the `WS_EXCLUDE` list in `tests/style.sh`, and
every directory holding a license file is listed in `THIRD_PARTY.md` for
`tests/third-party.sh`. MIT material rides on the shared MIT text already in
`THIRD_PARTY.md`. `modules/AGENTS.md` carries the full rules, including which
license files leave the install map.

## Write tests

Run the suite with `./tests/run.sh` (or `make test`), a subset with patterns
(`./tests/run.sh hypr-float`), or one file standalone (`bash tests/NAME.sh`).
`tests/run.sh` pins `HOME` and the XDG directories into a throwaway tree for
the whole run, so a test that forgets its own pin writes there, not into the
live home. A standalone run has no such safety net.

The conventions — `tests/AGENTS.md` carries the full list, gotchas included:

- Isolate every test: a temporary `$HOME`/XDG tree from `mktemp -d`, cleaned
  by an EXIT trap. Stub system tools by writing executables into `$work/bin`,
  prepending it to `PATH`, logging invocations, and asserting against the log.
- Prove the stub fired — assert its answer queue is empty or its output shows
  up in the captured output. If the stub never fired, the check would pass
  for the wrong reason.
- A stub answers the way the real tool answers — check the tool's source or
  docs, not existing stubs.
- To test a function of a module's bin script, source the script; it guards
  its dispatcher with `if [[ ${BASH_SOURCE[0]} == "$0" ]]` — add the guard
  when it lacks one.
- Expose state through an overridable directory (the `STATE_DIR` pattern) and
  point it at a temp dir; never touch the live Wayland session or real
  configs.
- Use synthetic fixture home paths (a fake username such as `testuser`),
  never the live username, so commits stay free of user-home paths.
- When an optional interpreter is missing, record a pass and skip: check with
  `command -v` first.

Prove every new test with one mutation check: break the behavior it targets
and see it fail, restore and see it pass, then record both results in the
task file's `notes:`. Before committing, run `make lint`; `make check` adds
the tests, audit, and doctor layers (see [architecture.md](architecture.md)
for the targets).

### Sandbox limits

The `ai-box` sandbox writes only inside the repo tree and grants no
`/dev/dri`, so the compositor tests skip green when their prerequisites are
missing: `tests/hypr-headless.sh` needs a render node and skips on the
proprietary NVIDIA driver, which has no software-rendering path for a second
private compositor; `tests/gamescope-render.sh` needs gamescope with
`vulkan-swrast` and a read-write bind of `/dev/udmabuf`. Device grants are
the user's call; the repo ships each harness plus its skip path.

## Add a migration

A migration upgrades live state when the repo `VERSION` moves ahead of the
stored version. The `VERSION` file at the repo root holds a single integer;
the applied version lives in `~/.local/state/dotfiles/version`.
`run_migrations` (`lib/migrate.sh`) runs from `install_config_files` before
any configuration file is written: it applies the `migrations/NNN-name.sh`
scripts with `from < NNN <= to`, once, in
numeric order, and writes the new stored version atomically. `--dry-run` lists
the migration titles and executes nothing.

Each migration runs as a standalone bash script in a subshell with
`DOTFILES_DIR`, `REAL_HOME`, `STATE_DIR`, `STATE_FILE`, and `BACKUP_DIR`
exported. `migrations/AGENTS.md` holds the template and the authoring rules:
idempotent, back up every file you modify with `backup_path`, and print sudo
commands for the user instead of running them.

## The pre-commit hook

Install it once with `make hooks`: it links `hooks/pre-commit` into
`.git/hooks` and touches nothing global. On every commit it checks the staged
files and blocks:

- forbidden secret paths and high-confidence secret patterns in staged
  content;
- shellcheck errors in staged shell scripts (`*.sh`, or any first line that
  is a shell shebang);
- staged text files without a final newline;
- generated matugen output — the templates are the source of truth;
- task-file layout violations (`scripts/check-task-files.sh`).

It warns and asks for confirmation on hardcoded `/home/<user>` paths and disk
UUIDs. The only bypass is `git commit --no-verify`, which is not recommended.
