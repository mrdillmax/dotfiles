# Installer installs every module without a selection step

The installer stops asking which modules to install: every module is installed
by default, and the packages a module needs are mandatory. Only packages no
module needs stay optional (the category/app picker is unchanged). Feature
on/off toggles live in the control center (task 105). Scope changed mid-task
(user, 2026-12-10): ram-cache installs everywhere; the workspace variants
install unconditionally and their choice moves to post-install configuration.

- [x] `lib/modules.sh`: move `select_modules` out of `install.sh` so tests
      can source it; it returns every module, skipping only hardware that
      cannot run it (lid on non-laptop, battery without BAT*); `--modules
      a,b` still narrows the list
- [x] `install.sh`: source `lib/modules.sh`, drop the old checklist and the
      OPTIONAL/labels code it made unused, update the usage text
      (`--all`, `--modules`)
- [x] `lib/menu.sh`: `menu_action_modules` installs all modules without a
      checklist; update the `MENU_FLAG` mapping
- [x] `modules/AGENTS.md`: document the `OPTIONAL` key — it no longer
      excludes a module from installation; it marks a feature the control
      center can switch off (task 105). Note: the file is git-ignored (repo
      convention), so the change stays local
- [x] `tests/modules-select.sh`: behaviour test for the new selection
      (optional modules included, hardware gates kept, `--modules` override)
- [x] `tests/optional-modules.sh`: fix the stale "stay out of --all" comment

---
date: 2026-12-10
commit: `a7f9bb4`
files: `install.sh lib/menu.sh lib/modules.sh tests/modules-select.sh tests/optional-modules.sh`
check: 1) ./install.sh --dry-run --yes --no-packages installs every module without asking (30 on this host: all but lid and battery); 2) the menu '2. Configuration files' action installs all modules in one step; 3) ./install.sh --list still works.
done: Verified live 2026-12-10: the installer installs every module without asking; ram-cache and both workspace variants install unconditionally.
notes: 2026-12-10 interview: user wants every module installed by default; module packages are mandatory, other packages stay selectable (picker unchanged). Feature toggles in the control center are task 105 (disable via runtime state, never delete files). Environment gates (lid/battery/ram-cache/workspace variants) stay: they are hardware, not choice. module_list() in install.sh is pre-existing dead code — left untouched.
  2026-12-10 implemented. make check: lint/test/audit/doctor all ok (doctor warnings describe the sandbox, no live $HOME). tests/modules-select.sh: 13 assertions, mutation-checked (re-adding the OPTIONAL exclusion turns it red; restored green). Dry-run smoke: ./install.sh --dry-run --yes --no-packages installs 28 modules — every module except the lid/battery/workspace gates. Note: with a hyprctl stub on PATH the workspace variants skip because the stub answers 'monitors' empty; the real gate is covered by the unit test. list_all no longer reads OPTIONAL; OPTIONAL=0 dropped from load_module_conf (orphaned by this change). Pre-existing user edit hosts/desktop/input.lua left untouched.
  2026-12-10 scope change (user): ram-cache installs everywhere (gate dropped); workspace variants install unconditionally — the variant choice moves to post-install configuration (task 105, runtime = plugin symlink presence per hyprland.lua). monitor_count dropped with the monitor gate. tests/modules-select.sh updated: 10 assertions, mutation re-checked red/green. Review findings: list_all vestigial IFS removed; monitor_count/mutual-exclusion duplication kept (verbatim move, menu.sh untouched); modules/AGENTS.md is git-ignored per repo convention (local only); --modules validation and the empty-selection degenerate case are pre-existing, left alone. make check re-run before commit.
