# Secondary clipboard buffer

Add a second, independent clipboard buffer next to the system clipboard,
driven by Ctrl+Super+C / Ctrl+Super+V.

Repo state checked 2026-12-19: the system clipboard is the only buffer —
apps handle Ctrl+C/Ctrl+V, SUPER+V opens the cliphist history menu
(modules/rofi/.local/bin/clipboard-menu.sh); mainMod is SUPER
(modules/hypr/.config/hypr/hyprland.lua); CTRL+SUPER+C/V are unbound
(modules/hypr/.config/hypr/binds.lua binds SUPER+C to the calculator, a
different chord); wl-clipboard, cliphist and wtype are already
dependencies (docs/modules.md, packages/catalog.tsv).

Target behavior (confirmed with the user 2026-12-19):

- Buffer 1 (main) stays as it is: the system clipboard, Ctrl+C/Ctrl+V in
  apps, cliphist history through the SUPER+V menu.
- Buffer 2 (secondary) is independent and holds exactly one copy — no
  history, no menu. It survives reboot: one file under $HOME (not /tmp).
- Ctrl+Super+C copies the current selection into buffer 2, analogous to
  Ctrl+C: select text, press the chord, it is copied. The source is the
  primary selection; the main clipboard stays untouched, so the item
  never enters cliphist history.
- Ctrl+Super+V pastes buffer 2 into the active window right away: put
  the slot into the clipboard and send Ctrl+V (wtype). Known limitation
  to note, not to solve: in terminals Ctrl+V is not paste (Ctrl+Shift+V
  is).
- Buffer 2's content must not show up in the SUPER+V history menu: after
  the paste puts it into the clipboard, drop that entry from cliphist
  history. Verify `cliphist delete` semantics and timing against the
  tool's source before relying on it (AGENTS.md: external options).

- [x] Buffer-2 script in modules/hypr/.local/bin/: save the selection /
      load-and-paste the slot, with one persistent slot file (style
      reference: clipboard-menu.sh).
- [x] Binds CTRL + SUPER + C and CTRL + SUPER + V in
      modules/hypr/.config/hypr/binds.lua calling the script.
- [x] Test for the script per tests/AGENTS.md (stub wl-clipboard,
      cliphist and wtype as the suite stubs other tools).
- [x] Docs: mention the secondary buffer where the README lists
      clipboard history; check whether binds-cheatsheet.sh reads binds
      automatically and add an entry only if it does not.

---
date: 2026-12-19
commit: `1b481c8`
files: `modules/hypr/.local/bin/secondary-clipboard.sh modules/hypr/.config/hypr/binds.lua tests/secondary-clipboard.sh tests/binds-broken.sh README.md README.uk.md docs/modules.md`
check:
  1. After ./install.sh and a Hyprland config reload: select text in any non-terminal app (e.g. a browser or editor), press Super+Ctrl+C, then in another window press Super+Ctrl+V — the text is pasted. (In terminals Ctrl+V is not paste — Ctrl+Shift+V is; a known limit, not a bug.)
  2. Wait a second, open the history menu (Super+V): the pasted item is not in the list.
  3. Reboot (or log out and back in): Super+Ctrl+C/V still work and the last slot is still there (file: ~/.local/state/secondary-clipboard/slot).
  4. Super+Shift+K cheatsheet lists both new binds; an empty selection with Super+Ctrl+C keeps the previous slot.
notes: Verify (cliphist 0.7.0 source + docs/agents/tool-docs/clipboard.md): cliphist delete reads ID lines from stdin (text before first tab), deletes by ID exactly; delete-query is substring — do not use. Dedupe re-inserts a re-copied item as newest, so after wl-copy the pasted item is 'cliphist list | head -1'. Store is async (wl-paste --watch cliphist store, autostart.sh:35): sleep ~0.3s before delete; store skips empty/>5MB input, so guard with [[ -s slot ]]. wtype: 'wtype -M ctrl v -m ctrl' (lowercase modifiers). wl-paste --primary --no-newline; wl-copy --type text/plain; never --paste-once (breaks XWayland). Residual race accepted: a user copy within the sleep window would make head -1 delete the wrong entry.
  Find: docs spots — README.md:39 (features) + :101 (keybind table), README.uk.md:40 + :103; docs/modules.md Binaries column auto-generated from modules/hypr/.local/bin (scripts/modules-doc.sh, staleness gate in tests/style.sh → regenerate after adding the script); no module.conf DESCRIPTION mentions clipboard. binds-cheatsheet.sh (modules/binds-cheatsheet/.local/bin/) parses hl.bind( lines automatically (collect_binds :290-310, scans binds.lua) → no cheatsheet edit needed. Tests: pattern tests/brightness.sh (runs modules/hypr/.local/bin script directly, stub dir $work/bin, call logs); no existing stubs for wl-copy/wl-paste/cliphist/wtype; tests/run.sh auto-discovers tests/*.sh. modules/hypr/module.conf PACKAGES already has wl-clipboard, cliphist, wtype; stow links new bin files automatically; PATH via fish_add_path ~/.local/bin.
  Implementation: script modules/hypr/.local/bin/secondary-clipboard.sh (copy/paste subcommands, STATE_DIR override, slot file), binds CTRL+SUPER+C/V in binds.lua next to the SUPER+V menu bind, test tests/secondary-clipboard.sh (8 checks, stubs wl-paste/wl-copy/wtype/cliphist/sleep with one shared ordered call log), README.md/README.uk.md feature bullet + keybind rows, docs/modules.md regenerated (scripts/modules-doc.sh). binds-cheatsheet needs no edit (auto-parses hl.bind). binds-broken.sh stub list extended with secondary-clipboard.sh (the dead-reference guard caught the new bind by design). Checks: make lint ok; make check all targets passed after the binds-broken fix. tests/ui-shot.sh live-session failed once under make check, passed twice standalone and on a clean HEAD worktree — environment flake (gamescope), not caused by this change. Mutation check (Check subagent): A removed 'cliphist list | head -1 | cliphist delete' → red FAIL 'paste cleanup order'/'paste cleanup'; B removed '[[ -s  ]] || exit 0' → red FAIL 'paste ran with an empty slot'; both restored clean (cmp + trailing newline), final 8 passed 0 failed.
  Review: Standards 0 hard / 3 judgement (dependency-guard scope, missing cliphist-skip test, mutation record) — cliphist-skip test added (9 checks total), guard kept as-is: script lives in the hypr module whose PACKAGES guarantee wl-clipboard/cliphist/wtype, and the cliphist guard only skips the optional history cleanup. Spec 0 missing / 0 wrong / 3 minor scope-creep accepted: empty-selection guard (keeps the old slot; tested), cliphist guard, keybind-table rows in both READMEs (the table also lists clipboard history). Test file now 9 checks; make lint + secondary-clipboard + style + binds-broken re-run after the addition.
