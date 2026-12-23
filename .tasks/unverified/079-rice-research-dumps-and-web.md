# Rice research: Telegram/Youtube/STOW dumps and web best practices

Extract usable ideas from the user-provided dumps and from the web, so the
repo can become an ultimate top-tier setup. Research only; no repo changes.

Inputs (git-ignored user data, read in chunks — files are large):

- `personal/Telegram.txt` (~155 KB): descriptions/transcripts of Russian
  videos about Linux ricing, terminals, tiling WM workflow, dotfiles
- `personal/Youtube.txt` (~67 KB): transcripts about desktop ricing,
  r/unixporn-style setups, customization
- `personal/STOW.txt` transcripts about Stow

- [x] Read both files in chunks (grep for tool names, config snippets,
      commands, links first, then read the surrounding context); extract
      every concrete idea: tools, packages, config tricks, scripts,
      keybinds, menu/UX patterns, installer approaches, workflow tips
- [x] Search the web for current best ricing practices and top setups
      (Hyprland/Wayland rice guides, well-known communities, tool
      recommendations); verify options against docs/man before trusting
- [x] Merge everything into `personal/rice-research-insights.md`: per
      idea — source (file + location or URL), what it does, whether the
      repo already has an equivalent (grep the tree), rough fit
- [x] Note dead ends and too-large/unrelated material there too

Notes: research input for 099 (integration candidates) alongside the
       per-repo analyses (081-098). The user's goal for the whole chain:
       the repo must be on par with or better than the top dotfiles;
       nothing trivial is too small to record. Files stay in `personal/`
       (git-ignored); only the insights md is referenced by later tasks.

---
date: 2026-12-20
commit: `none`
files: `none`
check: personal/rice-research-insights.md exists and covers every idea from the three dumps plus web sources; each entry has source/what/repo-equivalent/fit; dead ends listed; section E gives the ranked 099 candidate list
notes: Top 099 candidates (section E): gloview plugin, scratchpad bind, scrolling opt-in profile, swaync notification-center eval, gowall icon recolour, transparent-install prepass (end-4 pattern), 4.5:1 palette contrast check, AUR audit policy note, tldr/undo catalog rows. Web sources: ricetheme.com checklist, dotfiles.market guide, musabase comparison, aurix top-50 (star-bias caveat; JaKooLit archived 2026-03 → LinuxBeginnings), end-4 README. Noctalia v5 config breakage = caution against Quickshell bets; repo stays waybar+rofi+dunst for now.
  Deliverable written: personal/rice-research-insights.md (sections A-E); intermediate per-dump extraction in personal/rice-research-dumps-digest.md (subagent, ~42 KB). Empty diff (git-ignored files only) — code-review agents skipped per AGENTS.md; verification done instead: digest citations spot-checked against Telegram.txt L398-407/624-629/1079/2084-2085, web tools verified against GitHub/AUR (gloview in hyprwm official plugins.toml, gowall 2.3k, cwal/hellwal, skwd-wall v2 beta, edgehop), repo equivalents grepped against modules/ + packages/catalog.tsv + lib/.
  Key facts: repo is Hyprland 0.57.2-4 Lua config; tool-docs already document scrolling layout (hyprland.md general.layout/scrolling_width); no scratchpad bind found (grep -i scratchpad modules/ empty); dunst active, swaync/mako catalog alts only; theme-menu.sh = wallpaper x matugen mode x scheme; lib/install.sh re-implements stow --ignore (stow 2.4.1 verified); gum already used in theme-menu; yazi/fastfetch/btop/superfile/eza/fd/ripgrep/fzf/zoxide already catalogued — do not re-propose. Gotcha found: task-move.sh --notes overwrites within one invocation (only last --notes kept); pass one --notes per call.
