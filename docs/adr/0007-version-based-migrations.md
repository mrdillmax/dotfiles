# Migrations are ordered scripts keyed by an integer VERSION, run before any config write

The repo carries an integer `VERSION`; the installer compares it with the
stored `~/.local/state/dotfiles/version` and runs `migrations/NNN-*.sh` whose
number lies in `(from, to]`, once, in numeric order, before any configuration
file is written — so migrations always see the pre-upgrade state. The new
version is written atomically after the run; `--dry-run` lists titles only; a
stored version newer than the repo warns and changes nothing; declining the
confirmation aborts the install.

## Evidence

- `lib/migrate.sh`, `run_migrations` and `pending_migrations`: the range
  filter, the dry-run early return, the confirmation gate, the atomic version
  write.
- `migrations/AGENTS.md`: the number is the trigger version; migrations run
  before configuration files; idempotent.
- `lib/install.sh`, `install_config_files`: "Live state is upgraded before
  any configuration file is written."
- git: `7987bd3` "feat(installer): version state and add ordered migrations".
