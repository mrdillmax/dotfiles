# profile-sync-daemon reference (psd.conf, psd.service, ramcache)

Verified 2026-12-17 against the installed stack:

- **profile-sync-daemon 1:8.0-1** (`pacman -Q profile-sync-daemon`);
  ships `psd(1)` and user units
  `psd.service`, `psd-resync.service`, `psd-resync.timer` in
  `/usr/lib/systemd/user/` (`pacman -Ql`).
- Repo config `modules/ram-cache/.config/psd/psd.conf` →
  `~/.config/psd/psd.conf`.
- Companion script `modules/ram-cache/.local/bin/ramcache` →
  `~/.local/bin/ramcache`; its user config
  `modules/ram-cache/.config/dotfiles/ram-cache.conf` →
  `~/.config/dotfiles/ram-cache.conf`.

Sources, by trust order when they disagree:

- **man**: `psd(1)` — host man page (8.0): config path, `USE_SUSPSYNC`
  (needs `gdbus` from glib2), `USE_BACKUPS`, `BACKUP_LIMIT`,
  `BROWSERS`, preview mode, symlinked-profile refusal, read 2026-12-17.
- **host**: `/usr/share/psd/psd.conf` (packaged defaults, all option
  lines commented), `pacman -Ql profile-sync-daemon`, 2026-12-17.
- **repo**: `modules/ram-cache/{module.conf,.config/psd/psd.conf,
  .config/dotfiles/ram-cache.conf,.local/bin/ramcache}`,
  `lib/services.sh` (`enable_services`), `tests/ramcache.sh`.

Stamp format: `[version | date | source]`, see `INDEX.md`.

Scope note: psd syncs browser profiles to tmpfs and back; `ramcache`
warms the page cache with vmtouch — two separate mechanisms that stay
separate (see the ramcache header comment). This file covers both plus
the systemd units.

## psd.conf

- Config path: `$XDG_CONFIG_HOME/psd/psd.conf` → `~/.config/psd/psd.conf`.
  `[man psd(1) | 8.0-1 | 2026-12-17]`
- Packaged default `/usr/share/psd/psd.conf` ships every option
  commented: `#USE_SUSPSYNC="no"`, `#USE_BACKUPS="yes"`,
  `#BACKUP_LIMIT=5`, `#BROWSERS=()`. `[host /usr/share/psd/psd.conf |
  8.0-1 | 2026-12-17]`
- Repo `psd.conf` sets exactly:
  - `USE_SUSPSYNC="yes"` — resync browser profiles before suspend so a
    power loss is less likely to lose recent writes. Needs `gdbus`
    (glib2) on PATH. `[repo psd.conf + man psd(1) | 8.0-1 | 2026-12-17]`
  - `USE_BACKUPS="yes"` — crash-recovery backups stay enabled (default
    limit 5). `[repo psd.conf + man psd(1) | 8.0-1 | 2026-12-17]`
  - `#BROWSERS=()` left commented — "manage every browser profile found
    on the host". `[repo psd.conf | 2026-12-17]`
- Gotcha: psd refuses to manage **symlinked** profiles. `[man psd(1) |
  8.0-1 | 2026-12-17]`

## systemd units

- The package ships `psd.service` plus `psd-resync.service` /
  `psd-resync.timer` (hourly resync) in `/usr/lib/systemd/user/`.
  `[host pacman -Ql profile-sync-daemon | 8.0-1 | 2026-12-17]`
- `modules/ram-cache/module.conf` sets `SERVICES=(psd.service)`;
  `lib/services.sh enable_services` enables it at install (see
  `systemd.md` for the enable lifecycle). The resync timer ships with
  the package; the repo does not enable it explicitly. `[repo
  module.conf + lib/services.sh | 2026-12-17]`
- The module is `OPTIONAL=1` (large-RAM desktops); PACKAGES are
  `vmtouch profile-sync-daemon preload`. `[repo module.conf |
  2026-12-17]`

## ramcache (page-cache warming)

- `ramcache` is a separate mechanism: it warms the **page cache** with
  `vmtouch -q -t` and never moves files, so it needs no sync-back and
  an unexpected power loss loses no data (page cache is reclaimable).
  Only unsynced tmpfs writes can be lost — which is why psd keeps
  backups and syncs on suspend. `[repo ramcache header + usage text |
  2026-12-17]`
- Config `~/.config/dotfiles/ram-cache.conf` (sourced by the script):
  `RAM_PERCENT=50` (share of `MemAvailable`, validated 1..80, falls
  back to 50), `WAIT_SECONDS=20`, `CACHE_DIRS=()` (empty), `USE_PSD=1`.
  `[repo ram-cache.conf + ramcache script | 2026-12-17]`
- Commands: `ramcache status` (RAM/limits/dirs + psd/preload state —
  uses `psd preview | awk '/profile size:/{print $3, $4}'` when psd is
  active), `ramcache warm [PATH...]`, `ramcache run [--dir P]
  [--percent N] [--wait N] [--no-wait] -- CMD` (background warm while
  CMD runs, killed on exit). `[repo ramcache usage | 2026-12-17]`
- `vmtouch` measures with `du -sb` and skips directories over the
  limit; `preload` is checked via `systemctl is-active
  preload.service`. `[repo ramcache script | 2026-12-17]`

## Repo usage and callers

- `tests/ramcache.sh` covers the script and config. `[repo tests |
  2026-12-17]`
- No matugen involvement — this module ships no colored config.
