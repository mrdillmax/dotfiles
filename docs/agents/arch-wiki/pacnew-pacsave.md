# .pacnew and .pacsave handling

How pacman leaves new default config files next to modified ones, and how
this repo deals with them.

Verified 2026-12-19 against pacman 7.1.0.r9.g54d9411-4 and pacman-contrib
1.13.1-1. The dedicated wiki page `Pacman/Pacnew and Pacsave` was NOT
fetched 2026-12-19 (rate limit); mechanism below comes from wiki/Pacman
(fetched) — re-verify against that page when possible.

## How pacman creates them

- On upgrade, pacman removes the old version of a package but keeps files
  marked as configuration in the package when they were locally modified;
  it then unpacks the new version, and any new file that would overwrite a
  kept, modified config is stored alongside as `<file>.pacnew`.
  [7.1.0.r9.g54d9411-4 | 2026-12-19 | wiki/Pacman#What happens during package install/upgrade/removal]
- Removal follows the same rule in reverse: modified config files of a
  removed package are kept as `<file>.pacsave`.
  [7.1.0.r9.g54d9411-4 | 2026-12-19 | wiki/Pacman#What happens during package install/upgrade/removal]

## Reviewing and merging

- `pacdiff` (from pacman-contrib, installed: 1.13.1-1) finds `.pacnew` /
  `.pacsave` files and offers interactive merge tools.
  [1.13.1-1 | 2026-12-19 | pacman -Q pacman-contrib; command -v pacdiff]
- After a big `-Syu`, run `pacdiff` and merge: an untouched `.pacnew` means
  the new package defaults are NOT applied to the live config.

## Repo touchpoints

- The backup manifest skips `*.pacnew` and `*.pacsave` (together with
  secrets and dotfiles-adjacent noise), so restore never resurrects them.
  [repo lib/secrets.sh (is_forbidden_path)]
- `.gitignore` excludes `*.pacnew`, `*.pacsave` from the repo tree.
  [repo .gitignore (*.pacnew, *.pacsave)]
- The installer rewrites `/etc/pacman.conf` itself (uncomments
  `[multilib]`, ensures `Color`) from the repo preset `system/pacman/
  pacman.conf.preset`; a `.pacnew` of pacman.conf after a pacman upgrade
  must be merged by hand against that preset.
  [repo lib/system.sh:58,244-253; system/pacman/pacman.conf.preset]
- User-facing gap recorded: no human doc walks through resolving `.pacnew`
  after upgrades (see the user-doc task at
  .tasks/unverified/178-user-doc-gaps-arch-wiki-audit.md).
