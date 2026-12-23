# Locale, time, and keyboard layout

Who configures locale, timezone, and keyboard layouts in this setup.

Verified 2026-12-19 against glibc 2.44+r95+ga19add984c22-1 and
wiki/Locale (fetched). The wiki page `System_time` was NOT fetched
2026-12-19 (rate limit).

## Locale

- Locales must be generated before use: uncomment the applicable entries
  in `/etc/locale.gen` and run `locale-gen` (commenting disables them).
  The active locale is chosen in `locale.conf` files as a newline-
  separated list of environment-variable assignments.
  [2.44+r95+ga19add984c22-1 | 2026-12-19 | wiki/Locale]
- Repo: no locale automation — the only locale touch in `lib/`,
  `install.sh`, `bootstrap.sh` is a UTF-8 charmap check in `lib/tui.sh:37`;
  `docs/arch-install.md` documents the locale choice as a manual install
  step. [repo grep 2026-12-19; docs/arch-install.md:30]

## Time

- The repo never runs `timedatectl` (grep across `lib/`, `install.sh`,
  `bootstrap.sh`, `modules/`: no hits); timezone and NTP are left to the
  base system install. [repo grep 2026-12-19]
- Host state 2026-12-19: Time zone Europe/Kyiv, "System clock
  synchronized: yes", "NTP service: active", "RTC in local TZ: no".
  [2026-12-19 | timedatectl]
- `timedatectl(1)` (man installed) manages the timezone and the NTP
  service (systemd-timesyncd). [man timedatectl(1)]

## Keyboard

- Layouts live in Hyprland's input config, not at the system level:
  `kb_layout = "us,ua"` in `modules/hypr/.config/hypr/input-config.lua:9`.
  [repo modules/hypr/.config/hypr/input-config.lua:9]
- The repo sets no console layout: grep `vconsole` across `lib/` and
  `modules/`: no hits. [repo grep 2026-12-19]
