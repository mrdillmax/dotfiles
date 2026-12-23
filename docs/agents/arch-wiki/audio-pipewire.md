# Audio: the PipeWire stack

Who owns which part of this repo's audio stack, and why wireplumber is
installed without a catalog row.

Verified 2026-12-19 against pipewire 1:1.6.12-1, wireplumber 0.5.21-1,
and wiki/PipeWire (fetched). The wiki page `WirePlumber` was NOT fetched
2026-12-19 (rate limit). CLI-level facts (wpctl/pactl): `../tool-docs/audio.md`.

## Daemon and session manager

- PipeWire implements no connection logic internally; an external session
  manager watches for new streams and connects them to the appropriate
  output device or application — WirePlumber is that manager.
  [1:1.6.12-1 | 2026-12-19 | wiki/PipeWire#Session manager]
- `wireplumber` 0.5.21-1: "Session / policy manager implementation for
  PipeWire"; `pacman -Qi` shows it is Required By `pipewire-alsa`,
  `pipewire-jack`, `pipewire-pulse`, `pipewire-session-manager`.
  [0.5.21-1 | 2026-12-19 | pacman -Qi wireplumber]
- Consequence for the catalog: there is no `wireplumber` row — it arrives
  as a dependency of `pipewire-alsa` and `pipewire-pulse` (both
  `default=yes`). A catalog reader cannot see it; recorded as a
  user-facing observation. [repo packages/catalog.tsv:156-157; pacman -Qi]

## Compatibility plugins and realtime scheduling

- `pipewire-alsa` (ALSA configuration) and `pipewire-pulse` (PulseAudio
  replacement) — catalog `default=yes`; `lib32-pipewire` for 32-bit apps
  (`default=yes`, needs multilib, see `multilib.md`).
  [repo packages/catalog.tsv:154,156-157]
- `rtkit` ("Realtime Policy and Watchdog Daemon") and
  `realtime-privileges` ("Realtime privileges for users") grant realtime
  scheduling — both `default=yes`. [repo packages/catalog.tsv:159,161]

## Repo touchpoints

- waybar pulseaudio#output/input uses wpctl; swayosd OSD; control-center
  sound_page mixer chain: `../tool-docs/audio.md` (index rows:
  `../tool-docs/INDEX.md:109-114`).
