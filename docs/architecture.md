# Architecture

Use this page to map how the repository fits together: how the installer
links configuration into `$HOME`, where the GPU profile and host profile
split in, how matugen theming and migrations fit, and how the test layers
guard each part. It is the map for developers and agents changing the repo. A
fresh-machine install walkthrough is in [arch-install.md](arch-install.md);
the contents of each module are in [modules.md](modules.md); GPU and host
details are in [concepts.md](concepts.md). Domain terms are defined in
[GLOSSARY.md](../GLOSSARY.md), and each significant design decision has an ADR
in [docs/adr/](adr/) that the section using it links to.

## Install flow

On a fresh machine, `bootstrap.sh` installs the installer prerequisites and
then opens the same menu. `install.sh` sources the 19 `lib/` function files,
parses its flags, and runs `main()`:

1. Parse flags (`--dry-run`, `-h|--help`). Without a terminal only the
   read-only dry run works.
2. `init_setup` resolves `REAL_HOME`, sets the backup directory under
   `~/.dotfiles-backup/<timestamp>/` and the state directory under
   `~/.local/state/dotfiles/`, detects the host (`detect_host_type`) and the
   GPU profile (`detect_gpu_profile`), and loads the host appearance settings.
3. Open the interactive main menu (`lib/menu.sh`), or in `--dry-run` print the
   full plan and change nothing.

The first-run orchestrator `run_setup` (`lib/install.sh`) then walks
repositories, packages, configuration, system (`/etc`), kernel.

The installer sources these `lib/` files:

| File | Role |
|------|------|
| `lib/common.sh` | Shared helpers for the installer and the maintenance scripts |
| `lib/firefox.sh` | Firefox profile discovery for the chrome theme placeholder |
| `lib/tui.sh` | TUI abstraction: gum, then whiptail, then dialog, then plain bash |
| `lib/monitors.sh` | Monitor detection and layout rendering; host and GPU detection |
| `lib/modules.sh` | Module selection; every module the host supports installs |
| `lib/dock.sh` | Copies the saved dock layout from `hosts/<host>/monitor-profiles.conf` |
| `lib/packages.sh` | Catalog selection, per-application picker and installation |
| `lib/system.sh` | Installation of the `/etc` files |
| `lib/services.sh` | User services for the selected modules |
| `lib/desktop.sh` | Desktop database and default-application refresh |
| `lib/cursor.sh` | Cursor theme installation and rendering |
| `lib/kernel.sh` | Kernel selection by CPU microarchitecture level |
| `lib/wallpaper.sh` | Wallpaper path handling |
| `lib/restore.sh` | Backup listing and manifest-driven restore |
| `lib/uninstall.sh` | Manifest-driven uninstall |
| `lib/theme.sh` | Wallpaper-driven color generation (matugen) |
| `lib/menu.sh` | Interactive main menu |
| `lib/migrate.sh` | Config version and ordered migrations |
| `lib/install.sh` | Stow linking, template rendering, the stages, the orchestrator |

The remaining `lib/` files (`diag`, `dns`, `dns_config`, `firewall`,
`secrets`) back `scripts/` and the test suite; `install.sh` does not source
them.

## Linking modules into `$HOME`

Each module directory under `modules/` is one Stow package. For every selected
module, `stow_module_files` (`lib/install.sh`) runs one
`stow --no-folding -d modules -t $HOME <name>` pass, so a repo edit is live in
`$HOME` immediately (see the [stow symlink install
model](adr/0003-stow-symlink-install-model.md)). The `module.conf` in each
module declares its packages, services and dependencies, and never links (see
the [module.conf contract](adr/0004-module-conf-contract.md)).

Two families of files stay out of the plain link:

- Repo-only paths: `module.conf`, the uwsm `*.common` env fragments, and
  `plugin/` trees.
- Generated paths: `.in` templates and paths carrying `@FIREFOX_PROFILE_DIR@`
  or `@OBSIDIAN_VAULT@` segments.

`render_template` writes the rendered copy into `$HOME`, resolving every
`@PLACEHOLDER@`: home path, Obsidian vault, fonts, icon and GTK themes, cursor
theme and size, control-center bind, terminal app, Qt font strings. Before stow
runs, a conflict prepass backs up
and clears whatever stands where a link belongs; each link is recorded in the
state file `managed.tsv`, which drives restore and uninstall. Nothing uses
`stow --adopt`, and `--dry-run` stops after the prepass (see the [installer
safety model](adr/0008-installer-safety-model.md)).

