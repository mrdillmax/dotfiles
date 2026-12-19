# Arch Linux install guide

This guide takes you from a blank disk to the desktop this repository
provides: first Arch Linux, then the dotfiles, installed through the
installer's menu. It assumes a UEFI system with GRUB; the dotfiles themselves
are bootloader-neutral.

For how the installer adapts to your machine (GPU and host profiles) and how to
keep the system updated and recoverable, see [concepts.md](concepts.md).

## Before you begin

You need:

- A computer you can wipe — the installation erases the disk you choose.
- A USB drive big enough for the Arch installation image (a few gigabytes).
- An internet connection; wired is simplest.
- Enough free disk space for Arch Linux and its packages — several tens of
  gigabytes.
- The official [Arch installation guide](https://wiki.archlinux.org/title/Installation_guide)
  open in another window or on another device. It walks you through every
  step; this guide only adds the choices this repository recommends.

## 1. Install Arch Linux

Boot the computer from the Arch USB stick and follow the official
installation guide. When it asks, choose:

- UEFI boot with a GPT partition table
- btrfs or ext4 for the root partition
- A swap file, or zram — this repository ships an optional zram preset
  (see [system.md](system.md))
- Locale `en_US.UTF-8`, optionally `uk_UA.UTF-8`
- A regular user in the `wheel` group (administrative rights)
- NetworkManager for networking — the installer configures it for DNS
- GRUB as the bootloader, `linux-lts` as the fallback kernel

GRUB is the bootloader: the program that starts Linux. `linux-lts` is a
conservative kernel that works on any 64-bit Intel or AMD processor.

After the first boot, log in as your user and update the system. This also
installs git, which the next step needs:

```bash
sudo pacman -Syu --needed git base-devel
```

`pacman` is Arch's package manager; `-Syu` updates every installed package.
`base-devel` is the group of tools for building software from source.

## 2. Get the repository and run the bootstrap

Clone the repository and start the bootstrap script:

```bash
git clone https://github.com/<user>/dotfiles ~/Projects/dotfiles
cd ~/Projects/dotfiles
./bootstrap.sh
```

Replace `<user>` with the GitHub account that owns the repository.

The bootstrap script installs the tools the installer needs (base-devel, git,
curl, jq, gum, networkmanager, and stow), builds `yay-bin` (the AUR package that
provides the `yay` command) if you don't have an AUR helper yet, and then
opens the installer menu. It asks before it installs packages or builds the
AUR helper. An AUR helper installs packages from the Arch User Repository
(AUR), the community package collection.

## 3. First-time setup

The bootstrap opens the installer menu; on an existing system, run
`./install.sh`. Choose **First-time setup**. It runs four steps: the first two
ask what to install, the last two apply the base of the system without
per-file confirmation.

1. **Packages** — choose categories and applications from the catalog
   (270+ packages in 20 categories). Before this step, the setup enables the
   [multilib] repository if it isn't enabled yet; it holds the 32-bit packages
   that games and some apps need.
2. **Configuration files** — link the dotfiles into your home directory and
   enable the user services they need.
3. **System configuration** — system-wide files under /etc: DNS (Pi-hole +
   unbound), zram, services, firewall, and the GRUB/mkinitcpio boot files for
   NVIDIA/hybrid GPUs. Needs your sudo password. The files are applied without
   per-file confirmation (every replacement is backed up); the `mitigations=off`
   kernel option stays an explicit choice. See [system.md](system.md).
4. **Kernel** — install the kernel matching your CPU's x86-64 level (xanmod
   from level v2 up) and regenerate the initramfs and GRUB. Nothing is
   removed; the running kernel stays as a fallback.

The installer backs up every file it replaces under `~/.dotfiles-backup/`
before it changes.

## 4. Start the desktop

Reboot, or log out and log back in, then log in as your user. Fish is set as
the login shell automatically, so the Hyprland desktop starts on its own.

If the desktop doesn't start, run:

```bash
uwsm start hyprland-uwsm.desktop
```

## 5. Finish the setup

1. Detect your monitors: control center (Super + Space) → **Configuration** →
   **Monitor layout**. The entry saves the layout to
   `hosts/<host>/monitors.conf.sh` in the repository and applies it to
   `~/.config/hypr/monitors.lua`.
2. Install the fish prompt plugins:

   ```bash
   fish -c 'fisher update'
   ```

3. Set the wallpaper and colours: control center (Super + Space) → **Style**.
   **Wallpaper** records the image, builds the colour scheme from it with
   matugen and applies it across the desktop. **Theme mode** and **Color
   scheme** change how that scheme is built.

## Verify

Menu → **Maintenance** → **Doctor** runs a read-only health check. If you
configured DNS, **Maintenance** → **DNS check** verifies the resolver chain:
resolv.conf (the file that lists your DNS servers) → Pi-hole → unbound. From
a terminal, the same checks are `./scripts/doctor.sh` and
`./scripts/dns-check.sh`.

## Troubleshooting

**The desktop doesn't start after login.** Run `uwsm start
hyprland-uwsm.desktop`. Then check that fish is your login shell: `echo
$SHELL` should print `/usr/bin/fish`.

**Waybar doesn't start.** Check that the waybar module is installed and that
`~/.config/waybar/config.jsonc` exists. Run `waybar` in a terminal to see the
error output.

**No sound.** Check that `pipewire-pulse` and `pavucontrol` are installed
(menu → **1. Packages** → Audio), then run `pavucontrol` and set the default
device.

**The GPU profile is wrong.** Choose **Profile** in the menu and select it
again. The installer rewrites `~/.config/uwsm/env` and
`~/.config/uwsm/env-hyprland`, which carry the GPU variables.

**Packages are missing.** Choose **1. Packages** in the menu and select the
category. The full list is in `packages/catalog.tsv`.

## Uninstall

Menu → **Maintenance**:

- **Remove modules** — uninstall chosen modules, optionally with their
  packages.
- **Uninstall all** — remove every installed file and restore the originals.
- **Restore** — put a single backed-up file back without uninstalling
  anything.
