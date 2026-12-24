# The installer is reversible: backups, dry-run, and confirmations gate every system change

`install.sh` touches packages, configs, services and the kernel, so its header
fixes a safety model: every replaced file is backed up under
`~/.dotfiles-backup/<timestamp>/`; `--dry-run` prints actions without changing
anything; `/etc` files apply without per-file confirmation but each one is
validated and the previous file is restored on failure; `mitigations=off` is
an explicit opt-in only; services, migrations and uninstalls run only after an
explicit confirmation.

## Evidence

- `install.sh` header, "Safety model:" comment, and the `usage()` text.
- `lib/migrate.sh`: dry-run lists titles only; declining aborts the install.
- `lib/menu.sh`: the uninstall confirmation prompts.
- git: `added8b` "feat(installer): add interactive installer with backups and
  dry-run".