## Host and GPU profiles

The install base is universal; two detections tailor it per machine (see the
[host/GPU profile split](adr/0006-host-gpu-profile-split.md) and
[concepts.md](concepts.md) for the full tables):

- `detect_host_type` (`lib/monitors.sh`) reads battery and chassis type to
  pick `desktop` or `laptop`; `HOST_NAME` overrides it. The per-machine files
  live in `hosts/<host>/`: appearance, control-center bind, cursor theme, Hyprland
  input and environment fragments, monitor layouts.
- `detect_gpu_profile` (`lib/monitors.sh`) reads `systemd-detect-virt` and
  `lspci` to pick one of `nvidia`, `hybrid`, `amd`, `intel`, `vm`,
  `software`; `GPU_PROFILE` overrides it. `render_uwsm` (`lib/install.sh`)
  folds `profiles/gpu/<profile>/env` into `~/.config/uwsm/env`, and catalog
  entries gated `host=` or `gpu=` in `packages/catalog.tsv` appear only on the
  matching machines.

## Theming with matugen

`modules/matugen/` is the source of truth: a `config.toml.in` template plus
the color templates for spicetify, mpv, hyprlock and hyprtoolkit (see the
[matugen templates source of truth](adr/0005-matugen-templates-source-of-truth.md)).
During the configuration stage, `generate_theme_if_possible` (`lib/theme.sh`)
runs `matugen image WALLPAPER` against `~/.config/matugen/config.toml`, taking
the wallpaper from `~/.config/hypr/wallpaper.path`, then signals waybar with
SIGUSR2 to pick the new palette up. The theme menu, which the control center
calls, re-runs matugen against the same config. Generated color output never
lands in the repo; the pre-commit hook blocks it.

## Migrations

A migration upgrades live state when the repo `VERSION` advances (see the
[version-based migrations](adr/0007-version-based-migrations.md)). `VERSION`
at the repo root holds a single integer; the applied version lives in
`~/.local/state/dotfiles/version`. `run_migrations` (`lib/migrate.sh`) runs
from `install_config_files` before any configuration file is written: it picks
the `migrations/NNN-name.sh` scripts with `from < NNN <= to`, confirms them
(`--dry-run` only lists the plan), runs each in a subshell with the install
globals exported, and writes the new state version atomically.

## Test layers

`tests/run.sh` runs every `tests/*.sh` against a throwaway temporary
`$HOME`/XDG tree, with stubs standing in for system tools (see the [stubbed
test convention](adr/0009-stubbed-test-convention.md)); each test file also
runs standalone. The compositor and GUI tests (`tests/hypr-headless.sh`,
`tests/gamescope-render.sh`) start a private session and skip green when their
prerequisites are missing. `scripts/ui-shot.sh` stages a config tree and
captures a composited PNG for the visual self-check. `scripts/audit.sh` and
`scripts/doctor.sh` are the read-only layers behind `make audit` and
`make doctor`.

## Make targets

`make help` is the source of truth for this reference; the table mirrors what
it prints, and `help` is the default goal:

| Target | What it does |
|--------|--------------|
| `make lint` | `bash -n` + shellcheck on every shell file, plus a trailing-newline check on all text files |
| `make test` | shell test suite (temporary HOME, live files untouched) |
| `make check` | lint + test + audit + doctor |
| `make audit` | read-only repository audit |
| `make doctor` | read-only system and config health check |
| `make hooks` | install the repository pre-commit hook |

`make hooks` links `hooks/pre-commit` into `.git/hooks`; pass `DRY_RUN=1` to
preview. The hook blocks staged secrets, shellcheck errors, missing final
newlines, generated matugen output, and task-file layout violations, and
touches nothing global.

The user-facing entry points, which `make help` also lists:

- `./install.sh` — main menu
- `./install.sh --help` — usage and options

## Where to look next

- [modules.md](modules.md) — what each module contains
- [concepts.md](concepts.md) — GPU profiles, host profiles, updates, backups
- [system.md](system.md) — the optional `/etc` stage
- [arch-install.md](arch-install.md) — install walkthrough
- [docs/adr/](adr/) — the decisions behind each part
- [tests/AGENTS.md](../tests/AGENTS.md) — test conventions and gotchas
- [authoring.md](authoring.md) — how to add modules, tests, and migrations
