# Migrations

Adds to the root `AGENTS.md`; the root rules still apply.

A migration upgrades live state when the repository version advances: a
standalone bash script `NNN-short-name.sh` in this directory, where the
number is the trigger version. The installer compares the repository
`VERSION` file with the stored version (`~/.local/state/dotfiles/version`)
and applies migrations with a higher number, once, in numeric order,
before writing configuration files.

```bash
#!/usr/bin/env bash
set -euo pipefail
# Title shown during install
source "$DOTFILES_DIR/lib/common.sh"

# Your migration code here — always idempotent
```

- Idempotent: running twice changes nothing the second time.
- Back up before editing: `backup_path` for every file you modify.
- Print sudo commands for the user to run; never run them yourself.
- Migrations never run under `--dry-run`; the installer lists titles only.

Available variables: `DOTFILES_DIR`, `REAL_HOME`, `STATE_DIR`, `STATE_FILE`,
`BACKUP_DIR`.
