# pacman keyring and package signatures

How pacman trusts packages, and the repo's GPG workaround for AUR builds.

Verified 2026-12-19 against archlinux-keyring 20261204-1 and yay 13.1.0-1.
A dedicated pacman-key wiki page was not located/fetched 2026-12-19;
`man pacman-key(8)` (installed) and repo code are the sources here.

## How pacman verifies packages

- pacman verifies package signatures against a local keyring managed by
  `pacman-key`; the `archlinux-keyring` package ships Arch's trusted key
  set and is kept current through normal upgrades.
  [20261204-1 | 2026-12-19 | man pacman-key(8); pacman -Q archlinux-keyring]
- An out-of-date `archlinux-keyring` makes pacman fail to verify
  signatures — signature errors can therefore be a symptom of a stale
  system, not a tampered package; the documented fix is to upgrade the
  keyring/system regularly.
  [7.1.0.r9.g54d9411-4 | 2026-12-19 | wiki/Pacman#"Failed to commit transaction (invalid or corrupted package)" error]

## AUR builds import maintainer keys via gpg

- AUR PKGBUILDs declare `validpgpkeys`; the helper's build step imports
  them through gpg from gpg's default keyserver. yay 13 accepts
  `--pgpfetch` but never reads it, and some kernel-build signing keys are
  not served by the default keyserver.
  [13.1.0-1 | 2026-12-19 | repo lib/common.sh:71-77; ../tool-docs/misc-tools.md:163-170]
- Repo fix: `AUR_GPG_FLAGS=(--gpgflags "--keyserver hkps://keyserver.ubuntu.com
  --keyserver hkps://pgp.surf.nl")`, passed to yay only; paru is invoked
  plain. The import happens once; later installs reuse the gpg keyring.
  [repo lib/common.sh:76; lib/packages.sh:301-307]
- `bootstrap.sh` builds `yay-bin` from the AUR as the invoking user
  (`git clone` + `makepkg -si`, never as root) when neither paru nor yay
  exists — the first GPG imports happen there; `--no-aur` skips the step.
  [repo bootstrap.sh:166-196; ../tool-docs/misc-tools.md:171-175]
