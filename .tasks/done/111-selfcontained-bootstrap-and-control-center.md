# Self-contained bootstrap; control center becomes toggle-only

Third slice of the flag-removal refactor (decisions in 056's Notes). Reworks
the two remaining callers of the removed `install.sh` flags.

- [x] `bootstrap.sh`: make it self-contained (user: "має бути самодостатнім").
      It must not depend on `install.sh` flags. On fresh Arch it installs the
      base tools, then either runs the full install through a direct
      `lib/`-function path or hands off to the interactive `install.sh` menu
      once `gum` is present; drop the `--all --yes` forwarding and the `--`
      passthrough of installer flags
- [x] `modules/control-center/.../dotfiles-control-center`: remove the install
      paths. `config_install_cmd` rows that run `install.sh --modules X --yes`
      go away; "Update" / "Apply configs" (`install.sh --all --no-packages
      --yes`) are reworked or removed. Per the user the control center installs
      nothing — it only toggles runtime state (task 105 owns the toggles)
- [x] Minimally update affected tests (`tests/control-center.sh`, bootstrap
      coverage) to stay green
- [x] make lint + ./tests/run.sh green; code-review; commit; move to unverified

Notes: part of the flag-removal refactor; decisions in 056's Notes. Depends on
       110 (the flags it calls are already gone). The control center's toggle
       design is task 105 — this slice only removes the install shelling-out,
       it does not build the toggles page.  2026-12-11 handoff from 052 (bug-audit fixes, b4e873c): 052 found and left these stale-flag call sites untouched (this task owns them). bootstrap.sh: (1) installer_command() ~L205 appends --all --yes under ASSUME_YES -> install.sh dies "unknown option"; (2) run_doctor() ~L229 runs "$INSTALLER --doctor" -> dies; the menu's doctor action is `bash "$DOTFILES_DIR/scripts/doctor.sh"` (lib/menu.sh:367); (3) usage L41 "--yes, -y ... run install.sh --all --yes" stale; (4) example L48-49 `./bootstrap.sh --yes -- --host laptop --gpu intel` — install.sh accepts only --dry-run/-h/--help, so the -- passthrough is meaningless (spec says drop it); (5) header comment L5-6 "Everything after `--` is forwarded to install.sh" stale. Note: ASSUME_YES also drives bootstrap's OWN package confirm (confirm()/tui_confirm() ~L66-80) — keep that meaning. control-center (modules/control-center/home/.local/bin/dotfiles-control-center): L2245 "Pull repo and apply" and L2248 "Apply configs" both run `./install.sh --all --no-packages --yes` -> dies (056 inventory said 2237/2240; lines shifted). Menu equivalent of apply-configs = menu_action_modules = install_config_files + finish_install (lib/menu.sh:205,336); control-center already has an "Installer" item opening plain ./install.sh (L2249). Per 056 decision the control center installs nothing — rework or remove these paths; toggles are task 105. tests/control-center.sh + bootstrap coverage need minimal updates (checklist item 3).

---
date: 2026-12-20
commit: `86e4f72`
files: `bootstrap.sh modules/control-center/home/.local/bin/dotfiles-control-center tests/control-center.sh tests/bootstrap.sh`
check:
  1. ./bootstrap.sh --dry-run --no-aur prints [dry-run] <repo>/install.sh and [dry-run] bash <repo>/scripts/doctor.sh and exits 0 (handoff path, nothing changed).
  2. ./bootstrap.sh -- --host laptop prints 'bootstrap: unknown option: --' and exits 1 (installer-flag passthrough is dead).
  3. Control center -> Update: rows show 'Pull repo' (no 'Pull repo and apply', no 'Apply configs'); picking 'Pull repo' opens a terminal running only git pull.
  4. Control center -> Configuration: entries still open their pages (e.g. Night light) and never pop an installer terminal.

done: Live-verified: bootstrap dry-run handoff to install.sh and '--' rejection; control-center Update shows Pull repo only (git pull), Configuration pages open without an installer terminal.
notes: 2026-12-14 design picked (autonomous): bootstrap.sh keeps its own flags (--yes/-y now means 'confirm bootstrap steps only', --dry-run, --no-packages, --no-aur, --skip-network); drops INSTALLER_ARGS + '--' passthrough + --all --yes forwarding. Handoff = run plain ./install.sh (menu; gum falls back to plain bash per lib/tui.sh + menu_prerequisite_hint, and BASE_PACKAGES installs gum) — matches the already-committed docs (docs/arch-install.md:69 'The bootstrap opens the installer menu'). run_doctor -> bash $ROOT/scripts/doctor.sh (menu equivalent lib/menu.sh:367). Control center: config_install_cmd deleted entirely (every row shells out to removed flags); ensure_config_dep kept as a check-only gate that notifies 'X is not installed; install it from the Install page'; 'Pull repo and apply' reworked to 'Pull repo' (git pull --ff-only only); 'Apply configs' row removed (Installer row already opens ./install.sh menu); --help sentence 'installer flags' reworded. Baseline: make lint green; full test run in progress.
  2026-12-14 done: bootstrap.sh self-contained (handoff = plain ./install.sh; doctor -> scripts/doctor.sh; -- passthrough + --all --yes gone); control center: config_install_cmd deleted, ensure_config_dep check-only (notify -> Install page), 'Pull repo and apply' -> 'Pull repo' (git pull only), 'Apply configs' removed, --help reworded. tests/control-center.sh: dep-map test now checks config_check_cmd only; new tests: ensure_config_dep-no-exec, update-page Pull repo no-install.sh. Mutation checks (tests/AGENTS.md): (1) re-added '&& ./install.sh --all --no-packages --yes' to Pull repo -> control-center.sh RED (1 failed: 'update pull'), restored -> 77 passed; (2) added run_terminal to ensure_config_dep missing-tool path -> RED (1 failed: 'ensure_config_dep ran something'), restored -> 77 passed; file byte-identical after restore (cmp). Baseline: lint green, 987 passed/0 failed; after: lint green, 989 passed/0 failed. Live smoke: BOOTSTRAP_INSTALLER=stub ./bootstrap.sh --no-packages --no-aur --skip-network --yes -> stub ran with no args, doctor ran (27 OK/0 FAIL sandbox), rc=0; './bootstrap.sh -- --host laptop' now dies 'unknown option'. make check: lint/test/doctor ok; audit FAIL is pre-existing + unrelated: hardcoded monitor names in docs/agents/tool-docs/hyprland.md (git-ignored local tool-docs, .gitignore:56; not in this diff). NOTE: user's uncommitted WIP modules/apps/home/.config/dolphinrc left out of the commit.
  2026-12-14 code-review (two read-only agents): Standards — no hard violations; all factual comment claims verified (install.sh options, BASE_PACKAGES, menu doctor entry, 056 wording, Install page exists); one minor judgement-call smell: run_installer/run_doctor share a print/dry-run/execute shape — not extracted (two callers, kept simple). Spec — flagged bootstrap behaviour changes as untested: added tests/bootstrap.sh (fake ROOT copy + stub installer logging arg count + stub doctor): (1) handoff runs installer with 0 args, (2) '-- --host laptop' dies 'unknown option', (3) usage drops '[-- installer options]'. Mutation checks: re-adding '--all --yes' to run_installer -> RED (args=2); re-adding the '--' case -> RED ('accepted a -- passthrough'); bootstrap.sh byte-identical after restore (cmp), 3 passed green. Spec questions answered: off-TTY bootstrap now dies at install.sh's recorded 056 decision ('without a TTY is nonsense -> die unless --dry-run (agent path)') — the handoff branch was the spec's chosen one and matches docs/arch-install.md:69; the Install page's pacman installs are pre-existing package management, outside the config_install_cmd removal — no change here. Help-text rewording kept: it replaces a now-false sentence ('installer flags') with the same-shape true one; recorded as a deliberate small deviation.
  Committed 86e4f72 (4 files; the user's uncommitted dolphinrc WIP was left out). Awaiting live verification; toggles page itself stays task 105 (already unverified with its Features page commit 5a2e43b).
