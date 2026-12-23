# Tool inventory

Every external tool this repo configures, invokes, or ships as a package.
Purpose: one place that answers "what tool is this, where is its config,
how do I configure it, where is its documentation".

Verified 2026-12-13 against the host: `pacman -Q`, `<tool> --version`,
`command -v`, and grep over `modules/`, `lib/`, `install.sh`,
`packages/catalog.tsv` (283 lines). The pactl/wpctl row was
re-verified 2026-12-17 with `pacman -Qo` (task 147); the app/theming
rows below were re-verified 2026-12-17 with `pacman -Q` (task 148:
firefox 162.0.1-2, xdg-desktop-portal 1.22.2-1, vesktop palette
attribution fixed); the screenshot/clipboard/storage/input/helper/misc
rows were re-verified 2026-12-18 with `pacman -Q` (task 149: udisks2
2.12.1-1 and kconfig 6.33.0-1 drift fixed, udisksctl "disk scripts"
label corrected — no callers).

## Tiers and doc files

- **Tier 1 — configured by the repo**: the repo renders or ships config
  for the tool. Gets a full reference file in this directory.
- **Tier 2 — invoked by repo scripts/lib**: no repo config, but scripts
  depend on its CLI/API semantics. Gets a full reference file.
- **Tier 3 — catalog-only**: listed in `packages/catalog.tsv` for
  install, but no repo config and no script dependency. No doc file;
  configure via the tool's own man page / upstream docs. One line each
  below.

Stamp format for every doc file (see `INDEX.md`): tool version + date +
exact source per fact. Versions below are the installed ones
(`pacman -Q` = package version, otherwise upstream `--version`).

## Tier 1 — configured by the repo

