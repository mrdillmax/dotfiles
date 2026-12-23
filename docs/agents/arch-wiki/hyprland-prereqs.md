# Hyprland prerequisites on Arch

Which Arch-level packages Hyprland needs in this setup, and who manages
the session. Tool-level Hyprland facts: `../tool-docs/hyprland.md`;
session lifecycle: `../tool-docs/uwsm.md`.

Verified 2026-12-19 against hyprland 0.57.2-5 and
xdg-desktop-portal-hyprland 1.5.0-3 (pacman DB). The wiki page `Hyprland`
was NOT fetched 2026-12-19 (rate limit); package facts below come from
`pacman -Qi/-Si` and the repo.

## Package-level requirements

- Hyprland 0.57.2-5 hard-depends on the Wayland stack: `wayland`,
  `wayland-protocols`, `mesa`, `opengl-driver`, `libinput`, `libdrm`,
  `libxkbcommon`, `xorg-xwayland`, and the hypr* libraries.
  [0.57.2-5 | 2026-12-19 | pacman -Qi hyprland]
- `xorg-xwayland` ("run X clients under wayland") is both a hard Hyprland
  dependency and a catalog `default=yes` package — X11 apps run through
  it. [repo packages/catalog.tsv:149; pacman -Qi hyprland]

## Session management: uwsm

- The repo enters Wayland through `uwsm` — catalog description: "A
  standalone Wayland session manager" (`default=yes`). Session lifecycle,
  `uwsm start`/`app`/`check may-start`, env files and slices:
  `../tool-docs/uwsm.md`. [repo packages/catalog.tsv:141]

## Portals (screen sharing, file dialogs, screenshots)

- `xdg-desktop-portal` — "Desktop integration portals for sandboxed
  applications" — plus two backends, all catalog `default=yes`:
  `xdg-desktop-portal-gtk` and `xdg-desktop-portal-hyprland` ("backend
  for hyprland", 1.5.0-3). [repo packages/catalog.tsv:146-148;
  1.5.0-3 | 2026-12-19 | pacman -Si xdg-desktop-portal-hyprland]
- Portal preference file (`portals.conf` `[preferred]`) mechanics:
  `../tool-docs/gtk-theming.md` (index row: `../tool-docs/INDEX.md:126`).

## Seat handling: libseat is not involved

- `libseat` appears nowhere in the repo, and it is not in Hyprland's or
  aquamarine's dependency list (`pacman -Qi hyprland aquamarine`, grep
  2026-12-19) — Hyprland needs no separate seat daemon; session and seat
  lifecycle is uwsm's job.
  [repo grep; pacman -Qi 2026-12-19]
