# multilib repository and lib32 packages

What multilib is, why this setup needs it, and how the repo enables it.

Verified 2026-12-19 against pacman 7.1.0.r9.g54d9411-4, the host's
`/etc/pacman.conf`, and man pacman.conf(5). The wiki page
`Official repositories#multilib` was NOT fetched 2026-12-19 (rate limit);
re-verify there when possible.

## What multilib is

- The `multilib` repository carries 32-bit builds (`lib32-*` packages) of
  x86_64 software. It is commented out in a fresh `/etc/pacman.conf`;
  enabling it means uncommenting the `[multilib]` section header (the
  section body carries `Include = /etc/pacman.d/mirrorlist`).
  [7.1.0.r9.g54d9411-4 | 2026-12-19 | /etc/pacman.conf:94-95; man pacman.conf(5)]
- `lib32-*` packages mirror 64-bit ones package-for-package: `lib32-mesa`
  depends on `mesa` and provides `lib32-opengl-driver` etc., so the 32-bit
  stack stays version-aligned with the 64-bit one.
  [1:26.3.2-1 | 2026-12-19 | pacman -Si lib32-mesa]

## Why this setup needs it

- 32-bit applications (Steam/Proton games, some proprietary binaries) need
  the `lib32-*` counterparts of the libraries they link against. On a fresh
  machine with `[multilib]` commented out, every `lib32-*` install fails
  with "target not found". [repo lib/install.sh:705-706 comment]

## Repo behavior

- The installer uncomments `[multilib]` in `/etc/pacman.conf` with awk
  (handles both the already-enabled and the commented form, then ensures
  `Color`), gated on a sudo stage: "Repositories — enable [multilib] and
  refresh the package database?", run before the package picker.
  [repo lib/system.sh:244-253; lib/install.sh:705-716]
- Catalog `lib32-*` usage: `lib32-pipewire` (audio, default yes);
  `lib32-gamemode`, `lib32-harfbuzz`, `lib32-libxcomposite`,
  `lib32-mangohud` (games, default yes); `lib32-mesa` ("32-bit Mesa drivers
  for Steam", default no); `lib32-nvidia-580xx-utils`,
  `lib32-opencl-nvidia-580xx` (gpu nvidia,hybrid, default no — AUR, see
  `aur-yay.md`); `lib32-vulkan-intel`, `lib32-vulkan-radeon` (default no).
  [repo packages/catalog.tsv:154,183-186,222-226]
