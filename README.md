# dotfiles

A complete desktop environment for Arch Linux: Hyprland, waybar, rofi, fish,
and the installer that sets it all up. For desktops and laptops.

**Dotfiles** are the configuration files that tell Linux programs how to look
and behave. This repository collects them in one place; the installer links
them into your home directory (`~`) and installs the programs they configure.

- **Compositor:** Hyprland — the program that draws windows and handles input.
  Windows tile automatically: they fill the screen in a layout you move
  between with the keyboard.
- **Session:** uwsm — starts the desktop and passes it the right environment
- **Shell:** fish, **Terminal:** kitty
- **Bar / launcher / notifications:** waybar, rofi, dunst
- **Browser:** Firefox
- **Theme:** Inter + JetBrainsMono Nerd Font; colours are generated from your
  wallpaper with matugen
- **Packages:** 270+ in 20 categories, chosen during installation
  (`packages/catalog.tsv`)

[README українською](README.uk.md) · [Arch install guide](docs/arch-install.md)

<!-- screenshot: Hyprland session showing waybar, rofi launcher, and a few windows -->

## What you get

A desktop you can drive from the keyboard:

- Tiling windows with workspaces (virtual desktops) and split layouts. Apps
  that don't tile well get a float mode: the window leaves the layout and
  moves freely.
- A waybar bar with workspaces, media controls, network, battery, and system
  status.
- rofi menus: an app launcher, a command runner, and a control center for the
  settings in this repository.
- fish shell with the tide prompt theme, kitty terminal, Firefox, dolphin
  file manager, btop system monitor.
- Clipboard history (cliphist) and a secondary clipboard buffer, screenshots
  (grim + swappy), a colour picker, a calculator, and a screen recorder.
- Optional extras: Pi-hole DNS, Syncthing, a UFW firewall, and game tools
  (Steam, MangoHud, gamescope).

## Before you begin

You need:

- A computer running Arch Linux, or a fresh machine — see the
  [Arch install guide](docs/arch-install.md) to start from nothing.
- An internet connection: the installer downloads packages.

Everything after that runs from the installer's menu — you don't need to know
bash.

## Quick start

On a fresh machine, clone the repository and run the bootstrap script. It
installs the tools the installer needs and then opens the installer menu:

```bash
git clone https://github.com/mrdillmax/dotfiles ~/Projects/dotfiles
cd ~/Projects/dotfiles
./bootstrap.sh
```

On an existing system, open the menu directly. Start with a dry run — it
prints every action without changing anything:

```bash
./install.sh --dry-run
./install.sh
```

In the menu, choose **First-time setup**. It walks through four steps: the
first two ask what to install (packages, configuration files), the last two
apply the base of the system without per-file confirmation (system settings,
kernel). The installer backs up every replaced file under
`~/.dotfiles-backup/` before it changes.

When the setup finishes, reboot and log in as your user. Fish is set as the
login shell automatically, so the Hyprland desktop starts on its own.

Then set up the fish prompt:

```bash
fish -c 'fisher update'
```

## Daily use

The **Super** key (⊞, the Windows key) is the main modifier. The full list of
keybindings is in the cheatsheet: **Super + Shift + K**. The most used:

| Action | Keys |
|--------|------|
| Launch an application | Super + R |
| Control center | Super + Space |
| Terminal | Super + T |
| Files | Super + E |
| Close window | Super + Q |
| Clipboard history | Super + V |
| Copy selection to secondary buffer | Super + Ctrl + C |
| Paste secondary buffer | Super + Ctrl + V |
| Screenshot area | Super + S |
| Screenshot and edit | Super + Shift + S |
| Lock screen | Super + L |
| Power menu | Super + Escape |
| Workspace 1–10 | Super + 1…0 |
| Move window to workspace | Super + Shift + 1…0 |
| Focus window by direction | Super + arrow |
| Move / resize window | Super + left-drag / right-drag |
| Volume and brightness | dedicated media keys |

## Change things later

Everything runs from the menu (`./install.sh`). The main entries:

- **Profile** — host (desktop or laptop) and GPU profile (nvidia, amd, intel,
  hybrid, vm, software).
- **Settings** — daily settings live in the rofi control center (Super +
  Space), not in the installer menu: monitor layout (Configuration → Monitor
  layout), mouse and touchpad, cursor, wallpaper and theme, autostart, idle
  behavior, lid switch (laptop only), game mode, monitor profiles, keybind
  cheatsheet.
- **1. Packages** — choose categories and applications.
- **2. Configuration files** — link the dotfiles again after you change them
  in the repository.
- **3. System configuration** — system-wide files under /etc (DNS, zram,
  services, firewall, GRUB/mkinitcpio boot files). Needs sudo; the files are
  applied without per-file confirmation and every replacement is backed up.
  `mitigations=off` is the one explicit kernel choice (the services step
  separately asks which daemons to enable). See [docs/system.md](docs/system.md).
- **4. Kernel** — detect your CPU level and install a matching kernel.
- **Maintenance** — health check (doctor), DNS check, restore a backup,
  remove installed modules, uninstall everything, sync live changes back to
  the repository, install the git pre-commit hook.

## FAQ

**Can I use this on a laptop?**

Yes. Choose the `laptop` host under **Profile** in the menu. It adds lid
handling and battery warnings.

**Does it work without internet?**

The installer needs pacman and AUR access to install packages. AUR (the Arch
User Repository) is a community package collection. The configuration files
themselves live in this repository. Most features work offline afterwards.

**How do I switch back to another shell?**

Run `chsh -s /bin/bash` (or `/bin/zsh`). The fish configuration lives only in
`~/.config/fish/` and `~/.local/share/fish/`.

**Is it safe to run with sudo?**

Only the /etc files need sudo (menu → **3. System configuration**). The
installer backs up every replaced file under `~/.dotfiles-backup/<timestamp>/`,
validates each file after install and puts the previous one back on failure;
the files are applied without per-file confirmation. Adding the
`mitigations=off` kernel option (it disables CPU vulnerability mitigations:
performance versus security) is an explicit choice, never defaulted. The
installer enables and starts only the services you select. The boot
configuration (GRUB, initramfs) is regenerated when the GRUB or mkinitcpio
files are installed, and after the kernel step installs a new kernel.

## Repository structure

```
install.sh            installer: interactive menu, plus --dry-run
bootstrap.sh          fresh-machine prerequisites, then the installer
Makefile              developer targets: lint, test, check, audit, doctor
lib/                  shared installer functions
modules/<name>/       one module each: module.conf + config files
hosts/<host>/         per-host: monitors, input, appearance, environment
profiles/gpu/         GPU profile templates (nvidia, amd, …)
system/               opt-in /etc files (menu → System configuration)
packages/catalog.tsv  the package catalog
scripts/              maintenance scripts: doctor, sync, dns-check, …
hooks/                git pre-commit hook (install: make hooks)
migrations/           version-upgrade scripts
tests/                shell test suite
assets/               cursor themes, artwork
```

## Links

- [Arch install guide](docs/arch-install.md) — from a blank disk to this desktop
- [Module reference](docs/modules.md) — what each module contains
- [System configuration](docs/system.md) — the optional /etc files
- [Concepts](docs/concepts.md) — GPU profiles, host profiles, updates, backups
- [Architecture](docs/architecture.md) — how the pieces fit, and the make targets
- [Authoring and mechanics](docs/authoring.md) — add modules, tests, migrations; repo mechanics
- [Third-party licenses](THIRD_PARTY.md)

MIT License. See [LICENSE](LICENSE).