| Tool | Version | Repo config | How it is configured |
|---|---|---|---|
| Hyprland (+ hyprctl) | 0.57.2-4 | `modules/hypr/.config/hypr/hyprland.lua`; fragments dofile'd from it: `hypr-float.lua`, `lid.lua`, `nightlight.lua`, `osd.lua`, `recorder.lua`, `emoji.lua`, `greeter.lua`, `control-center.lua.in`; plugin `modules/split-monitor-workspaces/plugin/` | Lua config; `hyprctl eval/repl/getoption` at runtime |
| waybar | 0.16.0-3 | `modules/waybar/.config/waybar/{config.jsonc,style.css}`; float profile `modules/hypr-float/.config/waybar/float.jsonc`; helper scripts `waybar-*.sh` | `config.jsonc` + CSS; autostart passes `-c`/`-s` explicitly |
| rofi | 2.1.2-1 | `modules/rofi/.config/rofi/{config,launcher,powermenu,control-center}.rasi` | rasi themes; invoked with `-theme`/`-theme-str` |
| dunst | 1.13.2-3 | no repo file; `dunstrc` rendered from `modules/matugen/templates/dunstrc` | matugen-generated `~/.config/dunst/dunstrc`; `dunstify`/`notify-send`/`dunstctl` |
| hyprlock | 0.9.8-1 | `modules/idle/.config/hypr/hyprlock.conf.in`; colors from `modules/matugen/templates/hyprlock.conf` | rendered conf |
| hypridle | 0.1.8-2 | `modules/idle/.config/hypr/hypridle.conf.in`; tuned by `idle-tune.sh`, dimmed by `idle-dim.sh` | rendered conf; started via `idle-tune.sh run` |
| hyprsunset | 0.4.0-3 | `modules/nightlight/.config/hypr/nightlight.lua` + `nightlight.sh` | Lua rule + script |
| uwsm | 0.27.3-1 | `modules/uwsm/{env.common,env-hyprland.common}` | env files; `uwsm app --` wraps autostart commands |
| kitty | 0.51.1-1 | `modules/kitty/.config/kitty/kitty.conf` | kitty.conf; colors via matugen template |
| fish | 4.9.3-1 | `modules/fish/.config/fish/{config.fish,conf.d/,fish_plugins}` | conf.d + fisher plugins (tide, rustup) |
| matugen | 4.2.0-1 | `modules/matugen/.config/matugen/config.toml.in` + `templates/*` (20 targets) | config.toml templates → rendered app configs |
| swayosd | 0.3.2-2 | `modules/osd/.config/swayosd/style.css`; service `swayosd-server.service`; `osd.lua` | style.css + systemd user service; see swayosd.md |
| wf-recorder | 0.6.0-3 | `modules/recorder/.local/bin/record.sh` + `recorder.lua` (keybind) | script + keybind; see wf-recorder.md |
| gamemode | 1.8.2-3 | `modules/gamemode/.local/bin/gamemode.sh` | script wrapping `gamemoded` |
| btop | 1.4.8-1 | `modules/apps/.config/btop/btop.conf.in` | rendered btop.conf; theme via matugen `btop.theme`; see btop.md |
| micro | 2.0.15-3 | `modules/apps/.config/micro/{settings.json,bindings.json}` | json config; colors via matugen `micro.micro`; see micro.md |
| dolphin | 26.12.0-1 | `modules/apps/.config/dolphinrc` | dolphinrc; see dolphin.md |
| fastfetch | 2.72.0-1 | `modules/apps/.config/fastfetch/config.jsonc.in` | rendered config.jsonc; colors via matugen; see fastfetch.md |
| mpv | 1:0.42.0-3 | `modules/apps/.config/mpv/mpv.conf` | mpv.conf; colors via matugen `mpv.conf`; see mpv.md |
| spicetify-cli | not installed on host | `modules/apps/.config/spicetify/{config-xpui.ini.in,Themes/Sleek/user.css}` | rendered xpui.ini; colors via matugen `spicetify.ini`; see spicetify.md |
| vesktop | 1.7.2-2 | `modules/apps/.config/vesktop/settings/settings.json` | settings.json; colors via matugen `midnight.css`/`system24.css` templates (`vesktop_midnight`, `vesktop_system24`); see vesktop.md |
| firefox | 162.0.1-2 | `modules/apps/.config/mozilla/firefox/@FIREFOX_PROFILE_DIR@/{user.js,chrome/*.css}` | user.js prefs + userContent/websites CSS; colors via matugen `firefox-colors.css`; see firefox.md |
| profile-sync-daemon (psd) | 1:8.0-1 | `modules/ram-cache/.config/psd/psd.conf` + `ramcache` script | psd.conf; managed by `ram-cache.conf`; see psd.md |
| GTK 3/4 | gtk3 1:3.24.52-2 | `modules/theming/.config/gtk-3.0/{gtk.css,settings.ini.in}`, `gtk-4.0/{gtk.css.in,settings.ini.in}` | rendered settings.ini + gtk.css (matugen `gtk.css`); see gtk-theming.md |
| fontconfig | 2:2.18.4-1 | `modules/theming/.config/fontconfig/fonts.conf.in` | rendered fonts.conf; see gtk-theming.md |
| xsettingsd | not installed on host | `modules/theming/.config/xsettingsd/xsettingsd.conf.in` | rendered conf; consumes cursor/Xresources; see gtk-theming.md |
| qt5ct-kde | 1.8-15 | `modules/theming/.config/qt5ct/qt5ct.conf.in` | rendered qt5ct.conf; palette = `Matugen.colors` (KDE format) via `color_scheme_path`, loaded by KColorScheme (shenanigans patch routes `*.colors` that way; vanilla qt5ct would fall back); plugin registers theme keys qt5ct+qt6ct, so the global `QT_QPA_PLATFORMTHEME=qt6ct` themes Qt5 too (tests/qt-theme.sh); `qt5ct/colors/matugen.conf` is a GUI dropdown entry only; see gtk-theming.md |
| qt6ct-kde | 0.11-8 | `modules/theming/.config/qt6ct/qt6ct.conf.in` | rendered qt6ct.conf; same dual-key registration (qt6ct+qt5ct); see gtk-theming.md |
| kdeglobals | (KDE config file) | `modules/theming/.config/kdeglobals.in` | rendered kdeglobals; consumed by KDE apps; see gtk-theming.md |
| xdg-desktop-portal | 1.22.2-1 (+gtk 1.15.3-2, +hyprland 1.5.0-3) | `modules/theming/.config/xdg-desktop-portal/portals.conf.in` | rendered portals.conf; see gtk-theming.md |
| GTK 2 | (gtk2) | `modules/theming/.gtkrc-2.0.in` | rendered .gtkrc-2.0; see gtk-theming.md |
| Xresources cursor | (xsettingsd/uwsm consumer) | `modules/cursor/.Xresources.in` | rendered .Xresources; per module.conf: uwsm, GTK, Qt, xsettingsd, Hyprland; see gtk-theming.md |
| systemd (user services) | 262.2-1 | `modules/battery/.../battery-alert.service`, `modules/udisks/.../udiskie.service`, `modules/osd/.../swayosd-server.service` | unit files; `systemctl --user`; see systemd.md |

