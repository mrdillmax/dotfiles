# Move the installer's inline core logic into lib functions

First slice of the flag-removal refactor (decisions recorded in 056's Notes).
Pure move, no behaviour change. Reading install.sh (1088 lines) showed the
~25 flag action blocks (lines 455-578) are already thin — most `exec bash
<module script>` or 1-2 calls to existing lib functions — so they need NO
extraction; the menu will call those lib functions / exec those scripts
directly in 110. The real inline mass is the install CORE, which must move to
`lib/` so the menu and tests can call it without booting all of install.sh:

- [ ] Read 056's Notes for the flag inventory, residual set (only `--dry-run`
      and `--help` survive) and the no-TTY decision
- [x] Move the inline core functions out of install.sh into `lib/install.sh`:
      `install_module_files`, `render_template`, `render_uwsm`, `obsidian_vault`,
      `terminal_service_for`, `selected_terminal`, `install_selected_modules`,
      `add_module_packages`, `cleanup_legacy_waybar_config`,
      `cleanup_split_monitor_plugin`, `refresh_waybar`, `ensure_i2c_group`,
      `setup_stage`, `run_setup` (14 functions, verbatim); install.sh sources
      lib/install.sh after the other lib files. Shared setup globals stay in
      install.sh; the moved functions read them at call time.
- [x] install.sh sources the new lib file; behaviour identical, menu still
      shells out to `install.sh --flag` in this slice
- [x] make lint + ./tests/run.sh green (behaviour identical)
- [ ] code-review; commit; move to unverified

Deferred to 110 (found while reading install.sh): wrapping the main flow in
`install_all` and rewriting `run_setup` are tied to flag removal — the flow is
flag-driven (ONLY_PACKAGES/MODULE_PACKAGES_ONLY/DO_PACKAGES) and run_setup
re-invokes `install.sh --repositories/--only-packages/--module-packages/--system/
--kernel`. 110 must decompose the flow into stage functions the menu and
run_setup both call, then drop the flags. Doing that here would be throwaway.

Notes: part of the flag-removal refactor; decisions and rationale live in 056's
       Notes. Depends on nothing; 110 builds on this. Re-scoped 2026-12-10 after
       reading install.sh: the thin action blocks need no extraction, the core
       does. Keep this slice a pure move so a red test means a botched move, not
       a behaviour change. `run_setup` currently shells out to install.sh with
       flags — rewriting it here (not in 110) keeps 110 to menu+flag removal.

---
date: 2026-12-10
commit: `f9075a8`
files: `install.sh lib/install.sh`
check: 1) ./install.sh --dry-run --all completes without errors (exercises the moved core: module selection, file linking, template rendering, the install flow); 2) the interactive menu still opens and its entries run; 3) a normal ./install.sh update still links files and renders templates with no regression.
done: Verified live 2026-12-10: installer works after the move (dry-run --all, menu, normal update). --help still prints the old flag-based usage text — expected for this pure-move slice; the usage text is rewritten in 110 when the flags are dropped.
notes: 2026-12-10 test baseline before any edit: ./tests/run.sh = 45 files, 662 passed, 0 failed (green). Any red after a move step is mine, not pre-existing.
  2026-12-10 DONE (pure move): 14 inline core functions (obsidian_vault, install_module_files, terminal_service_for, selected_terminal, render_template, render_uwsm, cleanup_legacy_waybar_config, cleanup_split_monitor_plugin, refresh_waybar, ensure_i2c_group, install_selected_modules, setup_stage, run_setup, add_module_packages) moved verbatim to new lib/install.sh (421 lines); install.sh sources it after migrate.sh (line 118) and shrank 1088->679 lines. install.sh still defines usage/list_all/load_module_conf/module_list inline + keeps SETUP dispatch and the inline main flow (flow decomposition deferred to 110). Verified: bash -n OK, ./tests/run.sh 662 passed/0 failed (== baseline), make lint ok. Code-review (Standards+Spec subagents): verbatim confirmed, no scope creep, source order/dependencies correct; only finding was 3 double blank lines at the cut seams — fixed. Pre-existing smells noted, NOT touched (out of pure-move scope): module_list() zero callers; ensure_i2c_group duplicates one ok-string; render_template has 16 sequential @VAR@ substitutions (data-clump candidate). run_setup still shells out to install.sh --flags (flags alive in this slice); 110 rewrites it.
