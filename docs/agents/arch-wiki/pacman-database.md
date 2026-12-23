# pacman database locking and recovery

The `/var/lib/pacman/db.lck` lock file: what it is, when it bites, and how
to clear a stale lock.

Verified 2026-12-19 against pacman 7.1.0.r9.g54d9411-4 and wiki/Pacman
(fetched).

## The lock file

- Before altering the package database (install, remove, sync), pacman
  creates a lock file at `/var/lib/pacman/db.lck`; the transaction holds
  the lock from init until it releases the transaction at commit.
  [7.1.0.r9.g54d9411-4 | 2026-12-19 | wiki/Pacman#What happens during package install/upgrade/removal]
- "Failed to init transaction (unable to lock database)" means another
  pacman instance holds the lock, or an interrupted run left a stale lock.
  [7.1.0.r9.g54d9411-4 | 2026-12-19 | wiki/Pacman#"Failed to init transaction (unable to lock database)" error]
- Recovery: run `fuser /var/lib/pacman/db.lck` as root to check for a live
  holder; delete the lock file only when certain no pacman is running.
  [7.1.0.r9.g54d9411-4 | 2026-12-19 | wiki/Pacman same section]

## Repo behavior

- `bootstrap.sh:144` and `lib/packages.sh:297` invoke pacman during
  installation; the repo has no lock-wait or lock-recovery logic (grep
  `db.lck` across `lib/`, `install.sh`, `bootstrap.sh`, `modules/`: no
  hits). [repo grep 2026-12-19]
- A concurrent pacman (user upgrading in another terminal, a package
  manager front-end) therefore surfaces as the installer's "pacman did not
  finish (...); continuing" warning rather than a retry.
  [repo lib/packages.sh:298]
- The realistic race window is installer-vs-user-session; the repo's own
  invocations are short and serial within one run.