## Tier 2 — invoked by repo scripts/lib

| Tool | Version | Where used | How it is configured |
|---|---|---|---|
| hyprctl | 0.57.2-4 | everywhere (119 refs in modules/) | part of Hyprland; see hyprland.md |
| nmcli | 1.58.1-3 | control-center, waybar-network.sh (36 refs) | NetworkManager; no repo config; see nmcli.md |
| bluetoothctl | 5.88-1 | control-center (16 refs) | bluez; no repo config; see bluetoothctl.md |
| pactl / wpctl | libpulse 17.0+r134+g77d25a1e6-2 (pactl) / wireplumber 0.5.21-1 (wpctl); pulled in by pipewire 1:1.6.12-1 | volume scripts (13+6 refs) | pipewire(-pulse) + wireplumber; no repo config; see audio.md |
| playerctl | 2.4.1-5 | media scripts (1 ref) | no repo config |
| notify-send / dunstify / dunstctl | libnotify 0.8.9-1, dunst 1.13.2-3 | all modules (20+4+1 refs) | dunst config via matugen; see dunst.md |
| grim / slurp / grimblast / swappy | 1.5.0-2 / 1.5.0-2 / r168.57baf31 / 1.8.0-1 | screenshot binds, rofi scripts | CLI only; see screenshots.md |
| wl-copy / wl-paste | wl-clipboard 1:2.3.0-1 | clipboard-menu.sh, autostart (cliphist watch) | CLI only; see clipboard.md |
| cliphist | 1:0.7.0-2 | clipboard-menu.sh, autostart | CLI + store daemon; see clipboard.md |
| wl-clip-persist | 0.5.0.r0.ge26fde0-1 | autostart | CLI only; see clipboard.md |
| udisksctl | udisks2 2.12.1-1 | none (manual use; udiskie automounts) | CLI only; see storage.md |
| udiskie | 2.8.2-1 | `udiskie.service` (systemd user) | default config; service unit only; see storage.md |
| ddcutil | 3.0.2-1 | `ddc-display.sh`, panel-brightness.sh | CLI only; see storage.md |
| brightnessctl | not installed on host | `brightness-adjust.sh` (guarded) | CLI only; see storage.md |
| powerprofilesctl | not installed on host | laptop scripts (guarded) | CLI only |
| systemctl / loginctl / journalctl / systemd-run / systemd-analyze | 262 | modules + lib (56+10+2 refs) | see systemd.md |
| awww | 0.12.1-1 | autostart (`awww-daemon`), theme-menu.sh | CLI; wallpaper via daemon; see hypr-helpers.md |
| hyprpolkitagent | 0.2.0-5 | autostart (`/usr/lib/hyprpolkitagent/`, QT_QUICK_BACKEND=software) | CLI only; see hypr-helpers.md |
| hyprland-per-window-layout | 2.17-1 | autostart | daemon, no CLI; see hypr-helpers.md |
| kopia-bin / kopia-ui-bin | 0.23.1-1 | autostart (`/opt/KopiaUI/kopia-ui`) | kopia CLI/GUI; no repo config; see hypr-helpers.md |
| kbuildsycoca6 | kconfig 6.33.0-1 | autostart (`--noincremental`), lib/desktop.sh | CLI only; needs XDG_MENU_PREFIX=arch-; see hypr-helpers.md |
| rofimoji | 6.8.0-1 | emoji.lua / emoji picker | CLI only; see input-tools.md |
| hyprpicker | 0.4.8-1 | color picker binds | CLI only; see input-tools.md |
| wtype | 0.4-2 | no direct callers; rofimoji's Wayland typer backend | CLI only; see input-tools.md |
| nwg-look | 1.2.1-1 | GTK settings editor (theming), control-center appearance | GUI; writes gsettings + exports settings.ini; see input-tools.md |
| hyprshutdown / hyprsysteminfo | 0.1.2-5 / 0.2.0-1 | powermenu.sh; hyprtools module (manual use), control-center | CLI only; hyprsysteminfo binary broken on host (libhyprtoolkit soname); see hypr-helpers.md |
| python-gobject + gtk3 + gtk-layer-shell | python-gobject 3.58.2-1, gtk-layer-shell 0.10.1-1, gtk3 1:3.24.52-2 | `hypr-float-titlebar.py` (082 titlebar) | Python app; see titlebar-stack.md |
| gum / fzf / whiptail / dialog | gum 2.0.2-1 / fzf 0.75.0-1 / newt / dialog | pickers in scripts + lib (fallback chain) | CLI only; see input-tools.md |
| stow | 2.4.1-1 | installer: links modules into $HOME | `stow --no-folding` per module; see misc-tools.md |
| pacman (+ pacman-contrib) | (host pkg mgr) | installer, lib (51 refs); yay/paru AUR helpers | see man pacman(8) + misc-tools.md (yay/paru) |
| git / make / shellcheck | 2.56.1-1 / 4.4.1-3 / 0.12.0-2 | repo dev: make lint/check, hooks | repo conventions (AGENTS.md) |
| jq | 1.8.2-1 | control-center, waybar scripts, lib/monitors.sh, module scripts | CLI only; see misc-tools.md |
| syncthing | 2.2.0-1 | lib/firewall.sh (ufw 22000), lib/system.sh (user service enable) | CLI; config in ~/.config/syncthing; see misc-tools.md |
| pihole / pihole-FTL / pi-hole-web | pi-hole-core/ftl-bin/web (catalog) | lib/dns.sh, dns_config.sh, firewall.sh | pihole CLI; see man/pi-hole docs |
| unbound (+ drill/dig tests) | (catalog) | lib/dns*.sh; unbound-checkconf validates | /etc/unbound; see man unbound(8) |
| ufw | (catalog) | lib/firewall.sh | CLI only |
| vmtouch | 1.3.1-1 | ram-cache module | CLI only; see misc-tools.md |
| opencode | (catalog) | harness: run-tasks.sh / sessions | OpenCode docs |
| setsid (util-linux), pkill (procps), ip (iproute2), sudo | host packages | scripts | man pages |
| mkinitcpio / grub-mkconfig | host packages | installer bootstrap | man pages |
| lspci (pciutils), getent, sed/awk (host) | host packages | scripts | man pages |

