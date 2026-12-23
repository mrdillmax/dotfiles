# Agent-facing local docs for Hyprland and companion tools

Local, agent-consumable reference docs for every tool this repo configures
(Hyprland and companions first), so agents stop re-fetching wikis and
source files on every run.

## Requirements (user, 2026-12-09 retro)

- Written for agents: follow the `writing-for-agents` skill — terse,
  pointer-oriented, no filler words. Only truth: no unverified facts, no
  guesses, no "probably".
- Every fact carries a verification stamp: tool version, date, and the
  exact source (wiki URL, `man` section, `--help` output, or source file
  path + commit). Wikis and man pages lag installed versions; when they
  disagree, verify against the installed version's source.
- Findable by grep/find: flat layout, one tool per file, keyword-rich
  headings (option names, function names, error strings), a short index
  file mapping "want to know X → file".
- Review agents must be able to use them as source of truth, not just
  implementers (the 005 spec review wrongly asserted the fullscreen enum;
  a shared reference prevents that class of error).
- Pointer in `AGENTS.md` ("External options and docs" section): local docs
  exist for most configured tools, where they live, and how to search them.

## Motivation (retro of task 005)

- ~15 web fetches in one session to verify Hyprland Lua API facts
  (window fields, `eval` vs `repl` return values, rule effects, named-rule
  order, `set_enabled`, fullscreen state enum).
- Those verified facts live only in git-ignored `personal/` notes — not
  durable, not visible to review subagents.
- Slices 081–084 (minimize, titlebar, taskbar, Control Center) will need
  the same API again.

## Plan (2026-12-13, interview answers in notes)

Location: `docs/agents/tool-docs/` (git-ignored; task commits nothing,
ends `commit: none`). Stamp format: every fact carries tool version,
date, exact source (wiki URL / man section / `--help` / stub or source
path). One tool per file, flat layout, keyword-rich headings;
`INDEX.md` maps "want to know X -> file".

This session:

- [x] Inventory: every external tool in `modules/`, `lib/`, `install.sh`,
      `packages/catalog.tsv`; installed version + upstream doc sources;
      tiers: (1) configured by repo, (2) invoked by repo scripts,
      (3) catalog-only packages -> grouped one-line entries in the
      inventory, not full files. Output: `INVENTORY.md`.
- [x] Layout + stamp format + `INDEX.md` in `docs/agents/tool-docs/`.
- [x] `hyprland.md` — maximal verified reference: config option groups
      used by the repo + non-obvious semantics/gotchas, full Lua API
      surface used (`hl.window_rule`, `hl.dsp.*`, `hl.env`, `hl.on`,
      `hl.bind`, `hl.timer`, window object fields), hyprctl commands
      (`eval` vs `repl`, `getoption`, `dispatch`, ...), fullscreen state
      enum, css gap data, rule order, known upstream issues (SEGV
      #16291). Migrate verified facts from task 005 notes
      (`personal/done/005-*.md`).
- [x] `AGENTS.md` pointer (1-2 lines, "External options and docs").
- [x] Split the remaining tools into ordered `personal/todo/` task files
      with dependencies in `notes:`; each tool file must meet the same
      maximal-info bar (Q2).

Deferred to follow-up tasks (queued via the split): per-tool files for
waybar, rofi, uwsm, hyprlock, hypridle, hyprsunset, dunst/notify, kitty,
fish, matugen, swayosd, wf-recorder, systemd, udiskie, nmcli,
bluetoothctl, pactl/wpctl, playerctl, btop/micro, gtk theming, Xresources
cursor; optional stamp-check test once several files exist.

## Scope notes

- Start from `docs/agents/domain.md` and `docs/agents/issue-tracker.md`
  for the existing agent-doc conventions.
- Do not document what the repo's own scripts already prove (tests,
  shellcheck): docs cover external tool semantics, not repo internals.
- If the scope outgrows one session, split into ordered todo files with
  dependencies in `notes:` (per-tool files are natural slices).

