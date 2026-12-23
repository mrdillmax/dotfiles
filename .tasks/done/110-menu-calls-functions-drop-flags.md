# Menu calls lib functions directly; install.sh keeps only --dry-run/--help

Second slice of the flag-removal refactor (decisions in 056's Notes). Inverts
the architecture: `lib/menu.sh` calls the `lib/` action functions from 109
directly instead of building `install.sh --flag` argv, and `install.sh` drops
every flag except `--dry-run` and `--help`.

- [ ] Decompose the inline main flow (install.sh, the `ONLY_PACKAGES` /
      `MODULE_PACKAGES_ONLY` / `DO_PACKAGES` block moved-but-still-inline in
      109) into stage functions the menu and run_setup both call: e.g.
      `install_config_files` (select_modules -> REQUIRES/hypr resolution ->
      run_migrations -> maybe_create_snapshot -> install_selected_modules),
      `install_packages_stage` (select_categories -> select_apps ->
      add_module_packages -> install_packages), `install_module_packages_stage`
      (add_module_packages -> install_packages), `finish_install`
      (refresh_desktop_database -> enable_services -> refresh_waybar). Drop the
      flag branches; the stages take what they need from the setup globals
- [ ] Rewrite `run_setup` (now in lib/install.sh) to call those stage functions
      directly instead of re-invoking `install.sh --repositories/--only-packages/
      --module-packages/--system/--kernel`; keep the per-step sudo/EUID and
      DRY_RUN handling and the setup_stage confirmations
- [ ] Rewrite `lib/menu.sh`: drop the `MENU_FLAG` map and the `menu_run` /
      `menu_run_sudo` helpers that shell out to `install.sh`; each menu action
      calls its `lib/` function in-process (the menu already runs inside
      install.sh's process with the setup globals)
- [ ] Define default behaviour: no args + TTY -> open menu; no TTY without
      `--dry-run` -> die "interactive terminal required" (user: using it
      without a TTY is nonsense); `--dry-run` stays agent-runnable headless
- [ ] Remove all other flags from `install.sh` parsing, usage text and
      validation (`--all --yes -y --verbose --no-packages --only-packages
      --module-packages --setup --modules --category --apps --packages --host
      --gpu --monitors --dock-layout --mouse --cursor --cursor-archive
      --cursor-theme --cursor-size --wallpaper --theme --theme-menu --spicetify
      --autostart --gamemode --idle --lid --binds --monitor-profiles --system
      --repositories --system-components --iface --autologin-user --kernel
      --kernel-level --hooks --doctor --json --dns-check --restore --uninstall
      --remove-packages --force --sync --list`)
- [ ] Minimally update tests that reference removed flags so the suite stays
      green (`tests/modules-select.sh`, `tests/control-center.sh`,
      `tests/uninstall*.sh`, `tests/nightlight.sh`, `tests/menu.sh`); the full
      test rework is tasks 053-055, not this one
- [ ] make lint + ./tests/run.sh green; code-review; commit; move to unverified

Notes: part of the flag-removal refactor; decisions and rationale in 056's
       Notes. Depends on 109 (actions must be lib functions first). The control
       center and bootstrap still shell out to removed flags here — 111 fixes
       them; until then those paths are broken, so land 110 and 111 close
       together.

---
date: 2026-12-11
commit: `9ca2e37`
files: `Makefile install.sh lib/install.sh lib/menu.sh lib/modules.sh lib/packages.sh lib/system.sh tests/menu.sh`
check: 1) ./install.sh opens the main menu; choose Profile, then Configuration files: the profile is applied and dotfiles link/render as before.
  2) In the menu choose First-time setup (or run the steps individually): repositories, packages, configuration files, system (/etc under sudo) and kernel stages each run and confirm.
  3) A System (/etc) entry re-runs the stage under sudo and still reviews files one by one, with kernel_report printed first.
  4) ./install.sh --dry-run from a non-interactive shell completes with exit 0; ./install.sh with no terminal and no --dry-run dies with the interactive-terminal message.
  5) ./install.sh --help shows only --dry-run/-h/--help; ./install.sh --all (or any removed flag) is rejected as an unknown option.
  6) Menu actions that are not configuration installs still work in-process: Doctor, DNS check, Monitor profiles, Sync and keybind cheatsheet entries run and return to the menu after a failure instead of closing it.
done: Verified live: menu opens and config install applies profile as before; setup stages (repositories, packages, config files, system under sudo, kernel) each run with confirmations; --dry-run headless exits 0; --help shows only --dry-run/-h/--help; in-process menu actions (Doctor, DNS check, Monitor profiles, Sync, cheatsheet) return to menu instead of closing it.
notes: 2026-12-10 (from 109 live verification): user noted ./install.sh --help still prints the OLD usage text (all ~45 flags + 'Every menu action has a flag below, so the same work can be scripted'). This slice must rewrite usage() to match the new minimal interface (only --dry-run and --help remain) — it is already in the 'Remove all other flags from install.sh parsing, usage text and validation' subtask, flagged here so it is not missed. The --help output itself is NOT broken (exit 0, no stderr); it is just stale pending this slice.
  2026-12-10 verification: make lint ok; ./tests/run.sh 664 passed. Headless ./install.sh --dry-run completes (rc 0) with a stub hyprctl (sandbox lacks it; that failure predates this task). Interactive menu actions need the user's live check.
  2026-12-10 spec-review note: '--dry-run on a TTY does not open the menu' was a false positive; main branches on [[ -t 0 ]] after the non-TTY guard, so a TTY always reaches menu_main.