## Tier 3 — catalog-only packages

No repo config, no script dependency. Configure via the tool's own man
page (`man <tool>`) or upstream docs; versions via `pacman -Q <pkg>`.

**System**: 7zip (`7z`), ananicy-cpp (+ cachyos-ananicy-rules),
archlinux-xdg-menu, bat, bluez (daemon; CLI in tier 2), btrfs-progs,
compsize, cpupower, ddrescue, dosfstools, duf, dust, expac, eza, fd,
fisher (fish plugin manager), grub-btrfs, grub-hook, informant,
inotify-tools, intel-mlc, iotop, iriunwebcam-bin, irqbalance, less,
mokutil, ncdu, ntfs-3g, ntfsprogs, preload, pv, reflector, ripgrep,
rsync, sbctl, smartmontools (+ gsmartcontrol GUI), snap-pac, snapper,
socat, sysstat, testdisk, unrar, unzip, whdd, zip, zoxide,
zram-generator.

**Desktop apps**: ark, audacity, ayugram-desktop-bin (role=main but no
repo config found 2026-12-13), cadcraft-bin, cpu-x, darktable,
deckcraft-bin, dupeguru, filezilla, firefox-i18n-uk, gimp,
gridcraft-bin, gvfs (+ gvfs-mtp), hardinfo2, imv, kdiskmark, keepassxc,
kio-admin, libgsf, libgxps, libreoffice-fresh (+ -uk), notepadnext-bin,
obs-studio, obsidian (autostarted; vault path resolved on host),
pdfcraft-bin, qalculate-gtk, qbittorrent, s-tui, solidcraft-bin,
superfile, tabby-bin, telegram-desktop (alt), tumbler, zoom.