---
date: 2026-12-13
commit: `none`
files: `docs/agents/tool-docs/INDEX.md docs/agents/tool-docs/INVENTORY.md docs/agents/tool-docs/hyprland.md AGENTS.md`
check: 1) docs/agents/tool-docs/ містить INDEX.md, INVENTORY.md, hyprland.md; 2) у AGENTS.md під 'External options and docs' є pointer 'Local tool docs first'; 3) spot-check hyprland.md: версія 0.57.2-4, посилається на /usr/share/hypr/stubs/hl.meta.lua (існує на хості); 4) personal/todo/ містить задачі 138-150.
done: Local stamped tool docs created (INDEX, INVENTORY, hyprland reference for 0.57.2-4) with AGENTS.md pointer; user verified on disk 2026-12-13; follow-up per-tool tasks queued as 138-150.
notes: 2026-12-13 interview: Q1 — user wants docs under docs/agents/ (git-ignored; task ends commit: none). Q2 — per-tool docs: maximum verified info (man, --help, wiki, internet), terse but 'with запасом' so agents rarely search externally; applies to EVERY tool in the repo (waybar, rofi, uwsm, ...), not just Hyprland; quality bar high. Q3 — split into follow-up tasks approved, but coverage must include everything the agent may interact with ('на все все все'); full todo split required. Environment facts: installed and verifiable in sandbox: Hyprland/hyprctl 0.57.2, dunst 1.13.2, hyprlock 0.9.8, playerctl 2.4.1, kitty 0.51.1, fish 4.9.3, uwsm 0.27.3, systemd 262, waybar, rofi, dunstify, systemctl present; hyprpaper/mako/swww absent. Repo-configured/invoked tools found so far: hyprland(lua), waybar, rofi, dunstify/notify-send, hyprlock, hypridle, hyprsunset, kitty, fish, uwsm, matugen, swayosd, wf-recorder, systemd user services, udiskie, nmcli, bluetoothctl, pactl/wpctl, playerctl, btop+micro (apps module), psd (ram-cache), gtk3/4 settings, Xresources cursor. Note: pre-existing dirty file modules/apps/home/.config/dolphinrc (user work, untouched).
  2026-12-13 plan confirmed by user: A — files in docs/agents/tool-docs/ subdir; B — catalog (tier-3) entries carry name -> role -> where config lives -> how to configure (grouped one-liners, no full files); follow-up order draft accepted (waybar, rofi, uwsm, hyprlock/hypridle/hyprsunset, dunst, kitty, fish, matugen, swayosd/wf-recorder/systemd/udiskie, nmcli/bluetoothctl/audio, rest + stamp test).
  2026-12-13 progress: INVENTORY.md (tiers 1/2/3, versions via pacman -Q, repo config map), INDEX.md (stamp format [version|date|source], search rules), hyprland.md (full reference: config options used, window rules match/static/dynamic effects + regex/order/precedence, workspace rules, dispatchers + hl.dispatch wrapper rule, hyprctl eval/repl/getoption/batch, Lua API objects/events/timers, bind flags, 12 runtime gotchas incl. SEGV #16291 + css gap data; 005 facts migrated; sources: stub hl.meta.lua, man hyprctl(1), wiki latest-git raw markdown from hyprwm/hyprland-wiki, repo config). AGENTS.md pointer added under 'External options and docs'. Wiki gotcha found: webfetch lowercases URLs; raw.githubusercontent.com/hyprwm/hyprland-wiki/master/content/<path>.md gives clean markdown (master branch). Next: todo split, lint/tests, unverified (commit: none — all files git-ignored).
  2026-12-13 done+verified: split created — personal/todo/138-150 (13 tasks: waybar, rofi, uwsm, lock-stack, dunst, kitty, fish, matugen, osd/recorder/systemd, network/bt/audio, app-configs, invoked-cli, stamp-test), each with dependency notes. Checks: make lint ok; ./tests/run.sh 63 files, 945 passed, 0 failed. Empty diff (docs/agents/, AGENTS.md, personal/ all git-ignored; only tracked change is the user's pre-existing dolphinrc edit, untouched) -> review subagents skipped per workflow; self-verification: repo-usage claims re-checked against hyprland.lua (binds 261-290, rules 413-580, dofile order line 68), getoption colon form confirmed in dotfiles-control-center:1902, stub facts from full read of hl.meta.lua (0.57.2), wiki facts from fetched raw markdown (hyprwm/hyprland-wiki master: window-rules, dispatchers, using-hyprctl, lua-utilities, events, binds/flags, workspace-rules), 005 facts migrated, versions from pacman -Q. No non-ASCII artifacts; tables intact.
