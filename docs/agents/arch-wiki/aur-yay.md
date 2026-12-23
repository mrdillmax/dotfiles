# AUR and yay

What the AUR is, the repo's install path for AUR packages, and which
catalog packages are AUR.

Verified 2026-12-19 against yay 13.1.0-1 and wiki/Arch_User_Repository
(fetched). Helper flags and the GPG workaround: `pacman-keyring.md` and
`../tool-docs/misc-tools.md:156-177`.

## What the AUR is

- The Arch User Repository is a community-driven repository of package
  descriptions (PKGBUILDs) that are compiled from source with `makepkg`
  and installed via pacman; it is not an official repository.
  [7.1.0.r9.g54d9411-4 | 2026-12-19 | wiki/Arch_User_Repository]
- Wiki warning: AUR packages are user-produced content; PKGBUILDs are
  completely unofficial and not thoroughly vetted — any use is at your own
  risk (read the PKGBUILD before building).
  [same]
- AUR helpers (yay, paru) are unsupported by definition.
  [7.1.0.r9.g54d9411-4 | 2026-12-19 | wiki/Arch_User_Repository]

## How this repo installs AUR packages

- Runtime split, no static list: names present in `pacman -Slq` go through
  `sudo pacman -S --needed`; everything else goes to the first available
  helper — yay preferred, paru fallback; no helper → warn and print the
  manual install list. [repo lib/packages.sh:286-318;
  ../tool-docs/misc-tools.md:158-162]
- yay is invoked with `AUR_GPG_FLAGS` (keyserver workaround, see
  `pacman-keyring.md`); paru runs plain `-S --needed`.
  [repo lib/packages.sh:301-307]
- `bootstrap.sh` offers to build `yay-bin` from the AUR as the invoking
  user (`git clone --depth=1` + `makepkg -si --noconfirm`, never as root)
  when neither helper exists; `--no-aur` skips the step.
  [repo bootstrap.sh:166-196; ../tool-docs/misc-tools.md:171-175]

## Which catalog packages are AUR

- The catalog has no AUR column; only `hyprsysteminfo` marks "(AUR)" in
  its description text. [repo packages/catalog.tsv:280]
- Measured 2026-12-19: 58 of 278 catalog names are absent from
  `pacman -Slq` (AUR or custom-built), including `nvidia-580xx-dkms`,
  `nvidia-580xx-utils`, `opencl-nvidia-580xx`, the `lib32-nvidia-580xx-*`
  pair, `pi-hole-core`/`pi-hole-ftl-bin`/`pi-hole-web`, `vmtouch`,
  `spicetify-cli`, `qt5ct-kde`, `qt6ct-kde`, `wl-clip-persist-git`,
  `grimblast-git`, and the `*-bin` Electron apps.
  [repo packages/catalog.tsv; pacman -Slq 2026-12-19]
- The GPU stack consequence: nvidia-profile hosts pull the 580 branch from
  the AUR (see `gpu-drivers.md`).
- User-facing gap recorded: a human cannot tell from docs which packages
  need yay or a PKGBUILD review (see the user-doc task at
  .tasks/unverified/178-user-doc-gaps-arch-wiki-audit.md).
