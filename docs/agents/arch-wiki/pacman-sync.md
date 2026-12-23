# pacman sync and upgrade semantics

Arch-level pacman facts about syncing and upgrading, summarized for this
repo. Tool-level helper flags: `../tool-docs/misc-tools.md` (yay/paru);
man pacman(8) for options.

Verified 2026-12-19 against pacman 7.1.0.r9.g54d9411-4 (libalpm 16.0.1)
and ArchWiki `Pacman`, `System maintenance` (both fetched).

## Never partial-upgrade: -Syu, not -Sy

- `pacman -Sy <pkg>` refreshes only the sync database; installing against a
  half-updated system can pull new libraries an old system cannot satisfy.
  Arch only supports full system upgrades.
  [7.1.0.r9.g54d9411-4 | 2026-12-19 | wiki/Pacman; wiki/System_maintenance#Partial upgrades are unsupported]
- Rule: never run bare `pacman -Sy`; always `pacman -Syu` (or an AUR helper
  that wraps it, see `aur-yay.md`).
  [7.1.0.r9.g54d9411-4 | 2026-12-19 | wiki/System_maintenance#Avoid certain pacman commands]
- Skipping packages (`IgnorePkg`) or repeatedly deferring an upgrade is also
  a partial upgrade — unsupported.
  [7.1.0.r9.g54d9411-4 | 2026-12-19 | wiki/Pacman#Skip package from being upgraded]

## --needed and re-installs

- `pacman -S <pkg>` re-installs a package even when it is already
  up-to-date; `--needed` skips packages that are installed and current.
  [7.1.0.r9.g54d9411-4 | 2026-12-19 | wiki/Pacman#Installing package groups]
- The repo always passes `--needed`, on the official path and the AUR path
  alike. [repo lib/packages.sh:297,301]

## Package groups

- `pacman -S <group>` prompts for the group's members; the selection prompt
  accepts ranges and `^` exclusions (`1-10 15`, `^5-8 ^2`). `pacman -Sg
  <group>` lists members; the full group list lives at archlinux.org/groups.
  [7.1.0.r9.g54d9411-4 | 2026-12-19 | wiki/Pacman#Installing package groups]
- Repo touchpoint: `bootstrap.sh` installs the `base-devel` group as a
  bootstrap prerequisite (`BASE_PACKAGES=(base-devel git curl jq gum
  networkmanager stow)`); presence checks sample a few of its tools instead
  of the group name. [repo bootstrap.sh:34,50,117]

## Repo touchpoints

- `bootstrap.sh:144` and `lib/packages.sh:297` run `sudo pacman -S --needed`
  for official packages; `lib/kernel.sh` installs kernels through the same
  official/AUR split.
- Database locking during these runs: see `pacman-database.md`.
