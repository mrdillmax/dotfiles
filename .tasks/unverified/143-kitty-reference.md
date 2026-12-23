# Tool docs: kitty reference

Create `docs/agents/tool-docs/kitty.md` per the conventions in
`docs/agents/tool-docs/INDEX.md`: stamps `[version | date | source]`,
keyword-rich headings, add the INDEX.md row.

Bar: maximal verified info — man, `--help`, wiki, upstream docs,
installed version. Installed version wins on disagreement; note it.

- [x] Verify version (`pacman -Q kitty`, was 0.51.1-1 on 2026-12-13);
      collect sources: `man kitty(1)`, `kitty --help`, official kitty
      docs, kittens.
- [x] Write kitty.md: kitty.conf option groups, remote control
      (`kitty @`), kittens, class/instance for window rules.
- [x] Cover repo usage: `modules/kitty/.../kitty.conf`, matugen
      `kitty.conf` template, callers (hyprland.lua terminal var,
      autostart.sh run_in_terminal_wait).
- [x] Update INDEX.md.

---
date: 2026-12-17
commit: `none`
files: `docs/agents/tool-docs/kitty.md docs/agents/tool-docs/INDEX.md`
check: 1) docs/agents/tool-docs/kitty.md існує; header фіксує installed kitty 0.51.1-1 та дату верифікації 2026-12-17; 2) docs/agents/tool-docs/INDEX.md містить п'ять нових рядків із посиланням на kitty.md (CLI/-e shim/config lookup, option groups, remote control/env vars, kittens/shortcuts, repo usage); 3) spot-check розділу «Repo usage»: форма виклику 'kitty --class dotfiles-control-center -e bash -lc ...' збігається з modules/autostart/.local/bin/autostart.sh:97 та modules/control-center/.local/bin/dotfiles-control-center:301; 4) розділ «The -e compatibility shim» узгоджений з upstream changelog 0.9.1 ('Ignore -e ... compatibility with broken software') та простою перевіркою: kitty --nosuchoption помилки 'Unknown flag', kitty -e без помилки.
notes: Depends on: 085 (layout + stamp format). Created 2026-12-13 from 085 split.
  2026-12-17 sources: pacman -Q kitty=0.51.1-1; kitty --version='kitty 0.51.1 created by Kovid Goyal'; man kitty(1)/kitty.conf(5) extracted to /tmp/opencode/kitty.{1,conf.5}.txt; kitty --help, kitty @ --help, kitty +kitten lists; upstream v0.51.1 source (simple_cli_definitions.py, cli-parser.h, changelog.rst); docs sw.kovidgoyal.net/kitty/ (glossary env vars, remote-control). Key finding: repo callers use 'kitty --class X -e bash -lc ...'; -e is a hidden undocumented bool-set flag (--execute) in simple_cli_definitions.py, ignored since 0.9.1 (2018-05-05 changelog 'Ignore -e ... compatibility with broken software'); following args are positional. Verified: unknown flag errors ('Unknown flag: --nosuchoption use --help.'), -e accepted. Repo RC usage: none (only matugen post_hook pkill -SIGUSR1 kitty). /etc/xdg/kitty absent on host. Defaults verified from man: font_family=monospace, font_size=11.0, initial_window 640x400, window_padding_width=0, background_opacity=1.0, background_blur=0, cursor_trail=0, scrollback_lines=2000, auto_reload_config=0.1, allow_remote_control=no, listen_on=none, term=xterm-kitty, shell='.', clipboard_control='write-clipboard write-primary read-clipboard-ask read-primary-ask'. 24 kittens + entry points icat/list-fonts/hold/complete/runpy/launch/open/kitten/shebang.
  2026-12-17 DONE. Written docs/agents/tool-docs/kitty.md (~650 lines) + 5 INDEX.md rows. All subtasks ticked. Self-verification (empty diff — docs/agents/ is git-ignored, review agents skipped per workflow): every fact traced to a source read this session — man kitty(1)/kitty.conf(5) extracted on host; kitty --help, kitty @ --help, kitty +kitten list, 4 kitten --help spot checks; upstream v0.51.1 source (simple_cli_definitions.py: --execute/-e bool-set with empty description; cli-parser.h positional-arg branch; changelog.rst: 0.9.1 'Ignore -e' entry + 0.51.1 [2026-11-23] release date); upstream docs glossary (env vars) + remote-control guide (--match fields, socket example); host: /etc/xdg/kitty absent, sandbox -e/unknown-flag behaviour. Repo claims checked against kitty.conf, templates/kitty.conf, config.toml.in:25-28, hyprland.lua:43/51/129/131/455-461, autostart.sh:93-103, dotfiles-control-center:287-307/441/452, waybar config.jsonc:80-90/164 (custom/units), env.common:21, lib/install.sh:253-276/518-522, kdeglobals.in:9-10, secrets.sh:137, .gitignore:33, catalog.tsv:245, tests grep. 13 Disagreements/gotchas documented (installed wins). Self-review fixes: waybar module is custom/units (not failed), password-permission wording, shell '.' semantics (no -l -i claim), mouse_map syntax, bell_on_tab default '🔔 ', scroll_to_prompt args, hyprland.lua line refs, trailing newline. Checks: make lint ok; ./tests/run.sh 75 files, 1154 passed, 0 failed (green baseline, matches task 142; no tracked files changed). Source extracts kept in personal/scratch-143/ (man pages, changelog, simple_cli.py, cli-parser.h) for re-verification — safe to delete.
