# Rolling-release update policy

What Arch expects before and during an upgrade, and how this repo
surfaces update state.

Verified 2026-12-19 against informant 0.6.0-4 and wiki/System_maintenance
(fetched). Partial-upgrade mechanics: `pacman-sync.md`.

## Before upgrading

- Users are expected to check archlinux.org news (or the RSS feed /
  arch-announce list) before upgrading: updates that require
  out-of-the-ordinary intervention get a news post.
  [2026-12-19 | wiki/System_maintenance#Read before upgrading the system]
- A pacman hook can enforce this: `informant` (extra 0.6.0-4, "An Arch
  Linux News reader and pacman hook") flags/blocks updates while fresh
  Arch News is unread since the last update.
  [0.6.0-4 | 2026-12-19 | pacman -Si informant;
  wiki/System_maintenance#Read before upgrading the system]
- The repo enables `informant` by default (catalog row 31, `default=yes`).
  [repo packages/catalog.tsv:31]

## During upgrading

- Never partial-upgrade: always `-Syu`, never bare `-Sy`.
  [7.1.0.r9.g54d9411-4 | 2026-12-19 | wiki/System_maintenance#Avoid certain pacman commands; #Partial upgrades are unsupported]
- Pay attention to pacman's alert notices during the upgrade; take care of
  required actions right away, and search the news/forums when an alert is
  confusing. [7.1.0.r9.g54d9411-4 | 2026-12-19 | wiki/System_maintenance#Act on alerts during an upgrade]
- Downgrading the offending package to revert a broken update is a last
  resort. [7.1.0.r9.g54d9411-4 | 2026-12-19 | wiki/System_maintenance#Revert broken updates]

## Repo touchpoints

- Update-state UI: waybar `waybar-update.sh` (unified badge: pacman + AUR +
  dotfiles-behind, daily `waybar-update-refresh.timer` refresh, click opens
  one terminal that pulls the repo and updates the system) and control-center
  `dotfiles-update-check.sh` (docs/modules.md:12,38); task 174 implemented
  the unified indicator on 2026-12-19.
- System upgrades stay manual: `pacman -Syu` / `yay -Syu` (fish alias
  `fu` = `yay -Syu; and yay -Yc`). [`../tool-docs/misc-tools.md:177`]
