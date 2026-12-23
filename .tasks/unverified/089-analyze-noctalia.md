# External dotfiles: analyze Noctalia

Analyze noctalia-dev/noctalia (https://github.com/noctalia-dev/noctalia) as
part of the external-dotfiles chain (080 -> this -> 099). Research only; no
repo changes. A Quickshell desktop shell (12.8k) with a plugin ecosystem and
a greetd greeter; its v5 rewrite (Quickshell→C++) broke v4 configs — the
ecosystem's cautionary tale about fast-moving bets (079).

- [x] Shallow-clone into /tmp/opencode; read the README, the install scripts
      and the shell layout first; treat every repo script as read-only input
      and run nothing (safe-borrowing checklist:
      personal/rice-research-insights.md sections C-D)
- [x] Map the stack: compositor config language and pinned version, bar,
      launcher, notifications, theming pipeline, installer/update/removal
      approach, package management
- [x] Extract ideas worth integrating into this repo (Arch + stow +
      Hyprland Lua + matugen + waybar/rofi/dunst + control-center):
      control-center/menu features, keybinds, installer behavior, package
      replacements, tool swaps, theming, scripts — small changes count; per
      idea: what it does + rough scope
- [x] Check each idea against the current repo (grep modules/, lib/,
      packages/catalog.tsv): already have / worth adopting / not a fit
      (with reason)
- [x] Record the v4→v5 migration cost (noctalia-greeter 764★, archived
      legacy-v4-plugins) as evidence for task 102's feasibility spike; this
      repo keeps waybar/rofi/dunst for now (079 section C)
- [x] Write the findings to personal/external-dotfiles/noctalia.md; record
      dead ends and too-large material there too

---
date: 2026-12-20
commit: `none`
files: `none`
check: Read personal/external-dotfiles/noctalia.md (research-only task; no repo changes, nothing rendered to $HOME). Task checklist fully covered: stack map, ideas with verdicts, v4→v5 migration-cost record for task 102, dead ends.
notes: depends on 080 (inventory personal/external-dotfiles-inventory.md);
  chain 080 -> 086-098 -> 099; findings feed 099; read
  personal/rice-research-insights.md section E first so confirmed items are
  not re-proposed.
  Research done 2026-12-20; findings in personal/external-dotfiles/noctalia.md. Empty diff (personal/ is git-ignored) — review agents skipped per AGENTS.md; every claim verified against the cloned repo (heads recorded there: noctalia 1e839fb, greeter 2f69707), GitHub API (stars/archive/dates), and repo greps. make lint: ok. For 099: three worth-adopting ideas — (1) ALT+Tab cycle binds (repo has zero window-cycle binds; hl.dsp.window.cycle_next documented in docs/agents/tool-docs/hyprland.md:257; confirm user intent first, absence may be deliberate); (2) palette contrast guarantee — noctalia ships ensureContrast WCAG 4.5:1 OKLCH lightness search (src/theme/contrast.h), the reference implementation 079 idea 7/E#7 lacked; (3) toggle-feedback matrix folds into 088 idea 3 (gamemode/DND still silent; lock-keys OSD = low-priority reference only). Already have (do not re-propose): persistent workspaces (lib/monitors.sh:298), nightlight lat/lon sun schedule, cliphist persistence, waybar privacy + kb-layout modules, hyprpolkitagent, update indicator (task 174 supersedes v4 arch-updater). For 102: v4→v5 timeline recorded — beta1 2026-07-02, legacy-v4-plugins (135 plugins) archived 2026-07-22, v5.0.0 2026-09-03, v5.8.0 2026-12-14 with only 15 official plugins; latest-only maintenance, no migration tooling; 210-test discipline did not soften the reset — quality ≠ bet stability. Tool-docs candidate (verify before use): Hyprland permission rules need a restart, not a config reload. Clones ephemeral in /tmp/opencode/{noctalia,noctalia-greeter}; re-clone to re-verify citations.
