# ArchWiki knowledge base index

Local, agent-consumable summaries of the Arch-level facts this setup
needs: pacman semantics, AUR/yay, bootloader/UEFI, GPU drivers, Hyprland
prerequisites, audio, snapshots, update policy. Tool-level options
(Hyprland Lua API, hyprctl, wpctl, nmcli, ...) live in `../tool-docs/` —
for a tool question, check there first; this directory answers Arch-system
questions without a web round-trip.

## How to search

- Flat layout, one topic per file: `<topic>.md` (hyphenated compounds).
- Grep the whole directory: `grep -rn "<keyword>" docs/agents/arch-wiki/`.
  Headings carry command names, error strings, and package names on
  purpose.
- The table below answers "which file covers this question"; each file
  states what the repo touches and stamps every non-obvious fact.

## Stamp format

Same contract as `../tool-docs/INDEX.md`: every non-obvious fact carries
`[version | date | source]`.

- `version`: installed package version (`pacman -Q <pkg>`), or `-` when no
  package owns the fact.
- `date`: date the fact was verified (this KB: 2026-12-19).
- `source`: `wiki/<Page>` = `https://wiki.archlinux.org/title/<Page>`
  (fetched 2026-12-19); `man <tool>(<section>)`; `pacman -Si/-Qi/-Sl`
  output; a config path (`/etc/...`); or `repo <path:line>` for
  repo-internal facts.
- Facts whose file header says "wiki page NOT fetched" were rate-limited
  on 2026-12-19 and verified against man pages, the pacman DB, or repo
  code instead — re-verify them against the wiki when the rate limit
  lifts. A fact whose stamp is missing or older than the installed version
  is a drift signal: re-verify before trusting it.

## Index

| Want to know | File |
|---|---|
| `pacman -Syu` vs `-Sy`, partial upgrades, `--needed`, package groups, base-devel | `pacman-sync.md` |
| conflicts/provides, virtual packages (`opengl-driver`), file collisions | `pacman-conflicts.md` |
| `.pacnew`/`.pacsave`: how they appear, how to merge, repo backup/gitignore rules | `pacnew-pacsave.md` |
| package signatures, archlinux-keyring staleness, AUR GPG key imports | `pacman-keyring.md` |
| `db.lck` locking, "unable to lock database", stale-lock recovery | `pacman-database.md` |
| what the AUR is, yay/paru path, which catalog packages are AUR (58/278) | `aur-yay.md` |
| multilib repo, `lib32-*` purpose, installer enablement stage | `multilib.md` |
| GRUB on UEFI, efibootmgr NVRAM entries, grub-mkconfig regeneration, 99-dotfiles.cfg | `bootloader-uefi.md` |
| GPU profiles (6), nvidia-open vs 580xx-dkms, mesa/vulkan/lib32-vulkan | `gpu-drivers.md` |
| Hyprland package deps, uwsm sessions, portals, libseat absence | `hyprland-prereqs.md` |
| microcode loading methods (built-in/early/late), intel-ucode state | `microcode.md` |
| locale generation, timezone/NTP ownership, keyboard layouts | `locale-time-keyboard.md` |
| NetworkManager rc-manager/resolv.conf ownership, conf.d, Pi-hole/Unbound chain | `network-dns.md` |
| PipeWire daemon, wireplumber session manager (no catalog row), rtkit | `audio-pipewire.md` |
| snapper/snap-pac/grub-btrfs snapshots, read-only boot caveat | `btrfs-snapshots.md` |
| update cadence, Arch News, informant hook, partial-upgrade ban | `rolling-updates.md` |