**Hyprland ecosystem (no repo config)**: adw-gtk-theme, breeze,
breeze-gtk, libappindicator, qt5-wayland, qt6-wayland, wl-mirror,
xorg-xwayland (X clients; hyprland.lua controls xwayland),
wayland-protocols (spec lib).

**Audio**: calf, carla, guitarix, gxplugins.lv2, lib32-pipewire,
pavucontrol, pipewire-alsa, pipewire-pulse (daemon; CLI tier 2),
qpwgraph, realtime-privileges, reaper, rtkit.

**Network**: openssh (sshd), rclone, rclone-browser, sshfs,
zerotier-one.

**Development**: antigravity-cli, cuda-12.9, easyeda-pro-bin,
ghgrab-bin, git-filter-repo, npm.

**Games**: gamescope, goverlay, lib32-gamemode, lib32-harfbuzz,
lib32-libxcomposite, lib32-mangohud, mangohud, protontricks,
protonplus, steam (autostarted `-silent`), sunshine-bin, wine-gecko,
wine-mono, xmclauncher-bin.

**Virtualization**: libvirt, qemu-base, qemu-desktop, swtpm,
ventoy-bin, virt-manager, virtio-win, virtualbox,
virtualbox-guest-iso, waydroid.

**Fonts** (consumed via fontconfig, tier 1): adwaita-fonts,
gnu-free-fonts, hunspell-uk, hyphen-uk, inter-font, noto-fonts-cjk,
noto-fonts-emoji, terminus-font, ttf-croscore, ttf-dejavu,
ttf-jetbrains-mono-nerd, ttf-liberation, ttf-ms-fonts, ttf-roboto,
woff2-font-awesome.

**Drivers** (no user config; kernel/X/Wayland stack):
intel-media-driver, lact (GUI config for nvidia), lib32-mesa,
lib32-nvidia-580xx-utils, lib32-opencl-nvidia-580xx,
lib32-vulkan-intel, lib32-vulkan-radeon, libva-intel-driver,
libva-nvidia-driver, mesa, nvidia-340xx/390xx/470xx/580xx-dkms,
nvidia-580xx-settings, nvidia-580xx-utils, nvidia-open(-dkms/-lts),
nvtop, opencl-nvidia-580xx, spice-vdagent, virglrenderer,
vulkan-intel, vulkan-radeon, xf86-video-amdgpu.

**Alternatives to repo tools** (installed only if user picks them):
alacritty, foot, ghostty, wezterm (terminals); anyrun, fuzzel, wofi
(launchers); ags, hyprpanel (bars); mako, swaync (notification
daemons); brave-bin, chromium, librewolf (browsers); nautilus, thunar,
yazi (file managers); kate, neovim (editors); amberol, elisa,
spotify-launcher (music); bottom, htop (monitors); rofimoji is tier 2.

**Media**: ffmpegthumbnailer, imagemagick, img2pdf.
