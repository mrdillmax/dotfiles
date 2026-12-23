# Remove the dotfiles-pkg-sync drift mechanism

User decision (2026-12-10): pkg-sync is garbage for now — remove it entirely.
It compared `packages/catalog.tsv` with the installed packages
(status/check/pull), appended unlisted packages to `packages/local.tsv`, and
a pacman hook stamped `/var/lib/dotfiles/pkg-sync.stamp` after every package
transaction.

- [x] Delete `scripts/pkg-sync.sh`, `system/pkg-sync/`,
      `system/pacman/hooks/dotfiles-pkg-sync.hook`, `packages/local.tsv`
- [x] `install.sh`: drop `--pkg-sync` (variable, case, usage line, dispatch)
- [x] `lib/menu.sh`: drop the pkg-sync flags, title, maintenance item,
      item block, actions and menu name
- [x] `lib/system.sh`: drop the pkg-sync component mapping and file-map row
- [x] `lib/packages.sh`: `catalog_lines` reads only `catalog.tsv`; remove
      `LOCAL_CATALOG` and the dead "Local" category
- [x] `scripts/sync.sh`: `sync_packages` reads only `catalog.tsv`; rename
      the borrowed `PKG_SYNC_HOST` to `SYNC_HOST`
- [x] `README.md` / `README.uk.md`: drop the pkg-sync lines and the
      local.tsv sentence
- [x] make lint + tests; live-cleanup steps in the task notes

---
date: 2026-12-10
commit: `4b9b65b`
files: `install.sh lib/menu.sh lib/system.sh lib/packages.sh scripts/pkg-sync.sh scripts/sync.sh scripts/diagnose-picker.sh system/pkg-sync system/pacman/hooks/dotfiles-pkg-sync.hook packages/local.tsv README.md README.uk.md`
check: 1) ./install.sh --help без --pkg-sync; 2) у меню Maintenance немає 'Package drift', а '--sync packages' продовжує порівнювати встановлені пакети з catalog.tsv; 3) ./install.sh --system більше не пропонує pkg-sync hook.
done: Verified live 2026-12-10: pkg-sync is gone from the installer and menus; the sync packages comparison still works.
notes: 2026-12-10: user confirmed removal ('бо це мусор наразі'). No tests reference pkg-sync/local.tsv. Live cleanup needed on machines where --system ran: /etc/pacman.d/hooks/dotfiles-pkg-sync.hook, /usr/local/bin/dotfiles-pkg-sync-mark.sh, /var/lib/dotfiles/pkg-sync.stamp.
  2026-12-10: diagnose-picker.sh also read LOCAL_CATALOG (missed by the first grep pattern; caught by the post-removal grep) — fixed. sync.sh borrowed PKG_SYNC_HOST renamed to SYNC_HOST (behaviour unchanged). style.sh checks only git-tracked files, so the missing trailing newlines of lib/modules.sh and tests/modules-select.sh (commit a7f9bb4) surfaced only after they were tracked — fixed in this commit. Full suite: 45 files, 659 passed, 0 failed. Live cleanup on machines where --system ran: rm /etc/pacman.d/hooks/dotfiles-pkg-sync.hook /usr/local/bin/dotfiles-pkg-sync-mark.sh /var/lib/dotfiles/pkg-sync.stamp.
