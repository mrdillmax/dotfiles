# GPU drivers and the repo's GPU profiles

How the repo detects and configures GPUs, and which driver packages the
catalog offers.

Verified 2026-12-19 against mesa 1:26.3.2-1, nvidia-open 620.85.02-4
(extra), nvidia-580xx-dkms 580.196.11-1 (AUR, installed), hyprland
0.57.2-5. The wiki page `NVIDIA` was NOT fetched 2026-12-19 (rate limit);
variant semantics below come from package descriptions and the sync DB —
re-verify against the wiki when possible.

## Detection and profiles

- `detect_gpu_profile` (lib/monitors.sh:39-67): `systemd-detect-virt`
  inside a VM → `vm`; otherwise scan `lspci -nn` for VGA/3D/Display
  controllers — nvidia + amd/intel → `hybrid`; nvidia → `nvidia`; amd →
  `amd`; intel → `intel`; nothing detected → `software`.
- `profiles/gpu/<profile>/env` exports the render stack per profile:
  nvidia/hybrid set `LIBVA_DRIVER_NAME=nvidia`, `GBM_BACKEND=nvidia-drm`,
  `__GLX_VENDOR_LIBRARY_NAME=nvidia`, `NVD_BACKEND=direct`; amd uses
  `LIBVA_DRIVER_NAME=radeonsi`; intel uses `iHD` (older hardware:
  `i965`); vm sets none (virtio-gpu); software sets
  `LIBGL_ALWAYS_SOFTWARE=1` (llvmpipe, debugging only).
  [repo profiles/gpu/*/env; lib/monitors.sh:39-67]
- User-facing gap recorded: the six profiles and the detection logic are
  undocumented for humans (see the user-doc task at
  .tasks/unverified/178-user-doc-gaps-arch-wiki-audit.md).

## NVIDIA variants (what the catalog offers)

- The sync DB (extra, 2026-12-19) carries the 620 branch with open kernel
  modules: `nvidia-open` 620.85.02-4, `nvidia-open-dkms`,
  `nvidia-open-lts`, `nvidia-utils`. [620.85.02-4 | 2026-12-19 | pacman -Sl extra]
- The host runs `nvidia-580xx-dkms` 580.196.11-1 — the 580 branch, which
  is NOT in the sync DB (`pacman -Si nvidia-580xx-dkms`: not found); it
  installs through the AUR path (see `aur-yay.md`).
  [580.196.11-1 | 2026-12-19 | pacman -Q; pacman -Si]
- Catalog offers both families side by side, all `default=no`, gpu column
  `nvidia,hybrid`: `nvidia-580xx-dkms` ("module sources (580xx)"),
  `nvidia-open` ("open kernel modules for the current kernel"),
  `nvidia-open-dkms` ("for any kernel"), `nvidia-open-lts` ("for
  linux-lts"). [repo packages/catalog.tsv:233-238]
- The repo's kernels are `linux-lts` and xanmod builds (selected by CPU
  microarchitecture level, not stock `linux`), so a `-dkms` module build
  matches any of them. [repo lib/kernel.sh:1-13; catalog descriptions]

## Mesa, Vulkan, and the mandatory GPU stack

- `mesa` provides `opengl-driver`, `mesa-libgl`, `libva-driver`;
  Hyprland hard-depends on `mesa` and the virtual `opengl-driver`, so a
  GPU stack is mandatory even on nvidia profiles.
  [1:26.3.2-1 | 2026-12-19 | pacman -Si mesa; pacman -Qi hyprland]
- `nvidia-utils` (extra) provides `vulkan-driver`, `opengl-driver`,
  `nvidia-libgl` — the proprietary counterpart of mesa's provides (see
  `pacman-conflicts.md`). [620.85.02-1 | 2026-12-19 | pacman -Si nvidia-utils]
- 32-bit Vulkan for games (needs multilib, see `multilib.md`):
  `vulkan-intel`, `vulkan-radeon` and their `lib32-*` counterparts, plus
  `lib32-mesa` ("32-bit Mesa drivers for Steam") — all `default=no`.
  [repo packages/catalog.tsv:222,225-226,243-244]
- Cross-ref: gamescope EGL vendor pin in `../tool-docs/gamescope.md:41-42`.
