# pacman conflicts, provides, and file collisions

Arch-level pacman semantics for conflicting/providing packages and file
collisions, summarized for this repo. man pacman(8); wiki `Pacman`.

Verified 2026-12-19 against pacman 7.1.0.r9.g54d9411-4.

## Virtual packages (provides)

- A virtual package names a capability that real packages `provide`;
  dependents can require the virtual name instead of committing to a
  specific package, and it becomes installed when a provider is.
  [7.1.0.r9.g54d9411-4 | 2026-12-19 | wiki/Pacman#Virtual packages]
- Concrete providers on this host: `mesa` provides `opengl-driver`,
  `mesa-libgl`, `libva-driver`, `libva-mesa-driver`; `nvidia-utils` (extra)
  provides `vulkan-driver`, `opengl-driver`, `nvidia-libgl`; `lib32-mesa`
  provides `lib32-opengl-driver` and friends. Hyprland depends on the
  virtual `opengl-driver`, so mesa or an NVIDIA stack satisfies it.
  [2026-12-19 | pacman -Si mesa nvidia-utils lib32-mesa; pacman -Qi hyprland]

## Conflicting packages

- During a transaction pacman removes packages that conflict with the
  targets or are to-be-replaced by them.
  [7.1.0.r9.g54d9411-4 | 2026-12-19 | wiki/Pacman#What happens during package install/upgrade/removal]
- Repo: the NVIDIA stacks are mutually exclusive. The catalog offers
  `nvidia-580xx-dkms` (580 branch, AUR) and `nvidia-open{,-dkms,-lts}`
  (620 branch, extra) side by side — all `default=no`, gpu column
  `nvidia,hybrid`; a host installs exactly one family.
  [repo packages/catalog.tsv:233-238; pacman -Sl extra 2026-12-19]
- A pacman exit caused by a conflict is non-fatal for the installer: it
  warns "pacman did not finish (conflict or declined); continuing" and moves
  to the AUR batch. [repo lib/packages.sh:298]

## File collisions

- "Failed to commit transaction (conflicting files)" means a package wants
  to write a file another package owns; the wiki has a per-error recovery
  section (identify the owner, decide, re-run).
  [7.1.0.r9.g54d9411-4 | 2026-12-19 | wiki/Pacman#"Failed to commit transaction (conflicting files)" error]
- Corrupted, empty, or missing `/var/lib/pacman/local/<pkg>/files` metadata
  causes "file exists in filesystem" errors; the documented fix is
  `pacman -S --overwrite <glob> <package>` for the affected package only.
  [7.1.0.r9.g54d9411-4 | 2026-12-19 | wiki/Pacman]
