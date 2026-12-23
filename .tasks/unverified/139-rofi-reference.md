# Tool docs: rofi reference

Create `docs/agents/tool-docs/rofi.md` per the conventions in
`docs/agents/tool-docs/INDEX.md`: stamps `[version | date | source]`,
keyword-rich headings, add the INDEX.md row.

Bar: maximal verified info — man, `--help`, wiki, upstream docs,
installed version. Installed version wins on disagreement; note it.

- [x] Verify version (`pacman -Q rofi`, was 2.1.2-1 on 2026-12-13);
      collect sources: `man rofi(1)`, `rofi -h`, upstream docs.
- [x] Write rofi.md: modes (drun, run, ssh, ...), theme system (rasi),
      `-theme`/`-theme-str`, keybindings, common flags.
- [x] Cover repo usage: `modules/rofi/` (config.rasi, launcher.rasi,
      powermenu.rasi, control-center.rasi), callers
      (powermenu.sh, clipboard-menu.sh, autostart.sh, hyprland.lua).
- [x] Update INDEX.md.

---
date: 2026-12-17
commit: `none`
files: `docs/agents/tool-docs/rofi.md docs/agents/tool-docs/INDEX.md`
check:
    1. docs/agents/tool-docs/rofi.md exists (11 sections) and INDEX.md carries the three new rofi rows.
    2. Spot-check a few stamps live: rofi -v (2.1.2-dirty), man rofi -terminal default, rofi -h mode defaults.

notes: Depends on: 085 (docs/agents/tool-docs layout, INDEX.md stamp format). Created 2026-12-13 from 085 split.
  Sources verified 2026-12-17: man rofi(1)/rofi-theme(5)/rofi-dmenu(5)/rofi-keys(5) (installed, file mtime 2026-11-29, no header dates), rofi -h/-info/-dump-config/-list-keybindings. Wiki davatorium/rofi is unmaintained (last edit 2024-11-24, says so itself; points to https://davatorium.github.io/rofi/) — no wiki facts used. Version: pacman 2.1.2-1; 'rofi -v' prints 'Version: 2.1.2-dirty' (embedded upstream string) — pacman wins per INDEX rule, noted in doc. Headless-verified: '-dmenu -dump -i -filter b' works without a display (rc=0); '-rasi-validate' rc=0 valid / rc=1+parser error invalid. Disagreement: man rofi(1) -terminal default 'x-terminal-emulator' vs rofi -h 'rofi-sensible-terminal' — runtime wins. Repo: man suggests Hyprland layerrule noanim rofi; hyprland.lua sets none. Docs-only change in git-ignored docs/agents/ → empty diff, review agents skipped, commit: none. rofi stubs: tests/control-center-rofi.sh, tests/binds.sh.
  Done: rofi.md written (modes, dmenu, matching, drun/run/window/ssh, rasi theming, resolution order, keybindings, Wayland, diagnostics, repo usage + callers table, gotchas); INDEX.md rows added; subtasks ticked. Empty diff (docs/agents/ + personal/ are git-ignored) -> review agents skipped per AGENTS.md; every fact verified this session against man rofi(1)/rofi-theme(5)/rofi-dmenu(5)/rofi-keys(5), rofi -h/-info/-dump-config/-rasi-validate/-list-keybindings, and repo files. Extra disagreement found and noted in the doc: -ssh-command default differs man vs -h (runtime wins). make lint ok; tests/run.sh 1154 passed 0 failed. Pre-existing unrelated change modules/apps/.config/dolphinrc ([Search] What=FileContents) left untouched and uncommitted. Fixed missing final newlines in rofi.md/INDEX.md (waybar.md/hyprland.md have the same defect, left untouched as pre-existing).
