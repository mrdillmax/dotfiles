# Tool docs: fish reference

Create `docs/agents/tool-docs/fish.md` per the conventions in
`docs/agents/tool-docs/INDEX.md`: stamps `[version | date | source]`,
keyword-rich headings, add the INDEX.md row.

Bar: maximal verified info — man, `--help`, wiki, upstream docs,
installed version. Installed version wins on disagreement; note it.

- [x] Verify version (`pacman -Q fish`, was 4.9.3-1 on 2026-12-13);
      collect sources: `man fish(1)`, fish docs, fisher repo.
- [x] Write fish.md: config.fish/conf.d semantics, variables,
      functions, abbreviations, plugin management (fisher,
      fish_plugins), tide prompt config points.
- [x] Cover repo usage: `modules/fish/` (config.fish, conf.d/0-tide.fish,
      conf.d/rustup.fish, fish_plugins), fish invocation patterns
      (kitty bash -lc vs fish).
- [x] Update INDEX.md.

---
date: 2026-12-17
commit: `none`
files: `docs/agents/tool-docs/fish.md docs/agents/tool-docs/INDEX.md`
check: On disk (git-ignored): read docs/agents/tool-docs/fish.md and the seven fish rows in INDEX.md; spot-check facts against man fish(1), /usr/share/doc/fish/language.html, /usr/share/fish/vendor_functions.d/fisher.fish; bash tests/fish-autologin.sh stays green.
notes: Depends on: 085 (layout + stamp format). Created 2026-12-13 from 085 split.
  Verified 2026-12-17: fish 4.9.3-1, fisher 4.4.8-1 (pacman -Q); tide not in pacman, comes via fish_plugins (ilancosman/tide@v6). Empirical (temp HOME, XDG unset): startup order user conf.d (natural sort, '01'<'2'; same-name dedup user>vendor) -> vendor_conf.d (user-data, then XDG_DATA_DIRS) -> /etc/fish/config.fish (docs-only, /etc read-only) -> user config.fish; config.fish + conf.d run even for plain fish -c; abbr session-only (no _fish_abbr_* var); fish --version = 'fish, version 4.9.3'. Sources: man fish(1), /usr/share/doc/fish/language.html (+faq/interactive), man -l abbr/fish_add_path/funcsave .1, /usr/share/fish/vendor_functions.d/fisher.fish (fisher_path=$__fish_config_dir, fish_plugins list), /usr/share/doc/fisher/README.md, tide wiki Configuration (fetched 2026-12-17). Repo: autologin gate in config.fish runs on every fish invocation (outside is-interactive block) - tests/fish-autologin.sh exploits it with stubbed uwsm/tty; lib/system.sh set_login_shell_fish; lib/install.sh runs fish -c 'fisher update'; control-center tide_configure (fish -c 'functions -q tide' + run_terminal bash -lc); repo terminals run bash -lc scripts (kitty -e), fish is the login shell.
  2026-12-17 implemented: fish.md written (CLI, startup order, variables/scopes, functions/autoload, alias+abbr, fish_add_path, fisher/fish_plugins+events, Tide config+repo repair, repo usage+invocation patterns), INDEX.md +7 rows. All changes in git-ignored paths (docs/agents/ .gitignore:56, personal/ .gitignore:2) -> empty diff -> review agents skipped per workflow step 6; verified fish.md against sources: versions (pacman -Q fish 4.9.3-1, fisher 4.4.8-1), startup order/dedup/natural sort (empirical temp-HOME runs 2026-12-17), abbr session-only (man abbr + empirical: no _fish_abbr var), fisher paths/events (fisher.fish lines 2,4,35,146,165,192,196-204,220), Tide (_tide_init.fish v6 + wiki Configuration, fetched 2026-12-17), repo refs (config.fish, tests/fish-autologin.sh, lib/system.sh:456, lib/install.sh:570-578, lib/uninstall.sh:289, control-center:301,2372-2380); 'repo uses no abbreviations' confirmed by grep (zero hits in modules/). No source disagreements; only /etc/fish/conf.d position unverifiable in sandbox (noted in fish.md). make lint ok; bash tests/fish-autologin.sh 3 passed 0 failed. Pre-existing uncommitted modules/apps/.config/dolphinrc change is not from this task - untouched, not committed.
  2026-12-17 retro pass: sharpened two fish.md source bullets — (1) per-command fish man pages are off the default MANPATH (man abbr fails; use man -l /usr/share/fish/man/man1/<cmd>.1), (2) empirical probes must unset BOTH XDG_CONFIG_HOME and XDG_DATA_HOME (env exports them at the real home; HOME-only redirect silently reads real config). Both were session frictions, now stamped in the doc.
