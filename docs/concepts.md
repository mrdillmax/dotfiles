# Concepts

This page explains four things the install walkthrough does not cover: how the
installer picks your GPU profile, how host profiles tailor the install, how to
keep the system updated, and how backups let you recover files. The install
steps are in [arch-install.md](arch-install.md); the `/etc` layer is in
[system.md](system.md).

## GPU profiles

The installer picks a GPU profile to choose the render stack and the driver
packages it offers. `detect_gpu_profile` (in `lib/monitors.sh`) works it out:
`systemd-detect-virt` inside a virtual machine gives `vm`; otherwise it scans
`lspci` for VGA, 3D and display controllers. The **Profile** menu entry (or the
`GPU_PROFILE` environment variable) overrides the result.

The six profiles, and what `profiles/gpu/<profile>/env` exports:

| Profile | Picked when | Render stack |
|---------|-------------|--------------|
| `nvidia` | one NVIDIA GPU | proprietary NVIDIA backend |
| `hybrid` | NVIDIA plus an AMD or Intel iGPU | iGPU renders, NVIDIA on demand (PRIME offload) |
| `amd` | one AMD GPU | Mesa (radeonsi) |
| `intel` | one Intel GPU | Mesa (iHD) |
| `vm` | running inside a VM | virtio-gpu, no vendor variables |
| `software` | nothing detected | llvmpipe software rendering (debugging only) |

The profile also gates what you are offered. The GRUB/mkinitcpio boot files and
the WinTux theme install only for `nvidia` and `hybrid` (see [system.md](system.md)),
and catalog packages with a `gpu` column — the NVIDIA drivers, `nvtop` — appear
only on the matching profiles.

### Choosing an NVIDIA driver

The Drivers category offers two NVIDIA families. Both are opt-in and only shown
on the `nvidia` and `hybrid` profiles:

- `nvidia-open`, `nvidia-open-dkms`, `nvidia-open-lts` come from the official
  repositories (extra) and use the open kernel modules. The open modules need a
  Turing (RTX 20xx / GTX 1650) or newer GPU.
- `nvidia-580xx-*`, and the older `nvidia-470xx-dkms`, `nvidia-390xx-dkms` and
  `nvidia-340xx-dkms`, come from the Arch User Repository (AUR) and use the
  proprietary kernel modules. They are for GPUs the open modules no longer
  support — Maxwell, Pascal and Volta (GTX 10xx and older).

This repository installs `linux-lts` or a xanmod kernel (chosen by CPU level),
not the stock `linux`, so prefer a `-dkms` package: it builds the module against
whichever kernel you boot. `nvidia-open-lts` targets `linux-lts`, while
`nvidia-open` targets the stock kernel. Packages that are not in the official
repositories install through an AUR helper (`yay` or `paru`); the `aur` column
in `packages/catalog.tsv` marks them.

## Host profiles

A host profile tailors the install to the kind of machine you are on.
`detect_host_type` (in `lib/monitors.sh`) works it out: a battery under
`/sys/class/power_supply/BAT*` or a laptop-class chassis type gives `laptop`,
anything else gives `desktop`. The `HOST_NAME` environment variable overrides
the result. Only `hosts/desktop` and `hosts/laptop` exist; the installer stops
on any other name.

Each `hosts/<host>/` directory holds the per-machine files, layered over the
defaults the installer sets:

| File | What it sets |
|------|--------------|
| `appearance.conf`, `control-center.conf` | fonts, icons, theme and the control-center keybind |
| `input.lua` | the Hyprland input and gesture config (`~/.config/hypr/input.lua`) |
| `env-hyprland` | Hyprland-only variables, appended to `~/.config/uwsm/env-hyprland` |
| `monitors.conf.sh` | the saved monitor layout (written by the control center) |
| `cursor.conf`, `monitor-profiles.conf` | cursor theme and dock/external-display profiles |

The catalog follows the same split. A package row marked `host=laptop`
(brightness control, power profiles) is offered only on a laptop; `host=any`
rows appear everywhere. The base configuration applies to every machine, and the
host profile adjusts it.

## Updating the system

Arch is a rolling release. Update with `sudo pacman -Syu`; never run a bare
`-Sy`, which can leave a partial upgrade. Before upgrading, check the
[Arch Linux news](https://archlinux.org/news/) for updates that need manual
action. The `informant` package, installed by default, enforces this: its pacman
hook holds upgrades until you have read the news since your last update.

Two indicators keep update state visible:

- The waybar update badge (`waybar-update.sh`) combines the pacman, AUR and
  dotfiles-behind counts. A daily timer refreshes it, and clicking it opens one
  terminal that pulls the repository and updates the system.
- The control center's update check (`dotfiles-update-check.sh`) reports whether
  your installed dotfiles are behind GitHub. It is read-only.

System upgrades stay manual: run `pacman -Syu` and your AUR helper yourself.

## Backup and restore

The installer backs up every file it replaces under
`~/.dotfiles-backup/<timestamp>/`, mirroring the original path. A home file
`~/.config/hypr/x` lands at `~/.dotfiles-backup/<timestamp>/.config/hypr/x`, and
an `/etc` file `/etc/foo` lands at `.../<timestamp>/etc/foo`. Each backup
directory holds a `manifest.tsv`: a `target<TAB>backup` header line, then one
row per replaced file — its live path, a tab, then the backup copy's path.

Menu → **Maintenance** → **Restore** lists the backups (date, file count,
modules); **List backups** picks from them, or **Restore one** asks for a date.
The restore shows a diff and asks before writing, and it backs up the current
state first, so a restore is itself reversible.

The restore menu covers files under your home directory. It deliberately skips
system files under `/etc` and `/usr/local` — those need a separate, deliberate
step, and the menu tells you to restore them manually. To recover a single
`/etc` file, copy it back from the mirrored backup path:

```bash
sudo cp ~/.dotfiles-backup/TIMESTAMP/etc/FILE /etc/FILE
```

Replace `TIMESTAMP` with the backup directory name and `FILE` with the path
under `/etc`. The manifest shows which backup holds the version you want.
